import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { ConfigService } from '../../services/ConfigService';
import { ServiceConfig } from '../../model/Entities';
import { Motion, scrimTransition, sheetTransition } from '../../common/Motion';

@Component
export struct ModelPicker {
  @StorageLink('app.isDark') isDark: boolean = false;
  @Prop selectedId: string = '';
  onSelect: (id: string, name: string) => void = () => {};
  onGotoSettings: () => void = () => {};
  onClose: () => void = () => {};
  @Prop @Watch('onVisibleChange') visible: boolean = false;
  @State private services: ServiceConfig[] = [];
  @State private defaultService: ServiceConfig | undefined = undefined;

  aboutToAppear(): void {
    this.refresh();
  }

  /** 浮层每次打开都重新读取，避免设置页新增/切换默认服务后列表还是旧的 */
  onVisibleChange(): void {
    if (this.visible) {
      this.refresh();
    }
  }

  private refresh(): void {
    const cfg = ConfigService.getInstance();
    this.services = cfg.getVerifiedLlmServices();
    this.defaultService = cfg.getDefaultService('llm');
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
            Circle().width(19).height(19)
              .stroke(this.selectedId === '' ? C('brand', this.isDark) : C('line', this.isDark))
              .strokeWidth(this.selectedId === '' ? 5.5 : 1.5).fill(Color.Transparent)
              .margin({ right: Space.sm })
              .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn })
            Column() {
              Text('自动（推荐）').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
              Text(this.defaultService
                ? `默认：${this.defaultService.provider} · ${this.defaultService.modelName}，失败按备用顺序降级`
                : '使用设置页默认服务，调用失败按备用顺序降级。')
                .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }
          .width('100%').padding({ top: 10, bottom: 10 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.onSelect('', '自动 · 默认'))

          Divider().color(C('line', this.isDark))

          ForEach(this.services, (s: ServiceConfig) => {
            Row() {
              Circle().width(19).height(19)
                .stroke(this.selectedId === s.configId ? C('brand', this.isDark) : C('line', this.isDark))
                .strokeWidth(this.selectedId === s.configId ? 5.5 : 1.5).fill(Color.Transparent)
                .margin({ right: Space.sm })
                .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn })
              Column() {
                Text(`${s.provider} · ${s.modelName}`).fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text(`已验证 · ${s.endpoint.replace(/^https?:\/\//, '')}`)
                  .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%').padding({ top: 10, bottom: 10 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => this.onSelect(s.configId, `${s.provider} · ${s.modelName}`))
          })

          Divider().color(C('line', this.isDark))
          Text('仅覆盖本次提问，发送后恢复默认显示；不改变设置页配置')
            .fontSize(10).fontColor(C('t3', this.isDark))
            .width('100%').padding({ top: 10, bottom: 4 })
          if (this.services.length === 0) {
            Text('未配置模型服务，去设置')
              .fontSize(FontSize.small).fontColor(C('accent', this.isDark))
              .onClick(() => this.onGotoSettings())
          }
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
