import {
  AgentRole, AgentRun, AskMode, Candidate, Citation, Message, IdUtil, SessionMemory, AppConfigMap
} from '../model/Entities';
import { DatabaseService } from '../database/DatabaseService';
import { ConfigService } from './ConfigService';
import { LlmService } from './LlmService';
import { RetrievalService } from './RetrievalService';

export interface AgentEvent {
  type: 'state' | 'agent' | 'answer' | 'error';
  turnId: string;
  state?: string;
  run?: AgentRun;
  message?: Message;
  errorCode?: string;
}

interface GenPrompt {
  system: string;
  user: string;
}

/** 多库检索聚合结果 */
interface MultiRetrieveResult {
  evidence: Candidate[];
  noEvidence: boolean;
  kbCount: number;
  diag: string;
  lowConfidence: boolean;
}

export interface AskParams {
  sessionId: string;
  question: string;
  mode: AskMode;
  serviceId?: string;
  /** 本次参与检索的知识库 ID 列表；为空/未传时沿用当前激活库（兼容旧调用） */
  kbIds?: string[];
  regenerateOfMessageId?: string;
  /** 流水线阶段事件回调（state/agent/answer/error），供 UI 展示实时进度 */
  onEvent?: (e: AgentEvent) => void;
}

/** 多智能体流水线（M7） */
export class AgentService {
  private static instance: AgentService = new AgentService();
  static getInstance(): AgentService {
    return AgentService.instance;
  }

  private listeners: Map<string, Array<(e: AgentEvent) => void>> = new Map();

  subscribe(turnId: string, cb: (e: AgentEvent) => void): () => void {
    let arr = this.listeners.get(turnId);
    if (!arr) {
      arr = [];
      this.listeners.set(turnId, arr);
    }
    arr.push(cb);
    return () => {
      const list = this.listeners.get(turnId);
      if (list) {
        const idx = list.indexOf(cb);
        if (idx >= 0) {
          list.splice(idx, 1);
        }
      }
    };
  }

  private emit(e: AgentEvent): void {
    const arr = this.listeners.get(e.turnId);
    if (arr) {
      for (const cb of arr) {
        cb(e);
      }
    }
  }

  private state(turnId: string, state: string): void {
    this.emit({ type: 'state', turnId: turnId, state: state });
  }

  private recordRun(sessionId: string, turnId: string, role: AgentRole,
    input: string, output: string, durationMs: number, retry: number): AgentRun {
    const run: AgentRun = {
      runId: IdUtil.gen('run'), sessionId: sessionId, turnId: turnId, agentRole: role,
      input: input, output: output, durationMs: durationMs, retryCount: retry,
      isSuperseded: 0, createdAt: Date.now()
    };
    DatabaseService.getInstance().insertAgentRun(run);
    this.emit({ type: 'agent', turnId: turnId, run: run });
    return run;
  }

  /** 异步执行一轮问答 */
  async ask(params: AskParams): Promise<Message> {
    const db = DatabaseService.getInstance();
    const cfg = ConfigService.getInstance().getAppConfig();
    const turnId = IdUtil.gen('turn');
    const llm = LlmService.getInstance();
    const maxRetry: number = cfg.maxRetry > 0 ? cfg.maxRetry : 2;
    // UI 进度回调复用 listeners 机制，ask 结束后解除订阅
    const unsub: (() => void) | undefined =
      params.onEvent ? this.subscribe(turnId, params.onEvent) : undefined;

    // 重新生成：旧轮次置失效
    if (params.regenerateOfMessageId) {
      const old = this.findMessageById(params.regenerateOfMessageId);
      if (old && old.turnId) {
        db.supersedeTurn(old.turnId);
        db.supersedeCitations(old.messageId);
        db.deleteFeedback(old.messageId);
      }
    }

    this.state(turnId, 'IDLE');
    const mode = params.mode;
    // 会话记忆提前组装：规划与生成都需要
    const history = await this.buildContext(params.sessionId, params.question, cfg, params.serviceId);

    // ---------- 1. 规划 Agent（mode = llm 直接跳过，见 SRS 7.2） ----------
    let route: string = 'retrieval';
    let planOutput = '';
    if (mode !== 'llm') {
      this.state(turnId, 'PLANNING');
      const t0 = Date.now();
      const planUser = (history.length > 0 ? `会话上下文：\n${history}\n\n` : '') + `问题：${params.question}`;
      const planSystem = '你是任务规划助手。判断问题是否需要检索本地知识库：'
        + '闲聊、寒暄、通用常识、创作类问题无需检索。'
        + '输出格式：第一行只能是 ROUTE=fast 或 ROUTE=retrieval；'
        + '若为 retrieval，从第二行起给出 2-3 条检索要点。不要回答问题本身。';
      const planResult = await llm.chat(planUser, planSystem, 0.1, params.serviceId);
      planOutput = planResult.text;
      // RAG 链路固定走检索通道；multi 模式按规划结果分流（意图不明按需检索）
      route = mode === 'multi' ? this.routeOf(planResult.text) : 'retrieval';
      this.recordRun(params.sessionId, turnId, 'planner', planUser,
        `ROUTE=${route}\n${planOutput}`, Date.now() - t0, 0);
    }

    // ---------- 2. 检索 Agent（仅检索通道） ----------
    let evidence: Candidate[] = [];
    let noEvidence = false;
    let lowConfidence = false;
    let retryCount = 0;
    const needRetrieval: boolean = mode !== 'llm' && route === 'retrieval';
    if (needRetrieval) {
      this.state(turnId, 'RETRIEVING');
      const t0 = Date.now();
      // 查询改写（M7-F3）：优先用规划 Agent 给出的检索要点，而不是直接拿元问题
      // （如"课题信息说这是什么课题"）去匹配——后者对长文档块的相似度天然偏低。
      const retrievalQuery = this.rewriteQuery(params.question, planOutput);
      const retrieved = await this.retrieveFromBases(retrievalQuery, params.kbIds);
      evidence = retrieved.evidence;
      noEvidence = retrieved.noEvidence;
      lowConfidence = retrieved.lowConfidence;
      this.recordRun(params.sessionId, turnId, 'retriever',
        retrievalQuery,
        `命中 ${evidence.length} 片段（库 ${retrieved.kbCount} 个）${lowConfidence ? '·低置信' : ''}｜${retrieved.diag}`,
        Date.now() - t0, 0);
    }

    // ---------- 3. 生成 Agent ----------
    this.state(turnId, 'GENERATING');
    const t1 = Date.now();
    let prompt = this.genPrompt(params.question, evidence, history, lowConfidence);
    const genResult = await llm.chat(prompt.user, prompt.system, 0.3, params.serviceId);
    const genFailed: boolean = genResult.error !== undefined;
    let answer: string = genFailed
      ? (genResult.error!.code === 'E200'
        ? '尚未配置可用的模型服务。请前往「设置 → 模型服务」添加并验证 API 凭据后重试。'
        : genResult.error!.message)
      : genResult.text;
    this.recordRun(params.sessionId, turnId, 'generator', prompt.user, answer, Date.now() - t1, 0);

    // ---------- 4. 校验 Agent（仅 multi + 检索通道；快速通道与 llm/rag 跳过） ----------
    let verifySkipped: boolean = false;
    if (mode === 'multi' && route === 'retrieval' && !genFailed && evidence.length > 0) {
      while (true) {
        this.state(turnId, 'VERIFYING');
        const tv = Date.now();
        const evText = this.evidenceText(evidence);
        const verify = await llm.chat(
          `请判断以下答案是否完全基于给定证据，输出"通过"或"不通过"及一句理由。\n\n答案：${answer}\n\n证据：${evText}`,
          '你是事实校验助手。', 0.0, params.serviceId);
        if (verify.error !== undefined) {
          // 校验服务不可用：跳过校验并记录（M7-F5）
          this.recordRun(params.sessionId, turnId, 'verifier', answer,
            '校验服务不可用，跳过校验', Date.now() - tv, retryCount);
          verifySkipped = true;
          break;
        }
        const passed = verify.text.includes('通过') && !verify.text.includes('不通过');
        this.recordRun(params.sessionId, turnId, 'verifier', answer, verify.text, Date.now() - tv, retryCount);
        if (passed) {
          break;
        }
        // 校验不通过且已达上限：整理阶段标注证据不足（M2-F4）
        if (retryCount >= maxRetry) {
          noEvidence = true;
          break;
        }
        // ---------- 回退重检（SRS 7.2：VERIFYING → RETRIEVING，而非直接重生成） ----------
        retryCount++;
        this.state(turnId, 'RETRIEVING');
        const tr = Date.now();
        const reQuery = `${params.question} ${this.verifyHint(verify.text)}`;
        const re = await this.retrieveFromBases(reQuery, params.kbIds);
        if (re.evidence.length > 0) {
          evidence = re.evidence;
          noEvidence = false;
          lowConfidence = re.lowConfidence;
        }
        this.recordRun(params.sessionId, turnId, 'retriever',
          `回退重检：${reQuery}`, `命中 ${evidence.length} 片段`, Date.now() - tr, retryCount);
        if (evidence.length === 0) {
          noEvidence = true;
          break;
        }
        // 用新证据重新生成，再回到校验
        this.state(turnId, 'GENERATING');
        const tg = Date.now();
        prompt = this.genPrompt(params.question, evidence, history, lowConfidence);
        const reGen = await llm.chat(prompt.user, prompt.system, 0.1, params.serviceId);
        if (reGen.error !== undefined) {
          break;
        }
        answer = reGen.text;
        this.recordRun(params.sessionId, turnId, 'generator', prompt.user, answer, Date.now() - tg, retryCount);
      }
    }

    // ---------- 5. 整理 Agent ----------
    this.state(turnId, 'FORMATTING');
    const t2 = Date.now();
    answer = this.formatAnswer(answer);
    this.recordRun(params.sessionId, turnId, 'formatter', answer, answer, Date.now() - t2, retryCount);

    // 构造消息与引用：regenerate 沿用旧消息 id，保证 citation.message_id 与消息一致
    const finalMessageId: string = params.regenerateOfMessageId ?? IdUtil.gen('m');
    const message: Message = {
      messageId: finalMessageId, sessionId: params.sessionId, role: 'assistant',
      content: answer, mode: mode, serviceId: genResult.serviceId, turnId: turnId,
      createdAt: Date.now()
    };
    if (cfg.citationVisible && evidence.length > 0) {
      const cites: Citation[] = [];
      for (let i = 0; i < evidence.length; i++) {
        const c: Citation = {
          citationId: IdUtil.gen('cit'), messageId: finalMessageId,
          chunkId: evidence[i].chunkId, mark: `[${i + 1}]`,
          snippet: evidence[i].snippet, docName: evidence[i].docName,
          isSuperseded: 0, score: evidence[i].score, seq: evidence[i].seq
        };
        cites.push(c);
        db.insertCitation(c);
      }
      message.citations = cites;
    }
    message.noEvidence = noEvidence;
    message.lowConfidence = lowConfidence;

    if (params.regenerateOfMessageId) {
      db.updateMessageContent(params.regenerateOfMessageId, answer, turnId, mode);
    } else {
      db.insertMessage(message);
    }

    this.state(turnId, 'DONE');
    this.emit({ type: 'answer', turnId: turnId, message: message });
    unsub?.();
    return message;
  }

  /**
   * 查询改写：规划 Agent 输出的检索要点（去掉 ROUTE= 行）更适合做向量检索。
   * 若要点为空/过短，回退原问题；最终长度受限避免 prompt 噪音。
   */
  private rewriteQuery(question: string, planOutput: string): string {
    if (planOutput.length === 0) {
      return question;
    }
    const lines: string[] = planOutput.split('\n')
      .map((l) => l.trim())
      .filter((l) => l.length > 0 && !l.toUpperCase().startsWith('ROUTE='));
    const points: string = lines.join(' ').trim();
    if (points.length < 4) {
      return question;
    }
    const rewritten = `${question} ${points}`;
    return rewritten.length > 200 ? rewritten.substring(0, 200) : rewritten;
  }

  /** 解析规划输出中的路由：ROUTE=fast / ROUTE=retrieval，意图不明按需检索 */
  private routeOf(plan: string): string {
    const t: string = plan.toUpperCase();
    if (t.indexOf('ROUTE=FAST') >= 0) {
      return 'fast';
    }
    if (t.indexOf('ROUTE=RETRIEVAL') >= 0) {
      return 'retrieval';
    }
    return 'retrieval';
  }

  private evidenceText(evidence: Candidate[]): string {
    let out: string = '';
    for (let i = 0; i < evidence.length; i++) {
      out += `[${i + 1}] ${evidence[i].docName}：${evidence[i].snippet}\n`;
    }
    return out;
  }

  /** 组装生成 Prompt（证据可选 + 会话记忆 + 低置信提示） */
  private genPrompt(question: string, evidence: Candidate[], history: string,
    lowConfidence: boolean = false): GenPrompt {
    const evText: string = this.evidenceText(evidence);
    let baseSystem: string = evidence.length > 0
      ? '你是基于给定证据回答问题的助手。只依据证据内容回答，在对应结论后用 [数字] 标注引用来源。若证据不足请如实说明。'
      : '你是一个智能问答助手。请简洁准确地回答用户问题。';
    if (lowConfidence && evidence.length > 0) {
      baseSystem += '\n注意：以下证据与问题的匹配度较低（弱相关），请谨慎参考；'
        + '若证据确实与问题无关，请说明依据不足，不要强行套用，也不要编造。';
    }
    const system: string = history.length > 0
      ? `${baseSystem}\n\n以下是本会话最近的对话，回答时请保持上下文一致（不要逐字复述历史）：\n${history}`
      : baseSystem;
    const user: string = evidence.length > 0
      ? `证据：\n${evText}\n\n问题：${question}`
      : question;
    const prompt: GenPrompt = { system: system, user: user };
    return prompt;
  }

  /** 从校验意见中提取用于补充检索的关键词 */
  private verifyHint(text: string): string {
    let t: string = text.replace(/不通过/g, '').replace(/通过/g, '');
    t = t.replace(/\s+/g, ' ').trim();
    return t.length > 60 ? t.substring(0, 60) : t;
  }

  private formatAnswer(text: string): string {
    return text.trim();
  }

  /**
   * 组装会话记忆：
   * - 未摘要历史超过「窗口 + 阈值」时，先把窗口以外的部分滚动摘要并落库；
   * - 始终保留最近 contextWindow 条原文；
   * - 摘要调用失败时退化为原来的窗口截断，不阻塞问答。
   */
  private async buildContext(sessionId: string, currentQuestion: string,
    cfg: AppConfigMap, serviceId?: string): Promise<string> {
    const db = DatabaseService.getInstance();
    const list: Message[] = db.listMessages(sessionId).slice();
    if (list.length > 0) {
      const last: Message = list[list.length - 1];
      if (last.role === 'user' && last.content === currentQuestion) {
        list.pop();
      }
    }
    const mem: SessionMemory | undefined = db.getSessionMemory(sessionId);
    let summary: string = mem ? mem.summary : '';
    const covered: number = mem ? mem.coveredUntil : 0;
    const pending: Message[] = list.filter((m: Message) => m.createdAt > covered);
    const window: number = cfg.contextWindow > 0 ? cfg.contextWindow : 6;
    const threshold: number = cfg.summaryThreshold > 0 ? cfg.summaryThreshold : 10;

    if (pending.length > window + threshold) {
      const cut: number = pending.length - window;
      const toSum: Message[] = pending.slice(0, cut);
      const newSummary: string = await this.summarize(summary, toSum, serviceId);
      if (newSummary.length > 0) {
        const record: SessionMemory = {
          sessionId: sessionId, summary: newSummary,
          coveredUntil: toSum[toSum.length - 1].createdAt, updatedAt: Date.now()
        };
        db.saveSessionMemory(record);
        summary = newSummary;
        return this.composeHistory(summary, pending.slice(cut));
      }
    }
    const recentStart: number = Math.max(0, pending.length - window);
    return this.composeHistory(summary, pending.slice(recentStart));
  }

  private composeHistory(summary: string, recent: Message[]): string {
    let out: string = '';
    if (summary.length > 0) {
      out += `【较早对话摘要】${summary}\n`;
    }
    for (const m of recent) {
      let c: string = m.content.replace(/\s+/g, ' ').trim();
      if (c.indexOf('尚未配置可用的模型服务') >= 0) {
        continue;
      }
      if (c.length > 240) {
        c = c.substring(0, 240) + '…';
      }
      out += `${m.role === 'user' ? '用户' : '助手'}：${c}\n`;
    }
    return out.trim();
  }

  /** 滚动摘要：已有摘要 + 新增对话 → 新摘要 */
  private async summarize(prev: string, msgs: Message[], serviceId?: string): Promise<string> {
    let dialog: string = '';
    for (const m of msgs) {
      let c: string = m.content.replace(/\s+/g, ' ').trim();
      if (c.length > 300) {
        c = c.substring(0, 300) + '…';
      }
      dialog += `${m.role === 'user' ? '用户' : '助手'}：${c}\n`;
    }
    const user: string = (prev.length > 0 ? `已有摘要：\n${prev}\n\n` : '')
      + `新增对话：\n${dialog}\n\n`
      + '请输出更新后的摘要：保留用户目标与背景、关键事实与结论、未解决问题、明确偏好；'
      + '不超过 300 字；只输出摘要正文。';
    const res = await LlmService.getInstance()
      .chat(user, '你是对话摘要助手，只输出摘要正文，不要寒暄。', 0.2, serviceId);
    return res.error !== undefined ? '' : res.text.trim();
  }

  /**
   * 从指定知识库列表检索并聚合证据：
   * - kbIds 为空/未传 → 沿用当前激活库（兼容旧调用）
   * - 逐库调用 RetrievalService（复用其按 kbId 的向量缓存）
   * - 按 chunkId 去重、按相似度降序，截断到 topK
   */
  private async retrieveFromBases(question: string, kbIds?: string[]): Promise<MultiRetrieveResult> {
    let targets: string[] = (kbIds ?? []).filter((id) => id.length > 0);
    if (targets.length === 0) {
      const active = this.getActiveKbId();
      targets = active.length > 0 ? [active] : [];
    }
    if (targets.length === 0) {
      const emptyResult: MultiRetrieveResult = {
        evidence: [], noEvidence: true, kbCount: 0,
        diag: '未找到激活知识库，请先在「知识库」页创建并激活一个库',
        lowConfidence: false
      };
      return emptyResult;
    }
    const cfg: AppConfigMap = ConfigService.getInstance().getAppConfig();
    const topK: number = cfg.topK > 0 ? cfg.topK : 5;
    const merged: Candidate[] = [];
    const seen: Set<string> = new Set<string>();
    const diagParts: string[] = [];
    let anyLowConfidence = false;
    for (const kbId of targets) {
      const r = await RetrievalService.getInstance().retrieve(question, kbId);
      for (const c of r.evidence) {
        if (seen.has(c.chunkId)) {
          continue;
        }
        seen.add(c.chunkId);
        merged.push(c);
      }
      anyLowConfidence = anyLowConfidence || r.lowConfidence;
      diagParts.push(`库向量${r.diagTotal}/同源${r.diagSameSource}/最高分${r.diagTopScore.toFixed(2)}`
        + `/查询源${r.diagSourceId}/库源[${r.diagLibSources}]`);
    }
    merged.sort((a, b) => b.score - a.score);
    const evidence = merged.slice(0, topK);
    const result: MultiRetrieveResult = {
      evidence: evidence, noEvidence: evidence.length === 0, kbCount: targets.length,
      diag: diagParts.join('；'), lowConfidence: anyLowConfidence
    };
    return result;
  }

  private getActiveKbId(): string {
    const kb = DatabaseService.getInstance().getActiveKnowledgeBase();
    return kb ? kb.kbId : '';
  }

  private findMessageById(id: string): Message | undefined {
    const rows = DatabaseService.getInstance()
      .queryAll('SELECT * FROM message WHERE message_id=?', [id]);
    if (rows.length === 0) {
      return undefined;
    }
    const r = rows[0];
    const m: Message = {
      messageId: String(r['message_id']), sessionId: String(r['session_id']),
      role: String(r['role']) as 'user' | 'assistant', content: String(r['content']),
      mode: '', serviceId: '', turnId: String(r['turn_id'] ?? ''),
      createdAt: Number(r['created_at'])
    };
    return m;
  }
}
