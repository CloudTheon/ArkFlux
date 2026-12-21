import { DatabaseService } from '../database/DatabaseService';
import {
  KnowledgeBase, Document, DocFormat, DocStatus, Chunk, VectorRow,
  IndexTask, IdUtil, TimeUtil
} from '../model/Entities';
import { ConfigService } from './ConfigService';
import { DocParserService } from './DocParserService';
import { EmbeddingService } from './EmbeddingService';
import { AppStorageHost } from '../common/AppStorageHost';

/** 知识库与文档服务（M5/M6/M8） */
export class KnowledgeService {
  private static instance: KnowledgeService = new KnowledgeService();
  static getInstance(): KnowledgeService {
    return KnowledgeService.instance;
  }

  private db(): DatabaseService {
    return DatabaseService.getInstance();
  }

  listBases(): KnowledgeBase[] {
    return this.db().listKnowledgeBases();
  }

  createBase(name: string, setActive: boolean): KnowledgeBase {
    return this.db().createKnowledgeBase(name, setActive);
  }

  setActive(kbId: string): void {
    this.db().setActiveKnowledgeBase(kbId);
  }

  listDocuments(kbId: string): Document[] {
    return this.db().listDocuments(kbId);
  }

  getDocument(docId: string): Document | undefined {
    return this.db().getDocument(docId);
  }

  deleteDocument(docId: string): void {
    this.db().deleteDocument(docId);
  }

  /**
   * 导入文档：解析 → 切分 → 向量化 → 入库
   * @param onProgress 进度回调
   */
  async importDocument(kbId: string, fileName: string, content: string,
    onProgress?: (done: number, total: number, phase: string) => void): Promise<Document> {
    const db = this.db();
    const format = DocParserService.detectFormat(fileName);
    const hash = DocParserService.hash(content);
    const now = Date.now();

    // 重复检测
    const dup = db.findDocumentByHash(kbId, hash);
    if (dup) {
      return dup;
    }

    const doc: Document = {
      docId: IdUtil.gen('doc'), kbId, fileName, fileHash: hash,
      fileSize: content.length, format, status: 'parsing',
      chunkCount: 0, failReason: '', plainText: content, importedAt: now
    };
    db.insertDocument(doc);

    try {
      onProgress?.(0, 3, '解析中');
      const plain = DocParserService.parse(content, format);
      db.updateDocumentText(doc.docId, plain);

      onProgress?.(1, 3, '切分中');
      const cfg = ConfigService.getInstance().getAppConfig();
      const chunks = DocParserService.split(plain, cfg.chunkSize, cfg.overlap);
      if (chunks.length === 0) {
        throw new Error('E301 文档内容为空');
      }

      onProgress?.(2, 3, '向量化中');
      const task = await this.indexChunks(doc, chunks, onProgress);
      db.updateDocumentStatus(doc.docId, 'ready', chunks.length, '');
      AppStorageHost.toast(`已导入《${fileName}》· ${chunks.length} 块（任务 ${task.taskId}）`);
    } catch (e) {
      const reason = e instanceof Error ? e.message : 'E301 解析失败';
      db.updateDocumentStatus(doc.docId, 'failed', 0, reason);
      throw new Error(reason);
    }
    return db.getDocument(doc.docId) ?? doc;
  }

  /** 重新索引：删除旧向量后重建 */
  async reindex(docId: string, onProgress?: (done: number, total: number) => void): Promise<void> {
    const doc = this.db().getDocument(docId);
    if (!doc) {
      return;
    }
    // 先清掉旧的知识块/向量（否则旧来源错配的向量残留，继续污染检索），再重建
    this.db().clearDocumentIndex(docId);
    const chunks = DocParserService.split(doc.plainText,
      ConfigService.getInstance().getAppConfig().chunkSize,
      ConfigService.getInstance().getAppConfig().overlap);
    await this.indexChunks(doc, chunks, onProgress);
    this.db().updateDocumentStatus(docId, 'ready', chunks.length, '');
    // 刷新索引时间，否则详情页"索引于 X"仍显示旧时间，看起来像没生效
    this.db().touchDocumentIndexedAt(docId);
  }

  private async indexChunks(doc: Document, chunks: Chunk[],
    onProgress?: (done: number, total: number, phase: string) => void): Promise<IndexTask> {
    const db = this.db();
    const task: IndexTask = {
      taskId: IdUtil.gen('task'), docId: doc.docId, kbId: doc.kbId,
      total: chunks.length, done: 0, cursorOffset: 0, status: 'running',
      createdAt: Date.now(), updatedAt: Date.now()
    };
    db.upsertIndexTask(task);
    const batchSize = 16;
    for (let i = 0; i < chunks.length; i += batchSize) {
      const batch = chunks.slice(i, i + batchSize);
      // 用本次实际向量来源落库：服务失败回落哈希时标 'local-hash'，
      // 保证与查询侧同源匹配，避免"标服务名却是哈希向量"导致检索全空。
      const outcome = await EmbeddingService.embedWithSource(batch.map((c) => c.content));
      const vectors: number[][] = outcome.vectors;
      const modelId: string = outcome.sourceId;
      for (let j = 0; j < batch.length; j++) {
        const c = batch[j];
        // 关键：DocParserService.split 生成的 chunk 的 docId/kbId 是空字符串，
        // 必须先回填，否则 chunk.kb_id='' 导致 listVectorsByKb 联表查不到任何向量，
        // 检索永远"库向量0"。这是此前检索全空的真正根因。
        c.docId = doc.docId;
        c.kbId = doc.kbId;
        db.insertChunk(c);
        const v: VectorRow = {
          vectorId: IdUtil.gen('vec'), chunkId: c.chunkId, modelId,
          dim: vectors[j]?.length ?? 0,
          values: JSON.stringify(vectors[j] ?? []),
          indexedAt: Date.now()
        };
        db.insertVector(v);
      }
      task.done = Math.min(i + batchSize, chunks.length);
      task.cursorOffset = task.done;
      task.updatedAt = Date.now();
      db.upsertIndexTask(task);
      onProgress?.(task.done, task.total, '向量化中');
    }
    task.status = 'done';
    task.updatedAt = Date.now();
    db.upsertIndexTask(task);
    return task;
  }

  getIndexTask(taskId: string): IndexTask | undefined {
    return this.db().getIndexTask(taskId);
  }
}
