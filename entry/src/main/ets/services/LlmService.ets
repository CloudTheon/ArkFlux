import { http } from '@kit.NetworkKit';
import { ServiceConfig, ApiError } from '../model/Entities';
import { ConfigService } from './ConfigService';
import { ErrorService } from './ErrorService';
import { apiUrl } from './EndpointUtil';

/** 推理结果 */
export interface ChatResult {
  text: string;
  serviceId: string;
  latencyMs: number;
  error?: ApiError;
}

/** 单次调用结果 */
interface CallResult {
  ok: boolean;
  text: string;
  latencyMs: number;
  error?: ApiError;
}

interface ChatMessage {
  role: string;
  content: string;
}
interface ChatRequest {
  model: string;
  messages: ChatMessage[];
  temperature: number;
  max_tokens: number;
  stream: boolean;
}
interface ChatChoiceMessage {
  role: string;
  content: string;
}
interface ChatChoice {
  message: ChatChoiceMessage;
}
interface ChatResponse {
  choices: ChatChoice[];
}
interface HttpHeader {
  'Authorization': string;
  'Content-Type': string;
}

/** LLM 供应商适配服务（M10） */
export class LlmService {
  private static instance: LlmService = new LlmService();
  static getInstance(): LlmService {
    return LlmService.instance;
  }

  /** 单次推理，按 fallbackOrder 自动降级 */
  async chat(prompt: string, systemPrompt: string, temperature: number = 0.2,
    serviceId?: string): Promise<ChatResult> {
    const cfg = ConfigService.getInstance();
    let chain: ServiceConfig[] = [];
    if (serviceId) {
      const selected = cfg.getService(serviceId);
      if (selected && selected.purpose === 'llm' && selected.verifiedAt > 0) {
        chain = [selected];
      }
    }
    if (chain.length === 0) {
      chain = cfg.getFallbackChain('llm');
    }
    if (chain.length === 0) {
      const r0: ChatResult = {
        text: ErrorService.message('E200'), serviceId: '', latencyMs: 0,
        error: ErrorService.make('E200')
      };
      return r0;
    }

    let lastError: ApiError | undefined = undefined;
    for (const svc of chain) {
      const result: CallResult = await this.callOnce(svc, systemPrompt, prompt, temperature);
      if (result.ok) {
        const ok: ChatResult = { text: result.text, serviceId: svc.configId, latencyMs: result.latencyMs };
        return ok;
      }
      lastError = result.error;
    }
    const fail: ChatResult = {
      text: '抱歉，当前模型服务暂时不可用，请稍后重试或在设置中检查服务配置。',
      serviceId: '', latencyMs: 0, error: lastError ?? ErrorService.make('E604')
    };
    return fail;
  }

  private async callOnce(svc: ServiceConfig, system: string, user: string,
    temperature: number): Promise<CallResult> {
    const start = Date.now();
    const req = http.createHttp();
    try {
      const url = apiUrl(svc.endpoint, 'chat/completions');
      const m1: ChatMessage = { role: 'system', content: system };
      const m2: ChatMessage = { role: 'user', content: user };
      const messages: ChatMessage[] = [m1, m2];
      const body: ChatRequest = {
        model: svc.modelName, messages: messages,
        temperature: temperature, max_tokens: 1200, stream: false
      };
      const response = await req.request(url, {
        method: http.RequestMethod.POST,
        header: this.buildHeader(svc.apiKey),
        extraData: JSON.stringify(body),
        connectTimeout: 5000, readTimeout: 30000
      });
      if (response.responseCode !== 200) {
        const code = response.responseCode === 401 || response.responseCode === 403 ? 'E201' :
          response.responseCode === 429 ? 'E601' : 'E602';
        return { ok: false, text: '', latencyMs: Date.now() - start, error: ErrorService.make(code) };
      }
      const parsed: ChatResponse = JSON.parse(response.result as string) as ChatResponse;
      const text = parsed.choices && parsed.choices.length > 0 ? parsed.choices[0].message.content : '';
      return { ok: true, text: text, latencyMs: Date.now() - start };
    } catch (e) {
      return { ok: false, text: '', latencyMs: Date.now() - start, error: ErrorService.make('E101') };
    } finally {
      req.destroy();
    }
  }

  private buildHeader(apiKey: string): HttpHeader {
    const h: HttpHeader = { 'Authorization': `Bearer ${apiKey}`, 'Content-Type': 'application/json' };
    return h;
  }
}
