import { relationalStore } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppContext } from '../entryability/EntryAbility';
import {
  Session, Message, Citation, Feedback, KnowledgeBase, Document, Chunk,
  VectorRow, ServiceConfig, AgentRun, SyncState, IndexTask, SessionMemory,
  AppConfigMap, IdUtil
} from '../model/Entities';

const DB_NAME: string = 'arkflux.db';
const SECURITY_LEVEL: relationalStore.SecurityLevel = relationalStore.SecurityLevel.S1;

/** 向量联表查询结果视图 */
export interface VectorView {
  vectorId: string;
  chunkId: string;
  modelId: string;
  dim: number;
  values: string;
  indexedAt: number;
  docName: string;
  seq: number;
  startOffset: number;
  content: string;
}

/** 建表语句（对齐《数据库设计说明书》v1.3） */
const DDL: string[] = [
  `CREATE TABLE IF NOT EXISTS session (
    session_id TEXT PRIMARY KEY, title TEXT NOT NULL, created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL, message_count INTEGER NOT NULL DEFAULT 0)`,
  `CREATE INDEX IF NOT EXISTS idx_session_updated ON session(updated_at DESC)`,
  `CREATE TABLE IF NOT EXISTS message (
    message_id TEXT PRIMARY KEY, session_id TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('user','assistant')),
    content TEXT NOT NULL, mode TEXT, service_id TEXT, turn_id TEXT, created_at INTEGER NOT NULL,
    FOREIGN KEY (session_id) REFERENCES session(session_id) ON DELETE CASCADE)`,
  `CREATE INDEX IF NOT EXISTS idx_message_session ON message(session_id, created_at)`,
  `CREATE TABLE IF NOT EXISTS feedback (
    feedback_id TEXT PRIMARY KEY, message_id TEXT NOT NULL UNIQUE,
    type TEXT NOT NULL, created_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS citation (
    citation_id TEXT PRIMARY KEY, message_id TEXT NOT NULL, chunk_id TEXT,
    mark TEXT NOT NULL, snippet TEXT NOT NULL, doc_name TEXT NOT NULL,
    is_superseded INTEGER NOT NULL DEFAULT 0)`,
  `CREATE INDEX IF NOT EXISTS idx_citation_message ON citation(message_id)`,
  `CREATE TABLE IF NOT EXISTS knowledge_base (
    kb_id TEXT PRIMARY KEY, name TEXT NOT NULL UNIQUE, doc_count INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS document (
    doc_id TEXT PRIMARY KEY, kb_id TEXT NOT NULL, file_name TEXT NOT NULL,
    file_hash TEXT NOT NULL, file_size INTEGER NOT NULL, format TEXT NOT NULL,
    status TEXT NOT NULL, chunk_count INTEGER NOT NULL DEFAULT 0,
    fail_reason TEXT, plain_text TEXT, imported_at INTEGER NOT NULL)`,
  `CREATE INDEX IF NOT EXISTS idx_document_kb ON document(kb_id, imported_at DESC)`,
  `CREATE INDEX IF NOT EXISTS idx_document_hash ON document(file_hash)`,
  `CREATE TABLE IF NOT EXISTS chunk (
    chunk_id TEXT PRIMARY KEY, doc_id TEXT NOT NULL, kb_id TEXT NOT NULL,
    seq INTEGER NOT NULL, content TEXT NOT NULL, start_offset INTEGER NOT NULL, end_offset INTEGER NOT NULL,
    UNIQUE (doc_id, seq))`,
  `CREATE INDEX IF NOT EXISTS idx_chunk_kb ON chunk(kb_id)`,
  `CREATE TABLE IF NOT EXISTS vector (
    vector_id TEXT PRIMARY KEY, chunk_id TEXT NOT NULL UNIQUE, model_id TEXT NOT NULL,
    dim INTEGER NOT NULL, "values" TEXT NOT NULL, indexed_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS service_config (
    config_id TEXT PRIMARY KEY, purpose TEXT NOT NULL, provider TEXT NOT NULL,
    endpoint TEXT NOT NULL, api_key TEXT NOT NULL, model_name TEXT NOT NULL,
    is_default INTEGER NOT NULL DEFAULT 0, verified_at INTEGER, fallback_order INTEGER)`,
  `CREATE TABLE IF NOT EXISTS app_config_version (
    version INTEGER PRIMARY KEY, created_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS app_config (
    version INTEGER NOT NULL, key TEXT NOT NULL, value TEXT NOT NULL, updated_at INTEGER NOT NULL,
    PRIMARY KEY (version, key))`,
  `CREATE TABLE IF NOT EXISTS app_config_head (
    singleton INTEGER PRIMARY KEY CHECK (singleton = 1), active_version INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS agent_run (
    run_id TEXT PRIMARY KEY, session_id TEXT NOT NULL, turn_id TEXT NOT NULL,
    agent_role TEXT NOT NULL, input TEXT, output TEXT, duration_ms INTEGER NOT NULL DEFAULT 0,
    retry_count INTEGER NOT NULL DEFAULT 0, is_superseded INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL)`,
  `CREATE INDEX IF NOT EXISTS idx_agent_run_turn ON agent_run(turn_id)`,
  `CREATE TABLE IF NOT EXISTS sync_state (
    sync_id TEXT PRIMARY KEY, object_type TEXT NOT NULL, object_id TEXT NOT NULL,
    device_id TEXT NOT NULL, last_synced_at INTEGER NOT NULL, status TEXT NOT NULL,
    UNIQUE (object_type, object_id, device_id))`,
  `CREATE TABLE IF NOT EXISTS index_task (
    task_id TEXT PRIMARY KEY, doc_id TEXT NOT NULL, kb_id TEXT NOT NULL,
    total INTEGER NOT NULL, done INTEGER NOT NULL DEFAULT 0, cursor_offset INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS session_memory (
    session_id TEXT PRIMARY KEY, summary TEXT NOT NULL,
    covered_until INTEGER NOT NULL, updated_at INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS schema_version (version INTEGER PRIMARY KEY, applied_at INTEGER NOT NULL)`
];

export class DatabaseService {
  private static instance: DatabaseService = new DatabaseService();
  private store: relationalStore.RdbStore | undefined = undefined;
  private ready: boolean = false;
  /** 初始化阶段失败的 DDL（用于诊断，不阻断其它表） */
  private initErrors: string[] = [];
  private lastSqlError: string = '';

  /** 本地存储是否可用；false 时上层应给出明确提示而不是静默失败 */
  isAvailable(): boolean {
    return this.isReady();
  }

  getInitErrors(): string[] {
    return this.initErrors;
  }

  static getInstance(): DatabaseService {
    return DatabaseService.instance;
  }

  init(): void {
    if (this.ready) {
      return;
    }
    try {
      const ctx = AppContext.getContext();
      const config: relationalStore.StoreConfig = {
        name: DB_NAME,
        securityLevel: SECURITY_LEVEL,
        encrypt: false
      };
      this.store = relationalStore.getRdbStoreSync(ctx, config);
      // 执行建表：逐条容错，单条失败不回滚整个数据库
      this.initErrors = [];
      for (const sql of DDL) {
        try {
          this.store.executeSync(sql);
        } catch (e) {
          const err = e as BusinessError;
          const msg = `${err.code ?? ''}:${err.message ?? ''}`;
          this.initErrors.push(msg);
          hilog.error(0x0003, 'ArkFlux', 'ddl failed: %{public}s | %{public}s', msg, sql);
        }
      }
      // 版本
      const version = this.getSchemaVersion();
      if (version < 1) {
        this.store.executeSync(`INSERT OR REPLACE INTO schema_version(version, applied_at) VALUES(1, ${Date.now()})`);
      }
      // 有任何建表失败都视为不可用，由上层明确提示，避免静默丢数据
      this.ready = this.initErrors.length === 0;
    } catch (e) {
      const err = e as BusinessError;
      this.store = undefined;
      this.ready = false;
      hilog.error(0x0003, 'ArkFlux', 'db init failed: %{public}s', JSON.stringify(err));
    }
  }

  isReady(): boolean {
    return this.ready && this.store !== undefined;
  }

  close(): void {
    // RdbStore 由系统回收，无需显式关闭
  }

  private getSchemaVersion(): number {
    if (!this.store) {
      return 0;
    }
    try {
      const res = this.queryOne('SELECT MAX(version) AS v FROM schema_version', []);
      return res ? Number(res['v']) : 0;
    } catch (e) {
      return 0;
    }
  }

  // ---------- 通用 SQL 封装 ----------
  executeSql(sql: string, params?: Array<relationalStore.ValueType>): void {
    if (!this.store) {
      this.lastSqlError = 'DB_NOT_READY';
      return;
    }
    try {
      if (params && params.length > 0) {
        this.store.executeSync(sql, params);
      } else {
        this.store.executeSync(sql);
      }
    } catch (e) {
      const err = e as BusinessError;
      this.lastSqlError = `${err.code ?? ''}:${err.message ?? ''}`;
      hilog.error(0x0003, 'ArkFlux', 'sql failed: %{public}s', this.lastSqlError);
    }
  }

  /**
   * 严格模式执行：失败向上抛出，专用于事务内语句（executeSql 吞错会导致事务无法回滚）。
   */
  private executeSqlStrict(sql: string, params?: Array<relationalStore.ValueType>): void {
    if (!this.store) {
      throw new Error('DB_NOT_READY');
    }
    if (params && params.length > 0) {
      this.store.executeSync(sql, params);
    } else {
      this.store.executeSync(sql);
    }
  }

  /** 多语句原子操作：任一语句失败整体回滚并抛出 */
  private runInTransaction(fn: () => void): void {
    if (!this.store) {
      throw new Error('DB_NOT_READY');
    }
    this.store.beginTransaction();
    try {
      fn();
      this.store.commit();
    } catch (e) {
      this.store.rollBack();
      const err = e as BusinessError;
      this.lastSqlError = `${err.code ?? ''}:${err.message ?? ''}`;
      hilog.error(0x0003, 'ArkFlux', 'transaction rolled back: %{public}s', this.lastSqlError);
      throw e instanceof Error ? e : new Error(this.lastSqlError);
    }
  }

  getLastSqlError(): string {
    return this.lastSqlError;
  }

  queryAll(sql: string, params?: Array<relationalStore.ValueType>): Array<relationalStore.ValuesBucket> {
    if (!this.store) {
      return [];
    }
    try {
      const rs = params && params.length > 0
        ? this.store.querySqlSync(sql, params)
        : this.store.querySqlSync(sql);
      const out: Array<relationalStore.ValuesBucket> = [];
      const names: Array<string> = rs.getColumnNames();
      while (rs.goToNextRow()) {
        const row: relationalStore.ValuesBucket = {};
        for (let i = 0; i < names.length; i++) {
          // 统一以字符串读取，数字由调用方 Number() 转换，避免列类型 API 差异
          row[names[i]] = rs.getString(i);
        }
        out.push(row);
      }
      rs.close();
      return out;
    } catch (e) {
      return [];
    }
  }

  queryOne(sql: string, params?: Array<relationalStore.ValueType>): relationalStore.ValuesBucket | undefined {
    const rows = this.queryAll(sql, params);
    return rows.length > 0 ? rows[0] : undefined;
  }

  // ---------- Session ----------
  listSessions(): Session[] {
    return this.queryAll('SELECT * FROM session ORDER BY updated_at DESC').map((r): Session => ({
      sessionId: String(r['session_id']), title: String(r['title']),
      createdAt: Number(r['created_at']), updatedAt: Number(r['updated_at']),
      messageCount: Number(r['message_count'])
    }));
  }

  createSession(title: string): Session {
    const now = Date.now();
    const s: Session = { sessionId: IdUtil.gen('s'), title, createdAt: now, updatedAt: now, messageCount: 0 };
    this.executeSql(
      'INSERT INTO session(session_id,title,created_at,updated_at,message_count) VALUES(?,?,?,?,0)',
      [s.sessionId, s.title, s.createdAt, s.updatedAt]
    );
    return s;
  }

  renameSession(sessionId: string, title: string): void {
    this.executeSql('UPDATE session SET title=?, updated_at=? WHERE session_id=?', [title, Date.now(), sessionId]);
  }

  deleteSession(sessionId: string): void {
    // 事务内清理全部关联数据，避免 citation/feedback/session_memory/sync_state 成为孤儿行
    this.runInTransaction((): void => {
      this.executeSqlStrict(
        'DELETE FROM citation WHERE message_id IN (SELECT message_id FROM message WHERE session_id=?)',
        [sessionId]);
      this.executeSqlStrict(
        'DELETE FROM feedback WHERE message_id IN (SELECT message_id FROM message WHERE session_id=?)',
        [sessionId]);
      this.executeSqlStrict('DELETE FROM message WHERE session_id=?', [sessionId]);
      this.executeSqlStrict('DELETE FROM agent_run WHERE session_id=?', [sessionId]);
      this.executeSqlStrict('DELETE FROM session_memory WHERE session_id=?', [sessionId]);
      this.executeSqlStrict("DELETE FROM sync_state WHERE object_type='session' AND object_id=?", [sessionId]);
      this.executeSqlStrict('DELETE FROM session WHERE session_id=?', [sessionId]);
    });
  }

  clearSession(sessionId: string): void {
    this.executeSql('DELETE FROM message WHERE session_id=?', [sessionId]);
    this.executeSql('UPDATE session SET message_count=0, updated_at=? WHERE session_id=?', [Date.now(), sessionId]);
  }

  touchSession(sessionId: string): void {
    this.executeSql('UPDATE session SET updated_at=? WHERE session_id=?', [Date.now(), sessionId]);
  }

  // ---------- Message ----------
  listMessages(sessionId: string): Message[] {
    const rows = this.queryAll('SELECT * FROM message WHERE session_id=? ORDER BY created_at ASC', [sessionId]);
    return rows.map((r) => this.rowToMessage(r));
  }

  recentAssistantMessage(sessionId: string): Message | undefined {
    const r = this.queryOne(
      "SELECT * FROM message WHERE session_id=? AND role='assistant' ORDER BY created_at DESC LIMIT 1",
      [sessionId]
    );
    return r ? this.rowToMessage(r) : undefined;
  }

  private rowToMessage(r: relationalStore.ValuesBucket): Message {
    const mode = String(r['mode'] ?? '');
    return {
      messageId: String(r['message_id']), sessionId: String(r['session_id']),
      role: String(r['role']) as 'user' | 'assistant', content: String(r['content']),
      mode: (mode === 'llm' || mode === 'rag' || mode === 'multi') ? mode : '',
      serviceId: String(r['service_id'] ?? ''), turnId: String(r['turn_id'] ?? ''),
      createdAt: Number(r['created_at'])
    };
  }

  insertMessage(m: Message): void {
    // 纯 INSERT：消息 id 由 IdUtil 保证唯一；重新生成走 updateMessageContent，
    // 避免 OR REPLACE 路径把 message_count 重复 +1
    this.executeSql(
      `INSERT INTO message(message_id,session_id,role,content,mode,service_id,turn_id,created_at)
       VALUES(?,?,?,?,?,?,?,?)`,
      [m.messageId, m.sessionId, m.role, m.content, m.mode || null, m.serviceId || null, m.turnId || null, m.createdAt]
    );
    this.executeSql('UPDATE session SET message_count=message_count+1, updated_at=? WHERE session_id=?',
      [Date.now(), m.sessionId]);
  }

  updateMessageContent(messageId: string, content: string, turnId: string, mode: string): void {
    this.executeSql('UPDATE message SET content=?, turn_id=?, mode=? WHERE message_id=?',
      [content, turnId, mode, messageId]);
  }

  // ---------- Citation ----------
  listCitations(messageId: string): Citation[] {
    return this.queryAll('SELECT * FROM citation WHERE message_id=? AND is_superseded=0', [messageId]).map((r): Citation => ({
      citationId: String(r['citation_id']), messageId: String(r['message_id']),
      chunkId: String(r['chunk_id'] ?? ''), mark: String(r['mark']),
      snippet: String(r['snippet']), docName: String(r['doc_name']),
      isSuperseded: Number(r['is_superseded'])
    }));
  }

  insertCitation(c: Citation): void {
    this.executeSql(
      `INSERT OR REPLACE INTO citation(citation_id,message_id,chunk_id,mark,snippet,doc_name,is_superseded)
       VALUES(?,?,?,?,?,?,0)`,
      [c.citationId, c.messageId, c.chunkId || null, c.mark, c.snippet, c.docName]
    );
  }

  supersedeCitations(messageId: string): void {
    this.executeSql('UPDATE citation SET is_superseded=1 WHERE message_id=?', [messageId]);
  }

  // ---------- Feedback ----------
  getFeedback(messageId: string): Feedback | undefined {
    const r = this.queryOne('SELECT * FROM feedback WHERE message_id=?', [messageId]);
    return r ? {
      feedbackId: String(r['feedback_id']), messageId: String(r['message_id']),
      type: String(r['type']) as 'like' | 'dislike' | 'error', createdAt: Number(r['created_at'])
    } : undefined;
  }

  upsertFeedback(f: Feedback): void {
    this.executeSql(
      `INSERT INTO feedback(feedback_id,message_id,type,created_at) VALUES(?,?,?,?)
       ON CONFLICT(message_id) DO UPDATE SET type=excluded.type, created_at=excluded.created_at`,
      [f.feedbackId, f.messageId, f.type, f.createdAt]
    );
  }

  deleteFeedback(messageId: string): void {
    this.executeSql('DELETE FROM feedback WHERE message_id=?', [messageId]);
  }

  // ---------- KnowledgeBase ----------
  listKnowledgeBases(): KnowledgeBase[] {
    return this.queryAll('SELECT * FROM knowledge_base ORDER BY created_at ASC').map((r): KnowledgeBase => ({
      kbId: String(r['kb_id']), name: String(r['name']), docCount: Number(r['doc_count']),
      isActive: Number(r['is_active']), createdAt: Number(r['created_at']), updatedAt: Number(r['updated_at'])
    }));
  }

  createKnowledgeBase(name: string, setActive: boolean): KnowledgeBase {
    const now = Date.now();
    const kb: KnowledgeBase = {
      kbId: IdUtil.gen('kb'), name, docCount: 0, isActive: setActive ? 1 : 0,
      createdAt: now, updatedAt: now
    };
    this.executeSql(
      'INSERT INTO knowledge_base(kb_id,name,doc_count,is_active,created_at,updated_at) VALUES(?,?,0,?,?,?)',
      [kb.kbId, kb.name, kb.isActive, now, now]
    );
    return kb;
  }

  renameKnowledgeBase(kbId: string, name: string): void {
    this.executeSql('UPDATE knowledge_base SET name=?, updated_at=? WHERE kb_id=?', [name, Date.now(), kbId]);
  }

  deleteKnowledgeBase(kbId: string): void {
    // 事务内级联清理：chunk/vector/index_task/document 一并删除，避免残留
    this.runInTransaction((): void => {
      this.executeSqlStrict(
        'DELETE FROM vector WHERE chunk_id IN (SELECT chunk_id FROM chunk WHERE kb_id=?)', [kbId]);
      this.executeSqlStrict('DELETE FROM chunk WHERE kb_id=?', [kbId]);
      this.executeSqlStrict('DELETE FROM index_task WHERE kb_id=?', [kbId]);
      this.executeSqlStrict('DELETE FROM document WHERE kb_id=?', [kbId]);
      this.executeSqlStrict('DELETE FROM knowledge_base WHERE kb_id=?', [kbId]);
    });
  }

  setActiveKnowledgeBase(kbId: string): void {
    this.executeSql('UPDATE knowledge_base SET is_active=0');
    this.executeSql('UPDATE knowledge_base SET is_active=1, updated_at=? WHERE kb_id=?', [Date.now(), kbId]);
  }

  getActiveKnowledgeBase(): KnowledgeBase | undefined {
    const r = this.queryOne('SELECT * FROM knowledge_base WHERE is_active=1 LIMIT 1', []);
    if (!r) {
      return undefined;
    }
    return {
      kbId: String(r['kb_id']), name: String(r['name']), docCount: Number(r['doc_count']),
      isActive: 1, createdAt: Number(r['created_at']), updatedAt: Number(r['updated_at'])
    };
  }

  // ---------- Document ----------
  listDocuments(kbId: string): Document[] {
    return this.queryAll('SELECT * FROM document WHERE kb_id=? ORDER BY imported_at DESC', [kbId]).map((r) => this.rowToDocument(r));
  }

  getDocument(docId: string): Document | undefined {
    const r = this.queryOne('SELECT * FROM document WHERE doc_id=?', [docId]);
    return r ? this.rowToDocument(r) : undefined;
  }

  private rowToDocument(r: relationalStore.ValuesBucket): Document {
    return {
      docId: String(r['doc_id']), kbId: String(r['kb_id']), fileName: String(r['file_name']),
      fileHash: String(r['file_hash']), fileSize: Number(r['file_size']),
      format: String(r['format']) as 'txt' | 'md' | 'pdf' | 'docx',
      status: String(r['status']) as 'parsing' | 'chunking' | 'embedding' | 'ready' | 'failed',
      chunkCount: Number(r['chunk_count']), failReason: String(r['fail_reason'] ?? ''),
      plainText: String(r['plain_text'] ?? ''), importedAt: Number(r['imported_at'])
    };
  }

  insertDocument(d: Document): void {
    this.executeSql(
      `INSERT OR REPLACE INTO document(doc_id,kb_id,file_name,file_hash,file_size,format,status,chunk_count,fail_reason,plain_text,imported_at)
       VALUES(?,?,?,?,?,?,?,?,?,?,?)`,
      [d.docId, d.kbId, d.fileName, d.fileHash, d.fileSize, d.format, d.status,
        d.chunkCount, d.failReason || null, d.plainText || null, d.importedAt]
    );
    this.executeSql('UPDATE knowledge_base SET doc_count=doc_count+1, updated_at=? WHERE kb_id=?', [Date.now(), d.kbId]);
  }

  updateDocumentStatus(docId: string, status: string, chunkCount: number, failReason: string): void {
    this.executeSql('UPDATE document SET status=?, chunk_count=?, fail_reason=? WHERE doc_id=?',
      [status, chunkCount, failReason || null, docId]);
  }

  updateDocumentText(docId: string, plainText: string): void {
    this.executeSql('UPDATE document SET plain_text=? WHERE doc_id=?', [plainText, docId]);
  }

  /** 标记文档最近一次索引时间（重新索引后刷新"索引于 X"显示） */
  touchDocumentIndexedAt(docId: string): void {
    this.executeSql('UPDATE document SET imported_at=? WHERE doc_id=?', [Date.now(), docId]);
  }

  findDocumentByHash(kbId: string, hash: string): Document | undefined {
    const r = this.queryOne('SELECT * FROM document WHERE kb_id=? AND file_hash=? LIMIT 1', [kbId, hash]);
    return r ? this.rowToDocument(r) : undefined;
  }

  /** 仅清理文档的知识块与向量（保留文档与原文），供重新索引使用 */
  clearDocumentIndex(docId: string): void {
    const target = this.getDocument(docId);
    this.runInTransaction((): void => {
      // 正常清理本文档的 chunk/vector
      this.executeSqlStrict(
        'DELETE FROM vector WHERE chunk_id IN (SELECT chunk_id FROM chunk WHERE doc_id=?)', [docId]);
      this.executeSqlStrict('DELETE FROM chunk WHERE doc_id=?', [docId]);
      // 兼容历史脏数据：旧版 split 生成的 chunk 的 doc_id/kb_id 都是空串，
      // 这些孤儿 chunk 无法通过 docId 命中，必须单独清掉，否则重新索引后仍污染检索。
      this.executeSqlStrict(
        `DELETE FROM vector WHERE chunk_id IN (SELECT chunk_id FROM chunk WHERE doc_id='' OR kb_id='')`);
      this.executeSqlStrict(`DELETE FROM chunk WHERE doc_id='' OR kb_id=''`);
      if (target) {
        this.executeSqlStrict('DELETE FROM index_task WHERE doc_id=?', [docId]);
      }
    });
  }

  deleteDocument(docId: string): void {
    const d = this.getDocument(docId);
    if (!d) {
      return;
    }
    const kbId: string = d.kbId;
    this.runInTransaction((): void => {
      this.executeSqlStrict(
        'DELETE FROM vector WHERE chunk_id IN (SELECT chunk_id FROM chunk WHERE doc_id=?)', [docId]);
      this.executeSqlStrict('DELETE FROM chunk WHERE doc_id=?', [docId]);
      this.executeSqlStrict('DELETE FROM index_task WHERE doc_id=?', [docId]);
      this.executeSqlStrict('DELETE FROM document WHERE doc_id=?', [docId]);
      this.executeSqlStrict(
        'UPDATE knowledge_base SET doc_count=MAX(doc_count-1,0) WHERE kb_id=?', [kbId]);
    });
  }

  // ---------- Chunk / Vector ----------
  getChunk(chunkId: string): Chunk | undefined {
    const r = this.queryOne('SELECT * FROM chunk WHERE chunk_id=?', [chunkId]);
    return r ? {
      chunkId: String(r['chunk_id']), docId: String(r['doc_id']), kbId: String(r['kb_id']),
      seq: Number(r['seq']), content: String(r['content']),
      startOffset: Number(r['start_offset']), endOffset: Number(r['end_offset'])
    } : undefined;
  }

  insertChunk(c: Chunk): void {
    this.executeSql(
      `INSERT OR REPLACE INTO chunk(chunk_id,doc_id,kb_id,seq,content,start_offset,end_offset)
       VALUES(?,?,?,?,?,?,?)`,
      [c.chunkId, c.docId, c.kbId, c.seq, c.content, c.startOffset, c.endOffset]
    );
  }

  insertVector(v: VectorRow): void {
    this.executeSql(
      `INSERT OR REPLACE INTO vector(vector_id,chunk_id,model_id,dim,"values",indexed_at) VALUES(?,?,?,?,?,?)`,
      [v.vectorId, v.chunkId, v.modelId, v.dim, v.values, v.indexedAt]
    );
  }

  listVectorsByKb(kbId: string): VectorView[] {
    const rows = this.queryAll(
      `SELECT v.*, d.file_name AS doc_name, c.seq, c.start_offset, c.content
       FROM vector v JOIN chunk c ON v.chunk_id=c.chunk_id
       JOIN document d ON c.doc_id=d.doc_id
       WHERE c.kb_id=?`, [kbId]
    );
    return rows.map((r): VectorView => ({
      vectorId: String(r['vector_id']), chunkId: String(r['chunk_id']),
      modelId: String(r['model_id']), dim: Number(r['dim']), values: String(r['values']),
      indexedAt: Number(r['indexed_at']), docName: String(r['doc_name']),
      seq: Number(r['seq']), startOffset: Number(r['start_offset']), content: String(r['content'])
    }));
  }

  // ---------- ServiceConfig ----------
  listServices(): ServiceConfig[] {
    return this.queryAll('SELECT * FROM service_config ORDER BY purpose, is_default DESC, fallback_order').map((r): ServiceConfig => ({
      configId: String(r['config_id']), purpose: String(r['purpose']) as 'llm' | 'embedding',
      provider: String(r['provider']), endpoint: String(r['endpoint']),
      apiKey: String(r['api_key']), modelName: String(r['model_name']),
      isDefault: Number(r['is_default']), verifiedAt: Number(r['verified_at'] ?? 0),
      fallbackOrder: Number(r['fallback_order'] ?? 0)
    }));
  }

  upsertService(s: ServiceConfig): void {
    this.executeSql(
      `INSERT OR REPLACE INTO service_config(config_id,purpose,provider,endpoint,api_key,model_name,is_default,verified_at,fallback_order)
       VALUES(?,?,?,?,?,?,?,?,?)`,
      [s.configId, s.purpose, s.provider, s.endpoint, s.apiKey, s.modelName,
        s.isDefault, s.verifiedAt || null, s.fallbackOrder || null]
    );
  }

  deleteService(configId: string): void {
    this.executeSql('DELETE FROM service_config WHERE config_id=?', [configId]);
  }

  clearDefaultService(purpose: string): void {
    this.executeSql('UPDATE service_config SET is_default=0 WHERE purpose=?', [purpose]);
  }

  clearFallbackOrder(purpose: string): void {
    this.executeSql('UPDATE service_config SET fallback_order=NULL WHERE purpose=?', [purpose]);
  }

  // ---------- AppConfig（简化为当前版本单版本快照） ----------
  saveAppConfig(cfg: AppConfigMap): number {
    const version = Date.now();
    this.runInTransaction((): void => {
      this.executeSqlStrict('INSERT INTO app_config_version(version,created_at) VALUES(?,?)', [version, version]);
      const entries: Array<[string, string]> = [
        ['topK', String(cfg.topK)], ['threshold', String(cfg.threshold)],
        ['chunkSize', String(cfg.chunkSize)], ['overlap', String(cfg.overlap)],
        ['citationVisible', cfg.citationVisible ? 'true' : 'false'],
        ['maxRetry', String(cfg.maxRetry)], ['contextWindow', String(cfg.contextWindow)],
        ['summaryThreshold', String(cfg.summaryThreshold)],
        ['retrievalDebug', cfg.retrievalDebug ? 'true' : 'false'],
        ['defaultMode', cfg.defaultMode], ['setupDone', cfg.setupDone ? 'true' : 'false']
      ];
      for (const e of entries) {
        this.executeSqlStrict('INSERT INTO app_config(version,key,value,updated_at) VALUES(?,?,?,?)',
          [version, e[0], e[1], version]);
      }
      this.executeSqlStrict('INSERT OR REPLACE INTO app_config_head(singleton,active_version) VALUES(1,?)', [version]);
      // 只保留激活版本：无任何代码读取历史版本，不清理会无限增长
      this.executeSqlStrict('DELETE FROM app_config WHERE version<>?', [version]);
      this.executeSqlStrict('DELETE FROM app_config_version WHERE version<>?', [version]);
    });
    return version;
  }

  loadAppConfig(): AppConfigMap | undefined {
    const head = this.queryOne('SELECT active_version FROM app_config_head WHERE singleton=1', []);
    if (!head) {
      return undefined;
    }
    const version = Number(head['active_version']);
    const rows = this.queryAll('SELECT key,value FROM app_config WHERE version=?', [version]);
    const map: Record<string, string> = {};
    for (const r of rows) {
      map[String(r['key'])] = String(r['value']);
    }
    return {
      topK: Number(map['topK'] ?? 5), threshold: Number(map['threshold'] ?? 0.6),
      chunkSize: Number(map['chunkSize'] ?? 400), overlap: Number(map['overlap'] ?? 50),
      citationVisible: map['citationVisible'] !== 'false', maxRetry: Number(map['maxRetry'] ?? 2),
      contextWindow: Number(map['contextWindow'] ?? 6),
      summaryThreshold: Number(map['summaryThreshold'] ?? 10),
      retrievalDebug: map['retrievalDebug'] === 'true',
      defaultMode: (map['defaultMode'] ?? 'multi') as 'llm' | 'rag' | 'multi',
      setupDone: map['setupDone'] === 'true'
    };
  }

  // ---------- AgentRun ----------
  // ---------- SessionMemory ----------
  getSessionMemory(sessionId: string): SessionMemory | undefined {
    const r = this.queryOne('SELECT * FROM session_memory WHERE session_id=?', [sessionId]);
    return r ? {
      sessionId: String(r['session_id']), summary: String(r['summary'] ?? ''),
      coveredUntil: Number(r['covered_until'] ?? 0), updatedAt: Number(r['updated_at'] ?? 0)
    } : undefined;
  }

  saveSessionMemory(m: SessionMemory): void {
    this.executeSql(
      'INSERT OR REPLACE INTO session_memory(session_id,summary,covered_until,updated_at) VALUES(?,?,?,?)',
      [m.sessionId, m.summary, m.coveredUntil, m.updatedAt]);
  }

  insertAgentRun(r: AgentRun): void {
    this.executeSql(
      `INSERT OR REPLACE INTO agent_run(run_id,session_id,turn_id,agent_role,input,output,duration_ms,retry_count,is_superseded,created_at)
       VALUES(?,?,?,?,?,?,?,?,0,?)`,
      [r.runId, r.sessionId, r.turnId, r.agentRole, r.input || null, r.output || null,
        r.durationMs, r.retryCount, r.createdAt]
    );
  }

  listAgentRuns(turnId: string): AgentRun[] {
    return this.queryAll('SELECT * FROM agent_run WHERE turn_id=? AND is_superseded=0 ORDER BY created_at', [turnId])
      .map((r): AgentRun => ({
        runId: String(r['run_id']), sessionId: String(r['session_id']), turnId: String(r['turn_id']),
        agentRole: String(r['agent_role']) as 'planner' | 'retriever' | 'generator' | 'verifier' | 'formatter',
        input: String(r['input'] ?? ''), output: String(r['output'] ?? ''),
        durationMs: Number(r['duration_ms']), retryCount: Number(r['retry_count']),
        isSuperseded: Number(r['is_superseded']), createdAt: Number(r['created_at'])
      }));
  }

  supersedeTurn(turnId: string): void {
    this.executeSql('UPDATE agent_run SET is_superseded=1 WHERE turn_id=?', [turnId]);
  }

  // ---------- IndexTask ----------
  upsertIndexTask(t: IndexTask): void {
    this.executeSql(
      `INSERT OR REPLACE INTO index_task(task_id,doc_id,kb_id,total,done,cursor_offset,status,created_at,updated_at)
       VALUES(?,?,?,?,?,?,?,?,?)`,
      [t.taskId, t.docId, t.kbId, t.total, t.done, t.cursorOffset, t.status, t.createdAt, t.updatedAt]
    );
  }

  getIndexTask(taskId: string): IndexTask | undefined {
    const r = this.queryOne('SELECT * FROM index_task WHERE task_id=?', [taskId]);
    return r ? {
      taskId: String(r['task_id']), docId: String(r['doc_id']), kbId: String(r['kb_id']),
      total: Number(r['total']), done: Number(r['done']), cursorOffset: Number(r['cursor_offset']),
      status: String(r['status']) as 'running' | 'paused' | 'done' | 'failed',
      createdAt: Number(r['created_at']), updatedAt: Number(r['updated_at'])
    } : undefined;
  }

  // ---------- SyncState ----------
  listSyncStates(): SyncState[] {
    return this.queryAll('SELECT * FROM sync_state ORDER BY last_synced_at DESC').map((r): SyncState => ({
      syncId: String(r['sync_id']),
      objectType: String(r['object_type']) as 'session' | 'knowledgeBase',
      objectId: String(r['object_id']), deviceId: String(r['device_id']),
      lastSyncedAt: Number(r['last_synced_at']),
      status: String(r['status']) as 'pending' | 'syncing' | 'synced' | 'failed'
    }));
  }

  upsertSyncState(s: SyncState): void {
    this.executeSql(
      `INSERT OR REPLACE INTO sync_state(sync_id,object_type,object_id,device_id,last_synced_at,status)
       VALUES(?,?,?,?,?,?)`,
      [s.syncId, s.objectType, s.objectId, s.deviceId, s.lastSyncedAt, s.status]
    );
  }

  /** 首次启动装载默认知识库 */
  ensureDefaultKb(): KnowledgeBase {
    let kb = this.getActiveKnowledgeBase();
    if (!kb) {
      const all = this.listKnowledgeBases();
      if (all.length > 0) {
        kb = all[0];
        this.setActiveKnowledgeBase(kb.kbId);
        kb.isActive = 1;
      } else {
        kb = this.createKnowledgeBase('默认知识库', true);
      }
    }
    return kb;
  }
}
