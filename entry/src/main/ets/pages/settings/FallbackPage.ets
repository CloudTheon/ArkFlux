import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { NavBar } from '../../components/CommonComponents';
import { ConfigService } from '../../services/ConfigService';
import { ServiceConfig } from '../../model/Entities';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct FallbackPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private llmServices: ServiceConfig[] = [];
  @State private embServices: ServiceConfig[] = [];
  private cfg: ConfigService = ConfigService.getInstance();

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    this.llmServices = this.cfg.listServicesByPurpose('llm');
    this.embServices = this.cfg.listServicesByPurpose('embedding');
  }

  build() {
    Column() {
      NavBar({ title: '默认与备用模型', showBack: true, onBack: () => this.navStack.pop() })
      Scroll() {
        Column() {
          Text('问答模型 · 按优先级回退').fontSize(FontSize.small).fontColor(C('t2', this.isDark))
            .width('100%').margin({ bottom: Space.xs })
          Column() {
            ForEach(this.llmServices, (s: ServiceConfig, index: number) => {
              this.serviceRow(s, index)
            })
          }.width('100%').backgroundColor(C('card', this.isDark)).borderRadius(Radius.card)

          Text('向量化模型 · 按优先级回退').fontSize(FontSize.small).fontColor(C('t2', this.isDark))
            .width('100%').margin({ top: Space.md, bottom: Space.xs })
          Column() {
            ForEach(this.embServices, (s: ServiceConfig, index: number) => {
              this.serviceRow(s, index)
            })
          }.width('100%').backgroundColor(C('card', this.isDark)).borderRadius(Radius.card)

          Text('默认失败时按 2 → 3 依次回退；未验证服务在回退时自动跳过。')
            .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
            .width('100%').textAlign(TextAlign.Center).margin({ top: Space.lg })
        }.width('100%').padding(Space.md)
      }.width('100%').align(Alignment.TopStart).layoutWeight(1).scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor(C('bgCanvas', this.isDark))
  }

  @Builder
  serviceRow(s: ServiceConfig, index: number) {
    Row() {
      Text('⠿').fontSize(16).fontColor(C('t3', this.isDark)).margin({ right: Space.sm })
      Column() {
        Text(`${s.modelName} · ${s.provider}`).fontSize(FontSize.body).fontColor(C('t1', this.isDark))
        if (s.verifiedAt === 0 && s.fallbackOrder > 0) {
          Text('未验证，回退时跳过').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
            .margin({ top: 2 })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(s.isDefault === 1 ? '1 · 默认' : `${s.fallbackOrder || index + 1}`)
        .fontSize(FontSize.caption)
        .fontColor(s.isDefault === 1 ? C('brandInk', this.isDark) : C('t2', this.isDark))
        .backgroundColor(s.isDefault === 1 ? C('brand', this.isDark) : C('graySoft', this.isDark))
        .borderRadius(Radius.pill).padding({ left: 8, right: 8, top: 4, bottom: 4 })
      if (s.isDefault === 0) {
        Text('设为默认').fontSize(FontSize.caption).fontColor(C('accent', this.isDark))
          .margin({ left: Space.xs }).onClick(() => {
            this.cfg.setDefaultService(s.configId);
            this.refresh();
            AppStorageHost.toast('默认模型已更新');
          })
      }
    }.width('100%').height(56).padding({ left: Space.sm, right: Space.sm })
  }
}
