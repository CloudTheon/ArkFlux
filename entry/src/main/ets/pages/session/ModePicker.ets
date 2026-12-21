import { C, FontSize, Radius, Space, modeMeta } from '../../common/DesignTokens';
import { AskMode } from '../../model/Entities';
import { Motion, scrimTransition, sheetTransition } from '../../common/Motion';

@Component
export struct ModePicker {
  @StorageLink('app.isDark') isDark: boolean = false;
  @Prop current: AskMode = 'multi';
  onSelect: (m: AskMode) => void = () => {};
  onClose: () => void = () => {};
  @Prop visible: boolean = false;

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
      // 遮罩：淡入，点击关闭
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#6609111E')
        .transition(scrimTransition())
        .onClick(() => this.onClose())

      // 面板：自下而上滑入，停于输入区上方
      Column() {
        Column() {
          ForEach(['llm', 'rag', 'multi'], (mode: string) => {
            Row() {
              Circle()
                .width(19).height(19)
                .stroke(this.current === mode ? C('brand', this.isDark) : C('line', this.isDark))
                .strokeWidth(this.current === mode ? 5.5 : 1.5)
                .fill(Color.Transparent)
                .margin({ right: Space.sm })
                .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn })
              Column() {
                Text(modeMeta(mode).label)
                  .fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                  .fontWeight(this.current === mode ? FontWeight.Bold : FontWeight.Normal)
                Text(modeMeta(mode).desc)
                  .fontSize(10.5).fontColor(C('t3', this.isDark))
                  .lineHeight(15).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => this.onSelect(mode as AskMode))
          })
        }
        .width('100%')
        .padding({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.card)
      }
      .width('100%')
      .padding({ left: Space.sm, right: Space.sm })
      .margin({ bottom: 150 })
      .transition(sheetTransition(36))
    }
    .width('100%')
    .height('100%')
    }
  }
}
