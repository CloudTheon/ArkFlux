import { C, FontSize, Radius, Space, statusTag } from '../../common/DesignTokens';
import { StatusTag, EmptyState } from '../../components/CommonComponents';
import { AppIcon } from '../../components/Icons';
import { Motion, dialogTransition, scrimTransition } from '../../common/Motion';
import { KnowledgeBase, TimeUtil } from '../../model/Entities';
import { KnowledgeService } from '../../services/KnowledgeService';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';

interface KbNavParam {
  kbId: string;
  kbName: string;
}

@Component
export struct KnowledgeListPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  navStack: NavPathStack = new NavPathStack();
  @State private bases: KnowledgeBase[] = [];
  @State private showNew: boolean = false;
  @State private newName: string = '';
  private service: KnowledgeService = KnowledgeService.getInstance();

  aboutToAppear(): void {
    this.refresh();
  }

  onPageRefresh(): void {
    this.refresh();
  }

  private refresh(): void {
    this.bases = this.service.listBases();
  }

  build() {
    Stack() {
    Column() {
      Row() {
        Text('知识库')
          .fontSize(15.5).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
          .layoutWeight(1)
        Row() {
          AppIcon({ name: 'plus', iconSize: 20, iconColor: C('t1', this.isDark) })
        }
        .width(34).height(34).borderRadius(10)
        .justifyContent(FlexAlign.Center)
        .onClick(() => this.showNew = true)
      }
      .width('100%').height(47).padding({ left: Space.sm, right: Space.sm })

      if (this.bases.length === 0) {
        EmptyState({
          title: '还没有知识库',
          description: '创建知识库后导入文档，即可开始本地知识问答。',
          actionText: '新建知识库',
          onAction: () => this.showNew = true
        })
      } else {
        List() {
          ForEach(this.bases, (kb: KnowledgeBase) => {
            ListItem() {
              this.kbCard(kb)
            }
          }, (kb: KnowledgeBase) => kb.kbId)
        }.width('100%')
        .layoutWeight(1)
        .padding({ left: Space.md, right: Space.md, top: Space.xs })

        Text('仅「当前激活」知识库参与检索')
          .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
          .width('100%').textAlign(TextAlign.Center).padding({ bottom: Space.md })
      }
    }
    .width('100%').height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))

    this.newDialog()
    }
    .width('100%').height('100%')
  }

  @Builder
  kbCard(kb: KnowledgeBase) {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row() {
          Text(kb.name).fontSize(FontSize.body).fontWeight(FontWeight.Bold)
            .fontColor(C('t1', this.isDark)).layoutWeight(1)
          if (kb.isActive === 1) {
            StatusTag({ text: '当前激活', status: 'info' })
          }
        }.width('100%')
        Text(`${kb.docCount} 篇文档 · 更新于 ${TimeUtil.relative(kb.updatedAt)}`)
          .fontSize(FontSize.small).fontColor(C('t3', this.isDark))
          .width('100%').margin({ top: Space.xs })
        Row() {
          Text('查看文档 ›').fontSize(FontSize.small).fontColor(C('accent', this.isDark))
            .onClick(() => {
              AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_ID, kb.kbId);
              AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_NAME, kb.name);
              const param: KbNavParam = { kbId: kb.kbId, kbName: kb.name };
              this.navStack.pushPathByName('Documents', param as Object);
            })
          Blank()
          if (kb.isActive === 0) {
            Text('设为激活').fontSize(FontSize.small).fontColor(C('accent', this.isDark))
              .onClick(() => {
                this.service.setActive(kb.kbId);
                AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_ID, kb.kbId);
                AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_NAME, kb.name);
                this.refresh();
              })
          }
        }.width('100%').margin({ top: Space.sm })
      }
      .width('100%').padding(Space.md)
      .backgroundColor(C('card', this.isDark))
      .borderRadius(Radius.card)
      .border({ width: kb.isActive === 1 ? 1.5 : 1,
        color: kb.isActive === 1 ? C('accentLine', this.isDark) : C('line', this.isDark) })
      .opacity(kb.isActive === 1 ? 1 : 0.82)
    }
    .width('100%').margin({ bottom: Space.sm })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
  }

  @Builder
  newDialog() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.showNew) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#9909111E')
          .transition(scrimTransition())

        Column() {
        Text('新建知识库').fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark)).margin({ bottom: Space.sm })
        TextInput({ placeholder: '例如：产品需求文档', text: this.newName })
          .onChange((v: string) => this.newName = v)
          .height(40).fontSize(FontSize.body)
          .fontColor(C('t1', this.isDark))
          .backgroundColor(C('card2', this.isDark)).borderRadius(Radius.btn)
          .border({ width: 1, color: C('line', this.isDark) })
        Text('创建后可立即导入文档，向量数据仅保存于本机。')
          .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
          .margin({ top: Space.xs })
        Row() {
          Button('取消').layoutWeight(1).backgroundColor(Color.Transparent)
            .fontColor(C('accent', this.isDark)).onClick(() => this.showNew = false)
          Button('创建').layoutWeight(1).backgroundColor(Color.Transparent)
            .fontColor(C('accent', this.isDark))
            .onClick(() => {
              if (this.newName.trim().length > 0) {
                const kb = this.service.createBase(this.newName.trim(), this.bases.length === 0);
                // 同步激活库，确保文档页与导入入口指向新建库
                this.service.setActive(kb.kbId);
                AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_ID, kb.kbId);
                AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_NAME, kb.name);
                this.showNew = false;
                this.newName = '';
                this.refresh();
                const param: KbNavParam = { kbId: kb.kbId, kbName: kb.name };
                this.navStack.pushPathByName('Documents', param as Object);
              }
            })
        }.width('100%').margin({ top: Space.md })
      }
        .width(288).padding(Space.lg)
        .backgroundColor(C('card', this.isDark)).borderRadius(Radius.dialog)
        .transition(dialogTransition())
      }
    }
    .width('100%').height('100%')
    .hitTestBehavior(this.showNew ? HitTestMode.Default : HitTestMode.None)
  }
}
