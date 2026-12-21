import { C, FontSize, Radius, Space, ThemeMode } from '../../common/DesignTokens';
import { AppStorageHost } from '../../common/AppStorageHost';
import { Motion, scrimTransition, sheetTransition } from '../../common/Motion';

@Component
export struct ThemeSettings {
  @StorageLink('app.isDark') isDark: boolean = false;
  @Link visible: boolean;

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#9909111E')
        .transition(scrimTransition())
        .onClick(() => this.visible = false)

      Column() {
        Text('外观').fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark)).margin({ bottom: Space.md })
        ForEach(['跟随系统', '浅色', '深色'], (label: string, index: number) => {
          Row() {
            Text(label).fontSize(FontSize.body).fontColor(C('t1', this.isDark)).layoutWeight(1)
            if (AppStorage.get<number>('app.themeMode') === index) {
              Text('✓').fontSize(FontSize.body).fontColor(C('accent', this.isDark))
            }
          }
          .width('100%').height(44)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => {
            AppStorageHost.setThemeMode(index);
            this.visible = false;
          })
        })
        Button('关闭').width('100%').height(40).backgroundColor(C('accentSoft', this.isDark))
          .fontColor(C('accent', this.isDark)).borderRadius(Radius.btn)
          .margin({ top: Space.md }).onClick(() => this.visible = false)
      }
      .width('100%')
      .padding(Space.lg)
      .backgroundColor(C('card', this.isDark))
      .borderRadius({ topLeft: Radius.sheet, topRight: Radius.sheet })
      .transition(sheetTransition(48))
    }
    .width('100%').height('100%')
    }
  }
}
