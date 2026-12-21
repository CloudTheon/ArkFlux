import { pasteboard } from '@kit.BasicServicesKit';
import { C, FontSize, Radius, Space, modeMeta } from '../../common/DesignTokens';
import { NavBar } from '../../components/CommonComponents';
import { AppIcon } from '../../components/Icons';
import { SessionService } from '../../services/SessionService';
import { AgentService, AgentEvent } from '../../services/AgentService';
import { ConfigService } from '../../services/ConfigService';
import { KnowledgeService } from '../../services/KnowledgeService';
import { DatabaseService } from '../../database/DatabaseService';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';
import {
  Message, Citation, AgentRun, ServiceConfig, AskMode, TimeUtil, IdUtil
} from '../../model/Entities';
import { ModePicker } from './ModePicker';
import { ModelPicker } from './ModelPicker';
import { KnowledgePicker } from './KnowledgePicker';
import { CitationSheet } from './CitationSheet';
import { AgentPanel } from './AgentPanel';
import { DocumentImportService } from '../../services/DocumentImportService';
import { Motion } from '../../common/Motion';

@Component
export struct ChatPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp('app.citationVisible') citationVisible: boolean = true;
  navStack: NavPathStack = new NavPathStack();
  @State private sessionId: string = '';
  @State private title: string = '新会话';
  @State private messages: Message[] = [];
  @State private inputText: string = '';
  @State private mode: AskMode = 'multi';
  @State private selectedServiceId: string = '';
  @State private selectedServiceName: string = '自动 · 默认';
  /** "自动"模式下当前实际会使用的默认 LLM 服务名（来自 ConfigService 内存态） */
  @State private autoServiceName: string = '自动 · 默认';
  @State private generating: boolean = false;
  @State private progressText: string = '';
  @State private showModePicker: boolean = false;
  @State private showModelPicker: boolean = false;
  @State private showKnowledgePicker: boolean = false;
  /** 本次/后续提问参与检索的知识库；空数组表示沿用全局激活库 */
  @State private selectedKbIds: string[] = [];
  @State private knowledgeLabel: string = '知识库 · 激活库';
  @State private showCitation: boolean = false;
  @State private activeCitation: Citation[] = [];
  @State private showAgentPanel: boolean = false;
  @State private activeRuns: AgentRun[] = [];
  @State private importHint: string = '';
  @State private regenerateOfId: string = '';
  /** 生成中指示点的呼吸动画开关 */
  @State private pulseOn: boolean = false;

  private listScroller: Scroller = new Scroller();
  private sessionService: SessionService = SessionService.getInstance();
  private agentService: AgentService = AgentService.getInstance();
  private cfg: ConfigService = ConfigService.getInstance();

  aboutToAppear(): void {
    // sessionId 为空是合法的"尚未落库的新会话"状态：
    // 点 + 进入时不建会话，首次发送消息时才创建，避免空白会话污染列表。
    this.sessionId = AppStorage.get<string>('app.currentSessionId') ?? '';
    const sessions = this.sessionService.listSessions();
    const cur = sessions.find((s) => s.sessionId === this.sessionId);
    if (cur) {
      this.title = cur.title;
    }
    // 会话内默认沿用上一条 assistant 消息的 mode
    const last = this.sessionService.listMessages(this.sessionId);
    const lastAI = last.filter((m) => m.role === 'assistant').pop();
    if (lastAI && lastAI.mode) {
      this.mode = lastAI.mode;
    } else {
      this.mode = this.cfg.getAppConfig().defaultMode;
    }
    this.refreshAutoServiceName();
    this.selectedServiceName = this.autoServiceName;
    this.loadMessages();
  }

  /**
   * ForEach 的 key 带上反馈/引用/执行记录的动态版本。
   * Message 是普通对象（非 @Observed），enrichMessage 追加的 citations/feedback/agentRuns
   * 若 key 只用 messageId，ArkUI 会复用旧 ListItem，气泡内的这些状态不刷新，
   * 表现为"点赞踩无效果""查看执行过程为空"。key 变化会强制重建气泡。
   */
  private messageKey(m: Message): string {
    const fb = m.feedback ? m.feedback.type + m.feedback.createdAt : '-';
    return `${m.messageId}_c${m.citations?.length ?? 0}_r${m.agentRuns?.length ?? 0}`
      + `_f${fb}_n${m.noEvidence ? 1 : 0}_l${m.lowConfidence ? 1 : 0}`;
  }

  /** 应用知识库多选结果，并生成入口处的显示文案 */
  private applyKnowledgeSelection(ids: string[]): void {
    this.selectedKbIds = ids.slice();
    if (ids.length === 0) {
      this.knowledgeLabel = '知识库 · 激活库';
      return;
    }
    if (ids.length === 1) {
      const kb = KnowledgeService.getInstance().listBases().find((b) => b.kbId === ids[0]);
      this.knowledgeLabel = `知识库 · ${kb ? kb.name : '1 个库'}`;
      return;
    }
    this.knowledgeLabel = `知识库 · ${ids.length} 个库`;
  }

  /** 用首个问题生成会话标题：去空白、压缩换行、截断到 24 字 */
  private titleFromQuestion(question: string): string {
    const t = question.replace(/\s+/g, ' ').trim();
    if (t.length === 0) {
      return '新会话';
    }
    return t.length > 24 ? `${t.substring(0, 24)}…` : t;
  }

  /** 刷新"自动"模式下实际生效的默认模型名，未配置或未验证时给出明确提示 */
  private refreshAutoServiceName(): void {
    const def = this.cfg.getDefaultService('llm');
    if (def && def.verifiedAt > 0) {
      this.autoServiceName = `自动 · ${def.provider}/${def.modelName}`;
    } else if (def) {
      this.autoServiceName = '自动 · 默认未验证';
    } else {
      this.autoServiceName = '自动 · 未配置模型';
    }
  }

  private loadMessages(): void {
    const msgs = this.sessionService.listMessages(this.sessionId);
    this.messages = msgs.map((m) => this.sessionService.enrichMessage(m));
    if (msgs.length > 0) {
      // 等列表完成布局后再滚动，避免新消息停留在视口外
      setTimeout(() => {
        this.listScroller.scrollEdge(Edge.Bottom);
      }, 40);
    }
  }

  build() {
    Stack() {
      Column() {
        NavBar({
          title: this.title,
          showBack: true,
          onBack: () => this.navStack.pop()
        })
        .height(50)
        .backgroundColor(C('card', this.isDark))

        // 消息列表
        List({ scroller: this.listScroller }) {
          ForEach(this.messages, (m: Message) => {
            ListItem() {
              this.messageBubble(m)
            }
          }, (m: Message) => this.messageKey(m))
        }.width('100%')
        .layoutWeight(1)
        .padding({ left: Space.sm, right: Space.sm, top: Space.sm })
        .edgeEffect(EdgeEffect.None)
        .onClick(() => {
          this.showModePicker = false;
          this.showModelPicker = false;
          this.showKnowledgePicker = false;
        })

        // 复合输入组件
        this.compositeInput()
      }
      .width('100%').height('100%')
      .backgroundColor(C('bgCanvas', this.isDark))

      // 浮层：组件常驻，内部按 visible 挂载，保证进出场动画生效
      ModePicker({
        visible: this.showModePicker,
        current: this.mode,
        onSelect: (m: AskMode) => { this.mode = m; this.showModePicker = false; },
        onClose: () => this.showModePicker = false
      })
      ModelPicker({
        visible: this.showModelPicker,
        selectedId: this.selectedServiceId,
        onClose: () => this.showModelPicker = false,
        onSelect: (id: string, name: string) => {
          this.selectedServiceId = id;
          this.selectedServiceName = id.length === 0 ? this.autoServiceName : name;
          this.showModelPicker = false;
        },
        onGotoSettings: () => { this.navStack.pushPathByName('Credential', null); }
      })
      KnowledgePicker({
        visible: this.showKnowledgePicker,
        selectedIds: this.selectedKbIds,
        onClose: () => this.showKnowledgePicker = false,
        onConfirm: (ids: string[]) => this.applyKnowledgeSelection(ids)
      })
      CitationSheet({
        visible: this.showCitation,
        cites: this.activeCitation,
        onClose: () => this.showCitation = false,
        onJump: (chunkId: string) => this.jumpToSource(chunkId)
      })
      AgentPanel({
        visible: this.showAgentPanel,
        runs: this.activeRuns,
        mode: this.mode,
        onClose: () => this.showAgentPanel = false
      })
    }
    .width('100%').height('100%')
  }

  @Builder
  messageBubble(m: Message) {
    Column() {
      Row() {
        if (m.role === 'user') {
          Blank()
          Column() {
            Text(m.content)
              .fontSize(FontSize.body)
              .fontColor(C('userInk', this.isDark))
              .lineHeight(21)
              .padding({ left: 13, right: 13, top: 10, bottom: 10 })
              .backgroundColor(C('user', this.isDark))
              .borderRadius({ topLeft: 14, topRight: 14, bottomLeft: 14, bottomRight: 4 })
            Text(TimeUtil.hhmm(m.createdAt))
              .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              .margin({ top: 4 })
          }.alignItems(HorizontalAlign.End)
        } else {
          Column() {
            if (m.noEvidence) {
              Row() {
                Text('⚠').fontSize(FontSize.small)
                Text('未在知识库中找到足够依据。以下回答由模型直接生成，请谨慎参考。')
                  .fontSize(FontSize.small).fontColor(C('warn', this.isDark)).margin({ left: 4 })
              }
              .padding(9).backgroundColor(C('warnSoft', this.isDark))
              .borderRadius(Radius.chip).width('100%').margin({ bottom: 8 })
            } else if (m.lowConfidence) {
              Row() {
                Text('⚠').fontSize(FontSize.small)
                Text('以下引用与问题匹配度较低，答案仅供参考，请核对原文。')
                  .fontSize(FontSize.small).fontColor(C('warn', this.isDark)).margin({ left: 4 })
              }
              .padding(9).backgroundColor(C('warnSoft', this.isDark))
              .borderRadius(Radius.chip).width('100%').margin({ bottom: 8 })
            }
            Text(this.richAnswer(m.content))
              .fontSize(FontSize.body).fontColor(C('t1', this.isDark)).lineHeight(22)
              .padding({ left: 13, right: 13, top: 10, bottom: 10 })
              .backgroundColor(C('card', this.isDark))
              .border({ width: 1, color: m.noEvidence ? C('warn', this.isDark) : C('line', this.isDark) })
              .borderRadius({ topLeft: 14, topRight: 14, bottomLeft: 4, bottomRight: 14 })
              .onClick(() => {
                if (this.citationVisible && m.citations && m.citations.length > 0) {
                  this.activeCitation = m.citations;
                  this.showCitation = true;
                }
              })
            if (this.citationVisible && m.citations && m.citations.length > 0) {
              Text(`引用 ${m.citations.length} 篇文档 · 点击标记查看原文`)
                .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 6 })
            }
            Row({ space: 2 }) {
              Text('复制').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .onClick(() => this.copyAnswer(m.content))
              Text('分享').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .onClick(() => this.copyAnswer(m.content))
              Text('重新生成').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .onClick(() => { this.regenerateOfId = m.messageId; this.doAsk(this.inputText || this.lastUserQuestion()); })
              Text(m.feedback?.type === 'like' ? '赞✓' : '赞')
                .fontSize(FontSize.caption)
                .fontColor(m.feedback?.type === 'like' ? C('accent', this.isDark) : C('t3', this.isDark))
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .onClick(() => this.feedback(m.messageId, 'like'))
              Text(m.feedback?.type === 'dislike' ? '踩✓' : '踩')
                .fontSize(FontSize.caption)
                .fontColor(m.feedback?.type === 'dislike' ? C('accent', this.isDark) : C('t3', this.isDark))
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .onClick(() => this.feedback(m.messageId, 'dislike'))
            }.margin({ top: 4 })
            if (m.agentRuns && m.agentRuns.length > 0) {
              Text('查看执行过程 ›').fontSize(FontSize.caption).fontColor(C('accent', this.isDark))
                .margin({ top: 4 }).onClick(() => {
                  // 不依赖 @Builder 闭包里的 m 快照：按 messageId 从响应式 messages 里现取，
                  // 再回退 DB，保证拿到的一定是最新一轮的执行记录。
                  const fresh = this.messages.find((x) => x.messageId === m.messageId);
                  let runs: AgentRun[] = fresh?.agentRuns ?? [];
                  if (runs.length === 0 && fresh?.turnId) {
                    runs = DatabaseRuns.load(fresh.turnId);
                  }
                  if (runs.length === 0 && m.turnId) {
                    runs = DatabaseRuns.load(m.turnId);
                  }
                  this.activeRuns = runs.slice();
                  this.showAgentPanel = true;
                })
            }
          }.alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .margin({ bottom: Space.sm })
    }
    .width('100%')
  }

  @Builder
  compositeInput() {
    Column() {
      Row({ space: 4 }) {
        Text(modeMeta(this.mode).label)
          .fontSize(FontSize.caption)
          .fontColor(C('accent', this.isDark))
          .backgroundColor(C('accentSoft', this.isDark))
          .borderRadius(Radius.pill)
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.showModePicker = true)
        Text(this.selectedServiceName)
          .fontSize(FontSize.caption)
          .fontColor(C('t2', this.isDark))
          .backgroundColor(C('card2', this.isDark))
          .borderRadius(Radius.pill)
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.showModelPicker = true)
        Text(this.knowledgeLabel)
          .fontSize(FontSize.caption)
          .fontColor(this.selectedKbIds.length > 0 ? C('accent', this.isDark) : C('t2', this.isDark))
          .backgroundColor(C('card2', this.isDark))
          .borderRadius(Radius.pill)
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.showKnowledgePicker = true)
        Blank()
        Row() {
          AppIcon({ name: 'plus', iconSize: 17, iconColor: C('t2', this.isDark) })
        }
        .width(30).height(30)
        .justifyContent(FlexAlign.Center)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => this.importDocument())
      }
      .width('100%').height(38)

      Row() {
        TextInput({ placeholder: '继续追问，或输入新问题…', text: this.inputText })
          .onChange((v: string) => this.inputText = v)
          .layoutWeight(1)
          .height(44)
          .fontSize(FontSize.body)
          .fontColor(C('t1', this.isDark))
          .backgroundColor(Color.Transparent)
          .onSubmit(() => this.doAsk(this.inputText))
        Button('发送')
          .height(34)
          .fontSize(FontSize.small)
          .backgroundColor(this.generating ? C('graySoft', this.isDark) : C('brand', this.isDark))
          .fontColor(this.generating ? C('t3', this.isDark) : C('brandInk', this.isDark))
          .borderRadius(Radius.btn)
          .enabled(!this.generating && this.inputText.trim().length > 0)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.doAsk(this.inputText))
      }
      .width('100%')

      if (this.generating && this.progressText.length > 0) {
        Row({ space: 6 }) {
          Circle()
            .width(6).height(6)
            .fill(C('accent', this.isDark))
            .opacity(this.pulseOn ? 1 : 0.25)
            .animation({
              duration: 700,
              curve: Curve.EaseInOut,
              iterations: -1,
              playMode: PlayMode.Alternate
            })
            .onAppear(() => {
              this.pulseOn = true;
            })
          Text(this.progressText).fontSize(FontSize.caption)
            .fontColor(C('accent', this.isDark))
        }
        .margin({ top: 2 })
      } else {
        Text(modeMeta(this.mode).desc + ' 仅对下一条提问生效。')
          .fontSize(10).fontColor(C('t3', this.isDark))
          .lineHeight(15).margin({ top: 2 })
      }
      if (this.importHint.length > 0) {
        Text(this.importHint).fontSize(FontSize.caption)
          .fontColor(C('ok', this.isDark)).backgroundColor(C('okSoft', this.isDark))
          .borderRadius(Radius.chip).padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding(Space.sm)
    .backgroundColor(C('card', this.isDark))
    .border({ width: 1, color: C('line', this.isDark) })
    .borderRadius(14)
    .margin({ left: Space.sm, right: Space.sm, bottom: Space.sm })
  }

  /** 内联 [n] 角标： ArkUI Text 不支持富文本混排时用占位符方案 */
  private richAnswer(content: string): string {
    return content;
  }

  private lastUserQuestion(): string {
    const users = this.messages.filter((m) => m.role === 'user');
    return users.length > 0 ? users[users.length - 1].content : '';
  }

  private async doAsk(question: string): Promise<void> {
    const q = question.trim();
    if (q.length === 0 || this.generating) {
      return;
    }
    const db = DatabaseService.getInstance();
    if (!db.isAvailable()) {
      AppStorageHost.toast('本地存储不可用，请重启应用后重试');
      return;
    }
    this.inputText = '';
    this.generating = true;
    this.progressText = '正在思考…';
    const regenerating: boolean = this.regenerateOfId.length > 0;

    // 首次发送：此时才真正创建会话，并用首问内容自动生成标题（#8 + #9）
    if (!this.sessionId) {
      const created = this.sessionService.createSession(this.titleFromQuestion(q));
      this.sessionId = created.sessionId;
      this.title = created.title;
      AppStorage.setOrCreate<string>(AppKeys.CURRENT_SESSION_ID, this.sessionId);
    }

    try {
      // 重新生成复用既有用户轮次，不重复插入用户消息
      if (!regenerating) {
        const userMsg: Message = {
          messageId: IdUtil.gen('m'), sessionId: this.sessionId, role: 'user',
          content: q, mode: '', serviceId: '', turnId: '', createdAt: Date.now()
        };
        this.sessionService.insertMessage(userMsg);
        this.loadMessages();
      }
      const answer = await this.agentService.ask({
        sessionId: this.sessionId, question: q, mode: this.mode,
        serviceId: this.selectedServiceId || undefined,
        kbIds: this.selectedKbIds.slice(),
        regenerateOfMessageId: this.regenerateOfId || undefined,
        onEvent: (e: AgentEvent) => this.onAgentEvent(e)
      });
      this.activeRuns = DatabaseRuns.load(answer.turnId);
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : '未知错误';
      AppStorageHost.toast(`问答失败：${msg}`);
    } finally {
      // 无论成功失败都必须复位，避免按钮一直处于"生成中"不可用
      this.regenerateOfId = '';
      this.generating = false;
      this.progressText = '';
      this.selectedServiceId = '';
      this.refreshAutoServiceName();
      this.selectedServiceName = this.autoServiceName;
      this.loadMessages();
    }
  }

  /** 流水线阶段事件 → 底部进度文案 */
  private onAgentEvent(e: AgentEvent): void {
    if (e.type === 'state' && e.state !== undefined) {
      this.progressText = this.stateText(e.state);
    }
  }

  private stateText(state: string): string {
    if (state === 'PLANNING') {
      return '正在规划…';
    }
    if (state === 'RETRIEVING') {
      return '正在检索知识库…';
    }
    if (state === 'GENERATING') {
      return '正在生成回答…';
    }
    if (state === 'VERIFYING') {
      return '正在校验…';
    }
    if (state === 'FORMATTING') {
      return '正在整理…';
    }
    return '正在思考…';
  }

  private feedback(messageId: string, type: 'like' | 'dislike'): void {
    // submitFeedback 已写库并回读当前反馈，直接就地更新气泡状态，
    // 再重建列表，确保点击有可见反馈（不依赖 ListItem 复用导致的状态不刷新）
    const saved = this.sessionService.submitFeedback(messageId, type);
    const target = this.messages.find((m) => m.messageId === messageId);
    if (target) {
      target.feedback = saved;
    }
    this.messages = this.messages.slice();
    AppStorageHost.toast(type === 'like' ? '已点赞' : '已点踩');
  }

  /** 真实写入系统剪贴板；「分享」入口暂复用复制（ShareKit 未接入） */
  private async copyAnswer(content: string): Promise<void> {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(
        pasteboard.MIMETYPE_TEXT_PLAIN, content);
      await pasteboard.getSystemPasteboard().setData(data);
      AppStorageHost.toast('已复制到剪贴板');
    } catch (e) {
      AppStorageHost.toast('复制失败，请重试');
    }
  }

  private jumpToSource(chunkId: string): void {
    if (!chunkId) {
      AppStorageHost.toast('来源文档已删除，无法跳转');
      return;
    }
    const chunk = DatabaseService.getInstance().getChunk(chunkId);
    if (!chunk) {
      AppStorageHost.toast('来源片段已失效，可能文档已被删除或重新索引');
      return;
    }
    AppStorage.setOrCreate<string>('app.currentDocId', chunk.docId);
    AppStorage.setOrCreate<string>('app.locateChunkId', chunkId);
    this.showCitation = false;
    this.navStack.pushPathByName('DocDetail', null);
  }

  private async importDocument(): Promise<void> {
    const kbId: string = AppStorage.get<string>('app.activeKbId') ?? '';
    if (kbId.length === 0) {
      AppStorageHost.toast('请先在知识库中创建或选择知识库');
      return;
    }
    try {
      const count: number = await DocumentImportService.pickAndImport(kbId,
        (fileName: string) => {
          this.importHint = `正在读取 ${fileName}`;
        },
        (fileName: string, done: number, total: number, phase: string) => {
          this.importHint = `${fileName} · ${phase} ${done}/${total}`;
        });
      if (count === 0) {
        this.importHint = '';
        return;
      }
      // 知识库变更后刷新来源列表，再进入问答时即可检索
      AppStorageHost.toast(`已导入 ${count} 篇文档并完成索引`);
      this.importHint = `已导入 ${count} 篇文档`;
      setTimeout(() => {
        this.importHint = '';
      }, 3000);
    } catch (e) {
      this.importHint = '';
      AppStorageHost.toast('E301 文档解析失败，请检查文件格式或文件访问权限');
    }
  }
}

// 数据库运行记录的轻量读取（避免循环依赖）
class DatabaseRuns {
  static load(turnId: string): AgentRun[] {
    const db = DatabaseService.getInstance();
    return db.listAgentRuns(turnId);
  }
}
