import { DatabaseService } from '../database/DatabaseService';
import { Session, Message, Citation, Feedback, FeedbackType, IdUtil, TimeUtil, AskMode } from '../model/Entities';

/** 会话摘要 */
export interface SessionSummary {
  text: string;
  mode: AskMode | '';
}

/** 会话服务（M1） */
export class SessionService {
  private static instance: SessionService = new SessionService();
  static getInstance(): SessionService {
    return SessionService.instance;
  }

  private db(): DatabaseService {
    return DatabaseService.getInstance();
  }

  listSessions(): Session[] {
    return this.db().listSessions();
  }

  createSession(title: string = '新会话'): Session {
    return this.db().createSession(title);
  }

  renameSession(id: string, title: string): void {
    this.db().renameSession(id, title);
  }

  deleteSession(id: string): void {
    this.db().deleteSession(id);
  }

  clearSession(id: string): void {
    this.db().clearSession(id);
  }

  listMessages(sessionId: string): Message[] {
    return this.db().listMessages(sessionId);
  }

  /** 为消息附加引用/反馈/运行记录 */
  enrichMessage(m: Message): Message {
    if (m.role === 'assistant') {
      m.citations = this.db().listCitations(m.messageId);
      m.feedback = this.db().getFeedback(m.messageId) ?? null;
      m.agentRuns = m.turnId ? this.db().listAgentRuns(m.turnId) : [];
    }
    // 从纯文本中解析 [n] 标记计算 noEvidence
    m.noEvidence = false;
    return m;
  }

  insertMessage(m: Message): void {
    this.db().insertMessage(m);
  }

  updateMessage(messageId: string, content: string, turnId: string, mode: string): void {
    this.db().updateMessageContent(messageId, content, turnId, mode);
  }

  insertCitation(c: Citation): void {
    this.db().insertCitation(c);
  }

  submitFeedback(messageId: string, type: FeedbackType): Feedback {
    const fb: Feedback = {
      feedbackId: IdUtil.gen('fb'), messageId, type, createdAt: Date.now()
    };
    this.db().upsertFeedback(fb);
    return this.db().getFeedback(messageId) ?? fb;
  }

  /** 会话列表摘要：取最新一条消息内容 */
  sessionSummary(sessionId: string): SessionSummary {
    const msgs = this.db().listMessages(sessionId);
    if (msgs.length === 0) {
      const empty: SessionSummary = { text: '暂无消息', mode: '' };
      return empty;
    }
    const last = msgs[msgs.length - 1];
    let text = last.content.replace(/\s+/g, ' ').substring(0, 40);
    if (last.mode) {
      const label = last.mode === 'llm' ? '快速问答' : last.mode === 'rag' ? '检索问答' : '严谨问答';
      text = `[${label}] ${text}`;
    }
    const result: SessionSummary = { text: text, mode: last.mode };
    return result;
  }

  /** 获取会话标题（用于卡片） */
  getSessionTitle(sessionId: string): string {
    const all = this.db().listSessions();
    const s = all.find((x) => x.sessionId === sessionId);
    return s ? s.title : 'ArkFlux';
  }
}
