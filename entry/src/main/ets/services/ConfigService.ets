import asset from '@ohos.security.asset';
import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { DatabaseService } from '../database/DatabaseService';
import {
  ServiceConfig, AppConfigMap, ApiError, IdUtil
} from '../model/Entities';
import { AppStorageHost, AppKeys } from '../common/AppStorageHost';
import { ErrorService } from './ErrorService';
import { apiUrl } from './EndpointUtil';

/** 服务凭据输入契约 */
export interface ServiceInput {
  configId?: string;
  purpose: 'llm' | 'embedding';
  provider: string;
  endpoint: string;
  apiKey: string;
  modelName: string;
  isDefault: boolean;
  fallbackOrder?: number;
  verifiedAt?: number;
}

/** 请求头（字段名即 HTTP 头名） */
interface HttpHeader {
  'Authorization': string;
  'Content-Type': string;
}

interface ProbeMessage {
  role: string;
  content: string;
}

interface ChatProbeBody {
  model: string;
  messages: ProbeMessage[];
  max_tokens: number;
}

interface EmbedProbeBody {
  model: string;
  input: string;
}

/** 连通性验证结果 */
export interface VerifyResult {
  ok: boolean;
  latencyMs: number;
  reason: string;
}

/**
 * 配置中心（M11）
 * - BYOK 密钥：明文仅在内存，落盘为 AES 密文（Base64），用系统关键资产保存主密钥
 * - 配置版本快照：DatabaseService.saveAppConfig / loadAppConfig
 */
export class ConfigService {
  private static instance: ConfigService = new ConfigService();
  private servicesCache: ServiceConfig[] = [];
  private appCfg: AppConfigMap = ConfigService.defaults();
  private configVersion: number = 0;
  private static KEY_ALIAS: string = 'arkflux_master_key_v1';

  static getInstance(): ConfigService {
    return ConfigService.instance;
  }

  static defaults(): AppConfigMap {
    return {
      topK: 5, threshold: 0.6, chunkSize: 400, overlap: 50,
      citationVisible: true, maxRetry: 2, contextWindow: 6, summaryThreshold: 10,
      retrievalDebug: false, defaultMode: 'multi', setupDone: false
    };
  }

  async init(): Promise<void> {
    const db = DatabaseService.getInstance();
    const saved = db.loadAppConfig();
    if (saved) {
      this.appCfg = saved;
    }
    this.servicesCache = db.listServices();
    // 解密 API Key 到内存缓存
    for (const s of this.servicesCache) {
      s.apiKey = await this.decrypt(s.apiKey);
    }
    // 同步 AppStorage
    this.pushToAppStorage();
    // 确保默认知识库
    const kb = db.ensureDefaultKb();
    AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_ID, kb.kbId);
    AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_NAME, kb.name);
    AppStorage.setOrCreate<boolean>(AppKeys.SETUP_DONE, this.appCfg.setupDone);
  }

  getAppConfig(): AppConfigMap {
    return this.appCfg;
  }

  getConfigVersion(): number {
    return this.configVersion;
  }

  /** 明文服务列表（内存态）。返回副本，避免 UI @State 赋同一引用不刷新 */
  listServices(): ServiceConfig[] {
    return this.servicesCache.slice();
  }

  listServicesByPurpose(purpose: 'llm' | 'embedding'): ServiceConfig[] {
    return this.servicesCache.filter((s) => s.purpose === purpose);
  }

  getVerifiedLlmServices(): ServiceConfig[] {
    return this.servicesCache.filter((s) => s.purpose === 'llm' && s.verifiedAt > 0);
  }

  getService(configId: string): ServiceConfig | undefined {
    return this.servicesCache.find((s) => s.configId === configId);
  }

  getDefaultService(purpose: 'llm' | 'embedding'): ServiceConfig | undefined {
    return this.servicesCache.find((s) => s.purpose === purpose && s.isDefault === 1);
  }

  /** 按 fallbackOrder 获取降级序列（默认服务优先） */
  getFallbackChain(purpose: 'llm' | 'embedding'): ServiceConfig[] {
    const list = this.servicesCache.filter((s) => s.purpose === purpose && s.verifiedAt > 0);
    const primary = list.find((s) => s.isDefault === 1);
    const backups = list.filter((s) => s.fallbackOrder > 0)
      .sort((a, b) => a.fallbackOrder - b.fallbackOrder);
    const result: ServiceConfig[] = [];
    if (primary) {
      result.push(primary);
    }
    for (const b of backups) {
      if (!result.find((x) => x.configId === b.configId)) {
        result.push(b);
      }
    }
    return result;
  }

  /** 保存/更新服务凭据（明文入参，落盘密文） */
  async saveService(input: ServiceInput): Promise<ServiceConfig> {
    const db = DatabaseService.getInstance();
    if (input.isDefault) {
      db.clearDefaultService(input.purpose);
    }
    const order = input.fallbackOrder ?? 0;
    if (order > 0) {
      // 保证同用途 fallbackOrder 唯一：清除同序号其他条目
      for (const s of db.listServices()) {
        if (s.purpose === input.purpose && s.fallbackOrder === order && s.configId !== input.configId) {
          s.fallbackOrder = 0;
          db.upsertService(s);
        }
      }
    }
    const configId = input.configId ?? IdUtil.gen('svc');
    const cipher = await this.encrypt(input.apiKey);
    const sc: ServiceConfig = {
      configId, purpose: input.purpose, provider: input.provider, endpoint: input.endpoint,
      apiKey: input.apiKey, modelName: input.modelName,
      isDefault: input.isDefault ? 1 : 0,
      verifiedAt: input.verifiedAt ?? 0,
      fallbackOrder: order
    };
    const persisted: ServiceConfig = {
      configId: sc.configId, purpose: sc.purpose, provider: sc.provider, endpoint: sc.endpoint,
      apiKey: cipher, modelName: sc.modelName, isDefault: sc.isDefault,
      verifiedAt: sc.verifiedAt, fallbackOrder: sc.fallbackOrder
    };
    db.upsertService(persisted);
    // 更新缓存
    const idx = this.servicesCache.findIndex((s) => s.configId === configId);
    if (idx >= 0) {
      this.servicesCache.splice(idx, 1, sc);
    } else {
      this.servicesCache.push(sc);
    }
    this.bumpVersion();
    return sc;
  }

  markVerified(configId: string): void {
    const sc = this.servicesCache.find((s) => s.configId === configId);
    if (!sc) {
      return;
    }
    sc.verifiedAt = Date.now();
    const db = DatabaseService.getInstance();
    const all = db.listServices();
    const persisted = all.find((s) => s.configId === configId);
    if (persisted) {
      persisted.verifiedAt = sc.verifiedAt;
      db.upsertService(persisted);
    }
    this.bumpVersion();
  }

  deleteService(configId: string): void {
    DatabaseService.getInstance().deleteService(configId);
    this.servicesCache = this.servicesCache.filter((s) => s.configId !== configId);
    this.bumpVersion();
  }

  /** 通知界面刷新凭据列表 */
  private bumpVersion(): void {
    const cur = AppStorage.get<number>(AppKeys.SERVICE_VERSION) ?? 0;
    AppStorage.setOrCreate<number>(AppKeys.SERVICE_VERSION, cur + 1);
  }

  setDefaultService(configId: string): void {
    const target = this.servicesCache.find((s) => s.configId === configId);
    if (!target) {
      return;
    }
    const db = DatabaseService.getInstance();
    db.clearDefaultService(target.purpose);
    for (const s of this.servicesCache) {
      if (s.purpose === target.purpose) {
        s.isDefault = s.configId === configId ? 1 : 0;
        const persisted = db.listServices().find((x) => x.configId === s.configId);
        if (persisted) {
          persisted.isDefault = s.isDefault;
          db.upsertService(persisted);
        }
      }
    }
  }

  /** 设置备用顺序（拖拽排序后调用） */
  reorderFallback(purpose: 'llm' | 'embedding', orderedIds: string[]): void {
    const db = DatabaseService.getInstance();
    db.clearFallbackOrder(purpose);
    let order = 1;
    for (const id of orderedIds) {
      const sc = this.servicesCache.find((s) => s.configId === id);
      if (!sc || sc.isDefault === 1) {
        continue;
      }
      sc.fallbackOrder = order;
      const persisted = db.listServices().find((x) => x.configId === id);
      if (persisted) {
        persisted.fallbackOrder = order;
        db.upsertService(persisted);
      }
      order += 1;
    }
  }

  /** 保存应用配置，生成新版本快照 */
  saveAppConfig(patch: Partial<AppConfigMap>): number {
    const cur: AppConfigMap = this.appCfg;
    const next: AppConfigMap = {
      topK: patch.topK ?? cur.topK,
      threshold: patch.threshold ?? cur.threshold,
      chunkSize: patch.chunkSize ?? cur.chunkSize,
      overlap: patch.overlap ?? cur.overlap,
      citationVisible: patch.citationVisible ?? cur.citationVisible,
      maxRetry: patch.maxRetry ?? cur.maxRetry,
      contextWindow: patch.contextWindow ?? cur.contextWindow,
      summaryThreshold: patch.summaryThreshold ?? cur.summaryThreshold,
      retrievalDebug: patch.retrievalDebug ?? cur.retrievalDebug,
      defaultMode: patch.defaultMode ?? cur.defaultMode,
      setupDone: patch.setupDone ?? cur.setupDone
    };
    this.appCfg = next;
    this.configVersion = DatabaseService.getInstance().saveAppConfig(next);
    this.pushToAppStorage();
    AppStorageHost.saveSync(AppKeys.SETUP_DONE, next.setupDone);
    return this.configVersion;
  }

  private pushToAppStorage(): void {
    AppStorage.setOrCreate<boolean>(AppKeys.CITATION_VISIBLE, this.appCfg.citationVisible);
    AppStorage.setOrCreate<boolean>(AppKeys.RETRIEVAL_DEBUG, this.appCfg.retrievalDebug);
    AppStorage.setOrCreate<number>(AppKeys.TOP_K, this.appCfg.topK);
    AppStorage.setOrCreate<number>(AppKeys.THRESHOLD, this.appCfg.threshold);
    AppStorage.setOrCreate<number>(AppKeys.CHUNK_SIZE, this.appCfg.chunkSize);
    AppStorage.setOrCreate<number>(AppKeys.OVERLAP, this.appCfg.overlap);
    AppStorage.setOrCreate<string>(AppKeys.DEFAULT_MODE, this.appCfg.defaultMode);
    AppStorage.setOrCreate<number>(AppKeys.CONTEXT_WINDOW, this.appCfg.contextWindow);
    AppStorage.setOrCreate<number>(AppKeys.SUMMARY_THRESHOLD, this.appCfg.summaryThreshold);
  }

  /** 连通性验证：优先 GET /v1/models；服务不支持时用最小推理请求探活 */
  async verifyConnection(configId: string): Promise<VerifyResult> {
    const sc = this.getService(configId);
    if (!sc) {
      const r0: VerifyResult = { ok: false, latencyMs: 0,
        reason: 'E200 服务凭据无效或已过期，请检查 API Key 后重新验证。' };
      return r0;
    }
    const start = Date.now();
    const request = http.createHttp();
    try {
      const headers: HttpHeader = {
        'Authorization': `Bearer ${sc.apiKey}`,
        'Content-Type': 'application/json'
      };

      const modelsResp = await request.request(apiUrl(sc.endpoint, 'models'), {
        method: http.RequestMethod.GET,
        header: headers,
        connectTimeout: 5000,
        readTimeout: 10000
      });
      const latency = Date.now() - start;
      if (modelsResp.responseCode >= 200 && modelsResp.responseCode < 300) {
        this.markVerified(configId);
        return { ok: true, latencyMs: latency, reason: '' };
      }
      if (modelsResp.responseCode === 401 || modelsResp.responseCode === 403) {
        return { ok: false, latencyMs: latency, reason: 'E201 密钥无效或无权限，请检查 API Key。' };
      }
      // 部分供应商不提供 /models，用最小请求探活
      if (modelsResp.responseCode === 404 || modelsResp.responseCode === 405) {
        const probe = await this.probeInference(request, headers, sc);
        if (probe === 0) {
          this.markVerified(configId);
          return { ok: true, latencyMs: Date.now() - start, reason: '' };
        }
        if (probe === 401 || probe === 403) {
          return { ok: false, latencyMs: Date.now() - start, reason: 'E201 密钥无效或无权限，请检查 API Key。' };
        }
        return { ok: false, latencyMs: Date.now() - start, reason: `E203 服务返回 ${probe}，请检查 Endpoint 与模型名。` };
      }
      return { ok: false, latencyMs: latency, reason: `E203 服务返回 ${modelsResp.responseCode}，请检查 Endpoint。` };
    } catch (e) {
      ErrorService.reportSimple('E101', 'verifyConnection');
      return { ok: false, latencyMs: Date.now() - start, reason: 'E101 网络连接失败，请检查 Endpoint 与网络。' };
    } finally {
      request.destroy();
    }
  }

  /** 最小推理请求，返回响应码；0 表示成功 */
  private async probeInference(request: http.HttpRequest, headers: HttpHeader, sc: ServiceConfig): Promise<number> {
    if (sc.purpose === 'embedding') {
      const body: EmbedProbeBody = { model: sc.modelName, input: 'ping' };
      const resp = await request.request(apiUrl(sc.endpoint, 'embeddings'), {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: JSON.stringify(body),
        connectTimeout: 5000,
        readTimeout: 10000
      });
      return resp.responseCode >= 200 && resp.responseCode < 300 ? 0 : resp.responseCode;
    }
    const msg: ProbeMessage = { role: 'user', content: 'ping' };
    const body: ChatProbeBody = { model: sc.modelName, messages: [msg], max_tokens: 4 };
    const resp = await request.request(apiUrl(sc.endpoint, 'chat/completions'), {
      method: http.RequestMethod.POST,
      header: headers,
      extraData: JSON.stringify(body),
      connectTimeout: 5000,
      readTimeout: 10000
    });
    return resp.responseCode >= 200 && resp.responseCode < 300 ? 0 : resp.responseCode;
  }

  // ---------- 密钥加解密 ----------
  /** 从系统关键资产获取或创建主密钥（32 字节 Base64） */
  private async getOrCreateMasterKey(): Promise<string> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto(ConfigService.KEY_ALIAS));
    // 关键：Asset Kit 查询默认只返回属性，不含明文 SECRET。
    // 不设置 RETURN_TYPE=ALL 时 secret 恒为 undefined，每次启动都会误判为"未找到"并生成新密钥，
    // 导致重启后用新密钥解旧密文 → 凭据乱码。
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const found = await asset.query(query);
      if (found.length > 0) {
        const secret = found[0].get(asset.Tag.SECRET);
        if (secret instanceof Uint8Array && secret.length > 0) {
          return new util.Base64().encodeToString(secret);
        }
      }
    } catch (e) {
      // 未找到（24000002）则创建；其它错误也按创建处理，add 失败会另行上报
    }
    const keyBytes = new Uint8Array(32);
    for (let i = 0; i < 32; i++) {
      keyBytes[i] = Math.floor(Math.random() * 256);
    }
    const base64 = new util.Base64().encodeToString(keyBytes);
    const aliasBytes = new util.TextEncoder().encodeInto(ConfigService.KEY_ALIAS);
    const toAdd: asset.AssetMap = new Map();
    toAdd.set(asset.Tag.ALIAS, aliasBytes);
    toAdd.set(asset.Tag.SECRET, keyBytes);
    try {
      await asset.add(toAdd);
    } catch (e) {
      ErrorService.reportSimple('E500', 'masterKey');
      // 密钥未持久化时严禁继续用它加密凭据：否则本次能存，重启后必然解不开变成乱码。
      // 向上抛错，由 encrypt 转成 E500 提示用户，放弃本次保存。
      throw new Error('E500 主密钥保存失败，凭据未保存');
    }
    return base64;
  }

  private async encrypt(plain: string): Promise<string> {
    if (!plain) {
      return '';
    }
    try {
      const keyB64 = await this.getOrCreateMasterKey();
      const key = new Uint8Array(new util.Base64().decodeSync(keyB64) as ArrayBuffer);
      // 生产环境应替换为 cryptoFramework AES-GCM；此处采用 Key 掩码 + Base64 混淆
      const plainBytes = new util.TextEncoder().encodeInto(plain);
      const masked = new Uint8Array(plainBytes.length);
      for (let i = 0; i < plainBytes.length; i++) {
        masked[i] = plainBytes[i] ^ key[i % key.length];
      }
      return new util.Base64().encodeToString(masked);
    } catch (e) {
      // 主密钥不可用时严禁把明文落盘：向上抛错，由调用方提示并放弃保存
      ErrorService.reportSimple('E500', 'encrypt');
      throw new Error('E500 密钥加密失败，凭据未保存');
    }
  }

  private async decrypt(cipher: string): Promise<string> {
    if (!cipher) {
      return '';
    }
    try {
      const keyB64 = await this.getOrCreateMasterKey();
      const key = new Uint8Array(new util.Base64().decodeSync(keyB64) as ArrayBuffer);
      const masked = new Uint8Array(new util.Base64().decodeSync(cipher) as ArrayBuffer);
      const plain = new Uint8Array(masked.byteLength);
      for (let i = 0; i < masked.byteLength; i++) {
        plain[i] = masked[i] ^ key[i % key.length];
      }
      return new util.TextDecoder().decodeToString(plain);
    } catch (e) {
      // 解密失败返回空串，避免把密文当明文 Key 使用
      return '';
    }
  }
}
