import { DatabaseService, VectorView } from '../database/DatabaseService';
import { Candidate } from '../model/Entities';
import { EmbeddingService } from './EmbeddingService';
import { ConfigService } from './ConfigService';

/** 检索结果（diag* 为诊断字段，供执行过程面板定位问题） */
export interface RetrieveResult {
  candidates: Candidate[];
  evidence: Candidate[];
  noEvidence: boolean;
  /** 库内向量总数 */
  diagTotal: number;
  /** 与本次查询同源且同维、参与打分的向量数 */
  diagSameSource: number;
  /** 最高相似度（无候选时为 0） */
  diagTopScore: number;
  /** 本次查询实际使用的向量来源 */
  diagSourceId: string;
  /** 库内出现的向量来源（去重） */
  diagLibSources: string;
  /** 证据是否来自相对阈值兜底（低置信） */
  lowConfidence: boolean;
}

/** 已解析为 number[] 的向量及其联表视图 */
interface CachedVector {
  view: VectorView;
  values: number[];
}

/** 知识库向量缓存条目 */
interface KbCacheEntry {
  signature: string;
  vectors: CachedVector[];
}

/** 检索服务（M9） */
export class RetrievalService {
  private static instance: RetrievalService = new RetrievalService();
  static getInstance(): RetrievalService {
    return RetrievalService.instance;
  }

  /** kbId → 已解析向量缓存；按 (数量, 最近索引时间) 签名自动失效 */
  private cache: Map<string, KbCacheEntry> = new Map();

  async retrieve(query: string, kbId: string): Promise<RetrieveResult> {
    const vectors: CachedVector[] = this.loadVectors(kbId);
    const libSources: Set<string> = new Set<string>();
    for (const r of vectors) {
      libSources.add(`${r.view.modelId}/${r.view.dim}`);
    }
    const qOutcome = await EmbeddingService.embedQueryWithSource(query);
    const qVec: number[] = qOutcome.vectors.length > 0 ? qOutcome.vectors[0] : [];
    const cfg = ConfigService.getInstance().getAppConfig();
    const qSourceId: string = qOutcome.sourceId;
    const diagLibSources: string = Array.from(libSources).join(', ') || '(空)';
    if (vectors.length === 0) {
      return {
        candidates: [], evidence: [], noEvidence: true,
        diagTotal: 0, diagSameSource: 0, diagTopScore: 0,
        diagSourceId: qSourceId, diagLibSources: diagLibSources, lowConfidence: false
      };
    }
    // 向量空间一致性：用本次查询"实际"的向量来源过滤，而不是配置里期望的来源。
    // 服务调用失败时会回落到 local-hash，若仍按配置的 modelName 过滤，
    // 库里同一批哈希向量就会全部被丢弃，导致检索永远为空。
    const scored: Candidate[] = [];
    for (const r of vectors) {
      if (r.view.modelId !== qSourceId || r.values.length !== qVec.length || qVec.length === 0) {
        continue;
      }
      const c: Candidate = {
        chunkId: r.view.chunkId, score: EmbeddingService.cosine(qVec, r.values),
        snippet: r.view.content, docName: r.view.docName, seq: r.view.seq, startOffset: r.view.startOffset
      };
      scored.push(c);
    }
    if (scored.length === 0) {
      return {
        candidates: [], evidence: [], noEvidence: true,
        diagTotal: vectors.length, diagSameSource: 0, diagTopScore: 0,
        diagSourceId: qSourceId, diagLibSources: diagLibSources, lowConfidence: false
      };
    }
    scored.sort((a, b) => b.score - a.score);
    const candidates = scored.slice(0, Math.max(cfg.topK * 2, 10));
    const topScore: number = candidates[0]?.score ?? 0;
    const evidence: Candidate[] = [];
    let lowConfidence = false;
    for (const c of candidates) {
      if (c.score >= cfg.threshold && evidence.length < cfg.topK) {
        evidence.push(c);
      }
    }
    // 相对阈值兜底：绝对阈值（如 0.6）对某些模型/元问题过高（实测最高分 0.29），
    // 会导致有相关内容却判"无依据"。若严格过滤为空，则取"最高分附近"的候选作为
    // 低置信证据，并标记 lowConfidence 让上层提示用户谨慎参考，而不是直接丢弃。
    if (evidence.length === 0 && topScore >= 0.15) {
      const relativeFloor = topScore * 0.7;
      for (const c of candidates) {
        if (c.score >= relativeFloor && evidence.length < Math.min(cfg.topK, 3)) {
          evidence.push(c);
        }
      }
      lowConfidence = evidence.length > 0;
    }
    const result: RetrieveResult = {
      candidates: candidates, evidence: evidence, noEvidence: evidence.length === 0,
      diagTotal: vectors.length, diagSameSource: scored.length, diagTopScore: topScore,
      diagSourceId: qSourceId, diagLibSources: diagLibSources, lowConfidence: lowConfidence
    };
    return result;
  }

  /** 读取（或复用缓存的）已解析向量；导入/重建/删除会改变签名并触发重新加载 */
  private loadVectors(kbId: string): CachedVector[] {
    const signature: string = this.kbSignature(kbId);
    const cached: KbCacheEntry | undefined = this.cache.get(kbId);
    if (cached && cached.signature === signature) {
      return cached.vectors;
    }
    const rows: VectorView[] = DatabaseService.getInstance().listVectorsByKb(kbId);
    const vectors: CachedVector[] = [];
    for (const r of rows) {
      let values: number[] = [];
      try {
        values = JSON.parse(r.values) as number[];
      } catch (e) {
        values = [];
      }
      const item: CachedVector = { view: r, values: values };
      vectors.push(item);
    }
    const entry: KbCacheEntry = { signature: signature, vectors: vectors };
    this.cache.set(kbId, entry);
    return vectors;
  }

  /** 轻量签名：向量数 + 最近索引时间；一次 COUNT/MAX 查询代替全量载入 */
  private kbSignature(kbId: string): string {
    const row = DatabaseService.getInstance().queryOne(
      `SELECT COUNT(*) AS cnt, MAX(v.indexed_at) AS m
       FROM vector v JOIN chunk c ON v.chunk_id=c.chunk_id WHERE c.kb_id=?`, [kbId]);
    if (!row) {
      return '0:0';
    }
    return `${row['cnt'] ?? '0'}:${row['m'] ?? '0'}`;
  }
}
