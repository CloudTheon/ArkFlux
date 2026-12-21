import { C, FontSize, Radius, Space, modeMeta } from '../../common/DesignTokens';
import { NavBar } from '../../components/CommonComponents';
import { ConfigService } from '../../services/ConfigService';
import { AskMode } from '../../model/Entities';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct DefaultModePage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private current: AskMode = 'multi';
  private cfg: ConfigService = ConfigService.getInstance();

  aboutToAppear(): void {
    this.current = this.cfg.getAppConfig().defaultMode;
  }

  build() {
    Column() {
      NavBar({ title: '问答默认模式', showBack: true, onBack: () => this.navStack.pop() })
      Scroll() {
        Column() {
          ForEach(['multi', 'rag', 'llm'], (mode: string) => {
            Stack({ alignContent: Alignment.TopEnd }) {
              Column() {
                Row() {
                  Circle().width(19).height(19)
                    .stroke(this.current === mode ? C('brand', this.isDark) : C('line', this.isDark))
                    .strokeWidth(this.current === mode ? 5.5 : 1.5).fill(Color.Transparent)
                    .margin({ right: Space.sm })
                  Column() {
                    Text(modeMeta(mode).label).fontSize(FontSize.body).fontWeight(FontWeight.Bold)
                      .fontColor(C('t1', this.isDark))
                    Text(modeMeta(mode).flow).fontSize(FontSize.caption)
                      .fontColor(C('accent', this.isDark)).margin({ top: 4 })
                    Text(modeMeta(mode).desc).fontSize(FontSize.small)
                      .fontColor(C('t2', this.isDark)).lineHeight(19).margin({ top: Space.xs })
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
              }.width('100%').padding(Space.md)
              .backgroundColor(C('card', this.isDark))
              .border({ width: this.current === mode ? 1.5 : 1,
                color: this.current === mode ? C('brand', this.isDark) : C('line', this.isDark) })
              .borderRadius(Radius.card)

              if (this.current === mode) {
                Text('默认').fontSize(FontSize.caption).fontWeight(FontWeight.Bold)
                  .fontColor(C('brandInk', this.isDark)).backgroundColor(C('brand', this.isDark))
                  .borderRadius(Radius.tag).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  .margin({ top: -8, right: 12 })
              }
            }.width('100%').margin({ bottom: Space.sm })
            .onClick(() => {
              this.current = mode as AskMode;
              this.cfg.saveAppConfig({ defaultMode: this.current });
              AppStorageHost.toast('默认模式已更新，新会话生效');
            })
          })

          Text('新会话默认使用所选模式，会话内可在输入框工具条随时切换')
            .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
            .width('100%').textAlign(TextAlign.Center).margin({ top: Space.lg })
        }.width('100%').padding(Space.md)
      }.width('100%').align(Alignment.TopStart).layoutWeight(1).scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor(C('bgCanvas', this.isDark))
  }
}
