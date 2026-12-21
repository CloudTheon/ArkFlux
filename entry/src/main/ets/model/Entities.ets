/**
 * ArkFlux 数据实体定义
 * 对齐《功能规格说明书》v1.7 第 6 章与《数据库设计说明书》v1.3
 */

export type AskMode = 'llm' | 'rag' | 'multi';
export type DocStatus = 'parsing' | 'chunking' | 'embedding' | 'ready' | 'failed';
export type DocFormat = 'txt' | 'md' | 'pdf' | 'docx';
export type FeedbackType = 'like' | 'dislike' | 'error';
export type SyncStatus = 'pending' | 'syncing' | 'synced' | 'failed';
export type TaskStatus = 'running' | 'paused' | 'done' | 'failed';
export type AgentRole = 'planner' | 'retriever' | 'generator' | 'verifier' | 'formatter';

export interface Session {
  sessionId: string;
  title: string;
  createdAt: number;
  updatedAt: number;
  messageCount: number;
}

export interface Message {
  messageId: string;
  sessionId: string;
  role: 'user' | 'assistant';
  content: string;
  mode: AskMode | '';
  serviceId: string;
  turnId: string;
  createdAt: number;
  // UI 附加态
  citations?: Citation[];
  noEvidence?: boolean;
  /** 证据来自相对阈值兜底（弱相关），UI 应提示谨慎参考 */
  lowConfidence?: boolean;
  feedback?: Feedback | null;
  agentRuns?: AgentRun[];
}

export interface Citation {
  citationId: string;
  messageId: string;
  chunkId: string;   // 软引用
  mark: string;
  snippet: string;
  docName: string;
  isSuperseded: number;
  // UI 附加
  score?: number;
  seq?: number;
}

export interface Feedback {
  feedbackId: string;
  messageId: string;
  type: FeedbackType;
  createdAt: number;
}

export interface KnowledgeBase {
  kbId: string;
  name: string;
  docCount: number;
  isActive: number;
  createdAt: number;
  updatedAt: number;
}

export interface Document {
  docId: string;
  kbId: string;
  fileName: string;
  fileHash: string;
  fileSize: number;
  format: DocFormat;
  status: DocStatus;
  chunkCount: number;
  failReason: string;
  plainText: string;
  importedAt: number;
}

export interface Chunk {
  chunkId: string;
  docId: string;
  kbId: string;
  seq: number;
  content: string;
  startOffset: number;
  endOffset: number;
}

export interface VectorRow {
  vectorId: string;
  chunkId: string;
  modelId: string;
  dim: number;
  values: string;   // JSON 数组字符串
  indexedAt: number;
}

export interface ServiceConfig {
  configId: string;
  purpose: 'llm' | 'embedding';
  provider: string;
  endpoint: string;
  apiKey: string;   // 密文/内存态明文由配置服务管理
  modelName: string;
  isDefault: number;
  verifiedAt: number;   // 0 表示未验证
  fallbackOrder: number;   // 0 表示无（默认服务）
}

export interface AppConfigMap {
  topK: number;
  threshold: number;
  chunkSize: number;
  overlap: number;
  citationVisible: boolean;
  maxRetry: number;
  contextWindow: number;
  /** 未摘要历史超过该条数时触发滚动摘要 */
  summaryThreshold: number;
  retrievalDebug: boolean;
  defaultMode: AskMode;
  setupDone: boolean;
}

/** 会话滚动摘要（M1-F4 扩展：超阈值先摘要再保留近期原文） */
export interface SessionMemory {
  sessionId: string;
  summary: string;
  /** 已摘要覆盖到的最后一条消息时间戳 */
  coveredUntil: number;
  updatedAt: number;
}

export interface AgentRun {
  runId: string;
  sessionId: string;
  turnId: string;
  agentRole: AgentRole;
  input: string;
  output: string;
  durationMs: number;
  retryCount: number;
  isSuperseded: number;
  createdAt: number;
}

export interface SyncState {
  syncId: string;
  objectType: 'session' | 'knowledgeBase';
  objectId: string;
  deviceId: string;
  lastSyncedAt: number;
  status: SyncStatus;
}

export interface IndexTask {
  taskId: string;
  docId: string;
  kbId: string;
  total: number;
  done: number;
  cursorOffset: number;
  status: TaskStatus;
  createdAt: number;
  updatedAt: number;
}

export interface Candidate {
  chunkId: string;
  score: number;
  snippet: string;
  docName: string;
  seq: number;
  startOffset: number;
}

export interface ApiError {
  code: string;
  message: string;
  recoverable: boolean;
  cause?: string;
  turnId?: string;
}

export interface DeviceInfo {
  deviceId: string;
  name: string;
  detail: string;
  status: SyncStatus;
  errorCode?: string;
}

/** 工具：生成唯一 ID */
export class IdUtil {
  private static seq: number = 0;
  static gen(prefix: string): string {
    IdUtil.seq += 1;
    const ts = Date.now().toString(36);
    const rnd = Math.floor(Math.random() * 1e6).toString(36);
    return `${prefix}_${ts}${rnd}${IdUtil.seq.toString(36)}`;
  }
}

/** 工具：时间格式化 */
export class TimeUtil {
  static hhmm(ts: number): string {
    const d = new Date(ts);
    const h = d.getHours().toString().padStart(2, '0');
    const m = d.getMinutes().toString().padStart(2, '0');
    return `${h}:${m}`;
  }
  static relative(ts: number): string {
    const diff = Date.now() - ts;
    if (diff < 60_000) {
      return '刚刚';
    }
    if (diff < 3_600_000) {
      return `${Math.floor(diff / 60_000)} 分钟前`;
    }
    if (diff < 86_400_000) {
      return TimeUtil.hhmm(ts);
    }
    const d = new Date(ts);
    return `${d.getMonth() + 1}-${d.getDate()}`;
  }
  static dateShort(ts: number): string {
    const d = new Date(ts);
    return `${d.getFullYear()}-${(d.getMonth() + 1).toString().padStart(2, '0')}-${d.getDate().toString().padStart(2, '0')}`;
  }
}
