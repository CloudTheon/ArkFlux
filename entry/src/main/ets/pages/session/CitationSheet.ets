import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { Citation } from '../../model/Entities';
import { scrimTransition, sheetTransition } from '../../common/Motion';

@Component
export struct CitationSheet {
  @StorageLink('app.isDark') isDark: boolean = false;
  @Prop cites: Citation[] = [];
  onClose: () => void = () => {};
  onJump: (chunkId: string) => void = () => {};
  @Prop visible: boolean = false;

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#6609111E')
        .transition(scrimTransition())
        .onClick(() => this.onClose())

      // 面板自身高度 82%，由 Stack 贴底；不套全屏容器，避免挡住遮罩点击
      Column() {
        Row() {
          Text(`引用来源（${this.cites.length}）`)
            .fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
          Blank()
          Text('×').fontSize(22).fontColor(C('t3', this.isDark)).onClick(() => this.onClose())
        }.width('100%').margin({ bottom: Space.sm })

        Scroll() {
          Column() {
            ForEach(this.cites, (c: Citation, index: number) => {
              Column() {
                Row() {
                  Text(`${index + 1}`).fontSize(FontSize.small).fontWeight(FontWeight.Bold)
                    .fontColor(C('accent', this.isDark)).backgroundColor(C('accentSoft', this.isDark))
                    .borderRadius(Radius.tag).padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  Text(c.docName).fontSize(FontSize.body).fontWeight(FontWeight.Bold)
                    .fontColor(C('t1', this.isDark)).margin({ left: Space.xs }).layoutWeight(1)
                }.width('100%')
                Text(`片段 #${c.seq ?? index + 1} · 相似度 ${(c.score ?? 0).toFixed(2)}`)
                  .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 4 })
                Text(c.snippet).fontSize(FontSize.small).fontColor(C('t2', this.isDark))
                  .lineHeight(19).margin({ top: Space.xs })
                  .padding(Space.sm).backgroundColor(C('card2', this.isDark))
                  .border({ width: { left: 2.5 }, color: C('accent', this.isDark) })
                  .borderRadius(Radius.chip)
                Text('跳转原文 ›').fontSize(FontSize.small).fontColor(C('accent', this.isDark))
                  .margin({ top: Space.xs }).onClick(() => this.onJump(c.chunkId))
              }
              .width('100%').padding(Space.sm).backgroundColor(C('card', this.isDark))
              .borderRadius(Radius.card).margin({ bottom: Space.sm })
            })
          }.width('100%')
        }.width('100%').align(Alignment.TopStart).layoutWeight(1)
      }
      .width('100%')
      .height('82%')
      .padding({ left: Space.md, right: Space.md, top: Space.md, bottom: Space.lg })
      .backgroundColor(C('card', this.isDark))
      .borderRadius({ topLeft: Radius.sheet, topRight: Radius.sheet })
      .transition(sheetTransition(80))
    }
    .width('100%').height('100%')
    }
  }
}
