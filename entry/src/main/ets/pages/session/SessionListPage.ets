/**
 * B3 会话列表
 * 搜索（有会话时才展示）+ 卡片项（头像 38vp/r12、标题、摘要、时间、模式标签）+ 空态插画
 */
import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { ConfirmDialog, EmptyState } from '../../components/CommonComponents';
import { AppIcon } from '../../components/Icons';
import { SessionService, SessionSummary } from '../../services/SessionService';
import { Session, TimeUtil } from '../../model/Entities';
import { AppKeys } from '../../common/AppStorageHost';
import { Motion, dialogTransition, scrimTransition } from '../../common/Motion';

interface ChatNavParam {
  sessionId: string;
  title: string;
  /** true 表示"新建但尚未落库"：只有首次发送消息时才真正创建会话，避免空白会话 */
  newSession?: boolean;
}

@Component
export struct SessionListPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  navStack: NavPathStack = new NavPathStack();
  @State private sessions: Session[] = [];
  @State private searchText: string = '';
  @State private showDelete: boolean = false;
  @State private targetSession: Session | undefined = undefined;
  @State private showRename: boolean = false;
  @State private renameText: string = '';
  private service: SessionService = SessionService.getInstance();
  private avatarColors: string[] = ['#FF0C447C', '#FF378ADD', '#FF5B7FA6', '#FF7C93AE'];

  aboutToAppear(): void {
    this.refresh();
  }

  onPageRefresh(): void {
    this.refresh();
  }

  private refresh(): void {
    this.sessions = this.service.listSessions();
  }

  private filtered(): Session[] {
    if (this.searchText.trim().length === 0) {
      return this.sessions;
    }
    const q = this.searchText.toLowerCase();
    return this.sessions.filter((s) => s.title.toLowerCase().includes(q));
  }

  build() {
    Stack() {
      Column() {
        // NavBar
        Row() {
          Text('会话')
            .fontSize(15.5).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
            .layoutWeight(1)
          Row() {
            AppIcon({ name: 'plus', iconSize: 20, iconColor: C('t1', this.isDark) })
          }
          .width(34).height(34).borderRadius(10)
          .justifyContent(FlexAlign.Center)
          .onClick(() => this.createSession())
        }
        .width('100%').height(47).padding({ left: Space.sm, right: Space.sm })

        if (this.sessions.length === 0) {
          EmptyState({
            title: '还没有会话',
            description: '从导入第一份文档开始，或直接提问体验快速问答。',
            actionText: '新建会话',
            onAction: () => this.createSession()
          })
        } else {
          // 搜索框
          Row({ space: 6 }) {
            AppIcon({ name: 'search', iconSize: 16, iconColor: C('t3', this.isDark) })
            TextInput({ placeholder: '搜索会话', text: this.searchText })
              .onChange((v: string) => this.searchText = v)
              .placeholderColor(C('t3', this.isDark))
              .backgroundColor(Color.Transparent)
              .fontColor(C('t1', this.isDark))
              .fontSize(12.5)
              .height(38)
              .padding(0)
              .layoutWeight(1)
          }
          .width('100%')
          .height(38)
          .padding({ left: 12, right: 12 })
          .backgroundColor(C('card2', this.isDark))
          .borderRadius(Radius.btn)
          .margin({ left: Space.sm, right: Space.sm, bottom: 10 })

          List({ space: 10 }) {
            ForEach(this.filtered(), (s: Session, index: number) => {
              ListItem() {
                this.sessionItem(s, index)
              }
              .swipeAction({ end: this.swipeActions(s) })
            }, (s: Session) => s.sessionId)
          }.width('100%')
          .layoutWeight(1)
          .padding({ left: Space.sm, right: Space.sm, bottom: 8 })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%').height('100%')
      .backgroundColor(C('bgCanvas', this.isDark))

      ConfirmDialog({
        visible: this.showDelete,
        title: '删除该会话？',
        message: `将删除「${this.targetSession?.title ?? ''}」的全部消息与引用记录，此操作不可恢复。`,
        confirmText: '删除',
        danger: true,
        onConfirm: () => {
          if (this.targetSession) {
            this.service.deleteSession(this.targetSession.sessionId);
            this.refresh();
          }
        }
      })

      this.renameDialog()
    }
    .width('100%').height('100%')
  }

  @Builder
  sessionItem(s: Session, index: number) {
    Row({ space: 11 }) {
      Row() {
        Text(s.title.length > 0 ? s.title.substring(0, 1) : '会')
          .fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFFFF')
      }
      .width(38).height(38)
      .borderRadius(12)
      .backgroundColor(this.avatarColors[index % this.avatarColors.length])
      .justifyContent(FlexAlign.Center)

      Column() {
        Text(s.title)
          .fontSize(13.5).fontWeight(FontWeight.Medium)
          .fontColor(C('t1', this.isDark))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(this.summaryText(s))
          .fontSize(11).fontColor(C('t3', this.isDark))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 2 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Column({ space: 5 }) {
        Text(TimeUtil.relative(s.updatedAt))
          .fontSize(10).fontColor(C('t3', this.isDark))
        if (this.summaryMode(s).length > 0) {
          Text(this.summaryMode(s))
            .fontSize(10)
            .fontWeight(FontWeight.Bold)
            .fontColor(C('accent', this.isDark))
            .backgroundColor(C('accentSoft', this.isDark))
            .borderRadius(Radius.tag)
            .padding({ left: 7, right: 7, top: 2.5, bottom: 2.5 })
        }
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12.5, bottom: 12.5 })
    .backgroundColor(C('card', this.isDark))
    .borderRadius(Radius.card)
    .border({ width: 1, color: C('line', this.isDark) })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
    .onClick(() => this.openSession(s))
  }

  private summaryOf(s: Session): SessionSummary {
    return this.service.sessionSummary(s.sessionId);
  }

  private summaryText(s: Session): string {
    return this.summaryOf(s).text;
  }

  private summaryMode(s: Session): string {
    const m = this.summaryOf(s).mode;
    if (m === 'llm') {
      return '快速问答';
    }
    if (m === 'rag') {
      return '检索问答';
    }
    if (m === 'multi') {
      return '严谨问答';
    }
    return '';
  }

  @Builder
  swipeActions(s: Session) {
    Row({ space: 8 }) {
      Text('重命名')
        .height(36).padding({ left: 14, right: 14 })
        .fontSize(12).fontColor(C('accent', this.isDark))
        .backgroundColor(C('accentSoft', this.isDark))
        .borderRadius(Radius.btn)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.targetSession = s;
          this.renameText = s.title;
          this.showRename = true;
        })
      Text('删除')
        .height(36).padding({ left: 14, right: 14 })
        .fontSize(12).fontColor(C('err', this.isDark))
        .backgroundColor(C('errSoft', this.isDark))
        .borderRadius(Radius.btn)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.targetSession = s;
          this.showDelete = true;
        })
    }
    .padding({ left: 8 })
  }

  @Builder
  renameDialog() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.showRename) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#9909111E')
          .transition(scrimTransition())

        Column() {
        Text('重命名会话')
          .fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark)).margin({ bottom: 12 })
        TextInput({ text: this.renameText })
          .onChange((v: string) => this.renameText = v)
          .height(40).fontSize(13)
          .fontColor(C('t1', this.isDark))
          .backgroundColor(C('card2', this.isDark))
          .borderRadius(Radius.btn)
          .border({ width: 1, color: C('accent', this.isDark) })
        Text('最长 30 字，仅影响显示')
          .fontSize(10).fontColor(C('t3', this.isDark)).margin({ top: 8 })
        Row() {
          Text('取消')
            .layoutWeight(1).height(44)
            .textAlign(TextAlign.Center).fontSize(14)
            .fontColor(C('accent', this.isDark))
            .border({ width: { right: 1 }, color: C('line', this.isDark) })
            .onClick(() => this.showRename = false)
          Text('保存')
            .layoutWeight(1).height(44)
            .textAlign(TextAlign.Center).fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(C('accent', this.isDark))
            .onClick(() => {
              if (this.targetSession && this.renameText.trim().length > 0) {
                this.service.renameSession(this.targetSession.sessionId, this.renameText.trim().substring(0, 30));
                this.showRename = false;
                this.refresh();
              }
            })
        }
        .width('100%').margin({ top: 14 })
        .border({ width: { top: 1 }, color: C('line', this.isDark) })
      }
        .width(288)
        .padding({ left: 18, right: 18, top: 20, bottom: 0 })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.dialog)
        .transition(dialogTransition())
      }
    }
    .width('100%').height('100%')
    .hitTestBehavior(this.showRename ? HitTestMode.Default : HitTestMode.None)
  }

  private createSession(): void {
    // 不再立即落库：进入空白聊天页，等首次发送消息时由 ChatPage 创建会话，
    // 避免点 + 未提问就留下空会话。
    // 先清除上一个当前会话，防止 ChatPage 误连到旧会话。
    AppStorage.setOrCreate<string>(AppKeys.CURRENT_SESSION_ID, '');
    const param: ChatNavParam = { sessionId: '', title: '新会话', newSession: true };
    this.navStack.pushPathByName('Chat', param as Object);
  }

  private openSession(s: Session): void {
    AppStorage.setOrCreate<string>(AppKeys.CURRENT_SESSION_ID, s.sessionId);
    const param: ChatNavParam = { sessionId: s.sessionId, title: s.title };
    this.navStack.pushPathByName('Chat', param as Object);
  }
}
