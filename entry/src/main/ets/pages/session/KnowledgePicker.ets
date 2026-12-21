import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { KnowledgeBase } from '../../model/Entities';
import { KnowledgeService } from '../../services/KnowledgeService';
import { Motion, scrimTransition, sheetTransition } from '../../common/Motion';

/**
 * 对话页知识库多选浮层。
 * 选中的库作为本次及后续提问的检索范围；未选任何库时沿用全局激活库。
 */
@Component
export struct KnowledgePicker {
  @StorageLink('app.isDark') isDark: boolean = false;
  /** 当前已选中的知识库 ID 列表（由父组件维护） */
  @Link selectedIds: string[];
  onConfirm: (ids: string[]) => void = () => {};
  onClose: () => void = () => {};
  @Prop @Watch('onVisibleChange') visible: boolean = false;

  @State private bases: KnowledgeBase[] = [];
  @State private draftIds: string[] = [];

  aboutToAppear(): void {
    this.refresh();
  }

  onVisibleChange(): void {
    if (this.visible) {
      this.refresh();
    }
  }

  private refresh(): void {
    this.bases = KnowledgeService.getInstance().listBases();
    this.draftIds = this.selectedIds.slice();
  }

  private toggle(id: string): void {
    const idx = this.draftIds.indexOf(id);
    if (idx >= 0) {
      this.draftIds.splice(idx, 1);
    } else {
      this.draftIds.push(id);
    }
    this.draftIds = this.draftIds.slice();
  }

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#6609111E')
          .transition(scrimTransition())
          .onClick(() => this.onClose())

        Column() {
          Column() {
            Row() {
              Column() {
                Text('选择知识库').fontSize(FontSize.body).fontWeight(FontWeight.Bold)
                  .fontColor(C('t1', this.isDark))
                Text('可多选；不选则使用当前激活库。检索结果汇总后统一排序。')
                  .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('×').fontSize(22).fontColor(C('t3', this.isDark))
                .onClick(() => this.onClose())
            }.width('100%').margin({ bottom: Space.sm })

            Scroll() {
              Column() {
                ForEach(this.bases, (kb: KnowledgeBase) => {
                  Row() {
                    Text(this.draftIds.includes(kb.kbId) ? '☑' : '☐')
                      .fontSize(16).fontColor(C('accent', this.isDark))
                      .margin({ right: Space.sm })
                    Column() {
                      Text(kb.name).fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                      Text(`${kb.docCount} 篇文档${kb.isActive === 1 ? ' · 当前激活' : ''}`)
                        .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  }
                  .width('100%').padding({ top: 10, bottom: 10 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
                  .onClick(() => this.toggle(kb.kbId))
                }, (kb: KnowledgeBase) => kb.kbId)

                if (this.bases.length === 0) {
                  Text('还没有知识库，请先在「知识库」页创建并导入文档。')
                    .fontSize(FontSize.small).fontColor(C('t3', this.isDark))
                    .width('100%').padding(Space.md)
                }
              }.width('100%')
            }.width('100%').constraintSize({ maxHeight: 260 })

            Divider().color(C('line', this.isDark)).margin({ top: Space.sm })

            Row({ space: 10 }) {
              Text('清空（用激活库）').fontSize(FontSize.small).fontColor(C('t2', this.isDark))
                .layoutWeight(1).height(40).textAlign(TextAlign.Center)
                .backgroundColor(C('card2', this.isDark)).borderRadius(Radius.btn)
                .onClick(() => { this.draftIds = []; })
              Text('确定').fontSize(FontSize.body).fontWeight(FontWeight.Bold)
                .fontColor(C('brandInk', this.isDark)).backgroundColor(C('brand', this.isDark))
                .borderRadius(Radius.btn).layoutWeight(1).height(40).textAlign(TextAlign.Center)
                .onClick(() => {
                  this.onConfirm(this.draftIds.slice());
                  this.onClose();
                })
            }.width('100%').margin({ top: Space.sm })
          }
          .width('100%')
          .padding({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
          .backgroundColor(C('card', this.isDark)).borderRadius(Radius.card)
        }
        .width('100%')
        .padding({ left: Space.sm, right: Space.sm })
        .margin({ bottom: 150 })
        .transition(sheetTransition(36))
      }
      .width('100%').height('100%')
    }
  }
}
