import { http } from '@kit.NetworkKit';
import { ConfigService } from './ConfigService';
import { ServiceConfig } from '../model/Entities';
import { ErrorService } from './ErrorService';
import { apiUrl } from './EndpointUtil';

interface EmbeddingItem {
  index: number;
  embedding: number[];
}
interface EmbeddingResponse {
  data: EmbeddingItem[];
}
interface EmbeddingBody {
  model: string;
  input: string[];
}
interface HttpHeader {
  'Authorization': string;
  'Content-Type': string;
}

/** 向量生成结果：携带本次实际使用的向量空间标识 */
export interface EmbedOutcome {
  vectors: number[][];
  sourceId: string;
}

/** Embedding 适配服务（M8/M10） */
export class EmbeddingService {
  /**
   * 批量生成向量并返回实际来源标识。
   * 关键：服务调用失败回落到本地哈希向量时，sourceId 必须是 'local-hash'，
   * 不能再标成服务 modelName——否则落库标服务名、向量却是 64 维哈希，
   * 查询时按来源+维度过滤会把这些向量全部丢弃，表现为"知识库是摆设"。
   */
  static async embedWithSource(texts: string[]): Promise<EmbedOutcome> {
    const cfg = ConfigService.getInstance();
    const service: ServiceConfig | undefined = cfg.getDefaultService('embedding');
    if (!service) {
      return {
        vectors: texts.map((t) => EmbeddingService.localVector(t, 64)),
        sourceId: 'local-hash'
      };
    }
    const request = http.createHttp();
    try {
      const url = apiUrl(service.endpoint, 'embeddings');
      const body: EmbeddingBody = { model: service.modelName, input: texts };
      const header: HttpHeader = {
        'Authorization': `Bearer ${service.apiKey}`,
        'Content-Type': 'application/json'
      };
      const response = await request.request(url, {
        method: http.RequestMethod.POST,
        header: header,
        extraData: JSON.stringify(body),
        connectTimeout: 5000, readTimeout: 30000
      });
      if (response.responseCode !== 200) {
        ErrorService.reportSimple('E602', 'embedding');
        return {
          vectors: texts.map((t) => EmbeddingService.localVector(t, 64)),
          sourceId: 'local-hash'
        };
      }
      const parsed: EmbeddingResponse = JSON.parse(response.result as string) as EmbeddingResponse;
      const sorted = parsed.data.sort((a, b) => a.index - b.index);
      return { vectors: sorted.map((d) => d.embedding), sourceId: service.modelName };
    } catch (e) {
      ErrorService.reportSimple('E101', 'embedding');
      return {
        vectors: texts.map((t) => EmbeddingService.localVector(t, 64)),
        sourceId: 'local-hash'
      };
    } finally {
      request.destroy();
    }
  }

  /** 兼容旧签名：只要向量数组，不关心来源 */
  static async embed(texts: string[], modelId: string): Promise<number[][]> {
    const outcome = await EmbeddingService.embedWithSource(texts);
    return outcome.vectors;
  }

  /** 查询向量 + 其实际来源，检索据此匹配同源向量 */
  static async embedQueryWithSource(text: string): Promise<EmbedOutcome> {
    const outcome = await EmbeddingService.embedWithSource([text]);
    return { vectors: outcome.vectors.length > 0 ? [outcome.vectors[0]] : [],
      sourceId: outcome.sourceId };
  }

  static async embedQuery(text: string): Promise<number[]> {
    const vectors = await EmbeddingService.embed([text], 'query');
    return vectors[0] ?? EmbeddingService.localVector(text, 64);
  }

  /**
   * 当前"配置上应选"的向量来源标识；仅用于 DIAGNOSTIC/兼容，
   * 真正过滤请以 embedWithSource / embedQueryWithSource 返回的 sourceId 为准。
   */
  static currentModelId(): string {
    const service: ServiceConfig | undefined = ConfigService.getInstance().getDefaultService('embedding');
    return service ? service.modelName : 'local-hash';
  }

  /** 本地确定性向量（字符 n-gram 哈希投影 + L2 归一化） */
  static localVector(text: string, dim: number): number[] {
    const vec = new Array<number>(dim).fill(0);
    const normalized = text.toLowerCase();
    for (let i = 0; i < normalized.length; i++) {
      const c = normalized.charCodeAt(i);
      vec[c % dim] += 1;
      if (i + 1 < normalized.length) {
        const bi = c * 31 + normalized.charCodeAt(i + 1);
        vec[bi % dim] += 0.5;
      }
    }
    let norm = 0;
    for (const v of vec) {
      norm += v * v;
    }
    norm = Math.sqrt(norm) || 1;
    return vec.map((v) => v / norm);
  }

  static cosine(a: number[], b: number[]): number {
    const len = Math.min(a.length, b.length);
    let dot = 0;
    let na = 0;
    let nb = 0;
    for (let i = 0; i < len; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    const denom = Math.sqrt(na) * Math.sqrt(nb);
    return denom > 0 ? dot / denom : 0;
  }
}
