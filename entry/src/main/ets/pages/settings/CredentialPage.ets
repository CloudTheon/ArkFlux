import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { NavBar, StatusTag, EmptyState } from '../../components/CommonComponents';
import { ConfigService } from '../../services/ConfigService';
import { AppKeys } from '../../common/AppStorageHost';
import { ServiceConfig, TimeUtil } from '../../model/Entities';
import { Motion } from '../../common/Motion';

/** D14 服务凭据管理 */
@Component
export struct CredentialPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private services: ServiceConfig[] = [];
  @StorageProp('app.serviceVersion') @Watch('onServiceChanged') serviceVersion: number = 0;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  private cfg: ConfigService = ConfigService.getInstance();

  aboutToAppear(): void {
    this.refresh();
  }

  onServiceChanged(): void {
    this.refresh();
  }

  onPageRefresh(): void {
    this.refresh();
  }

  private refresh(): void {
    this.services = this.cfg.listServices();
  }

  private openForm(configId: string): void {
    AppStorage.setOrCreate<string>('app.editServiceId', configId);
    this.navStack.pushPathByName('CredentialForm', null);
  }

  build() {
    Column() {
      NavBar({
        title: '服务凭据', showBack: true, onBack: () => this.navStack.pop(),
        rightIcon: 'plus', onRightClick: () => this.openForm('')
      })

      if (this.services.length === 0) {
        EmptyState({
          title: '还没有服务凭据',
          description: 'ArkFlux 不内置模型，请添加你自己的 API 服务；密钥加密后仅存本机。',
          actionText: '添加服务凭据',
          onAction: () => this.openForm('')
        })
      } else {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.services, (s: ServiceConfig) => {
              this.serviceCard(s)
            }, (s: ServiceConfig) => s.configId)

            Text('凭据经本地加密存储，不会上传至任何服务器')
              .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              .width('100%').textAlign(TextAlign.Center)
              .margin({ top: Space.sm, bottom: Space.sm })
          }
          .width('100%')
          .padding({ left: Space.sm, right: Space.sm, top: 4 })
        }.width('100%').align(Alignment.TopStart)
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }

  private maskKey(key: string): string {
    if (key.length <= 4) {
      return 'sk-••••••••';
    }
    return `sk-••••••••${key.substring(key.length - 4)}`;
  }

  @Builder
  serviceCard(s: ServiceConfig) {
    Column() {
      Row({ space: 8 }) {
        StatusTag({ text: s.purpose === 'llm' ? 'LLM' : 'Embedding', status: 'info' })
        Text(s.provider.length > 0 ? s.provider : (s.purpose === 'llm' ? 'LLM 服务' : '向量服务'))
          .fontSize(13.5).fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark)).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        StatusTag({
          text: s.verifiedAt > 0 ? '已验证' : '未验证',
          status: s.verifiedAt > 0 ? 'ok' : 'gray'
        })
      }
      .width('100%')

      Text(`${s.endpoint.replace(/^https?:\/\//, '')} · ${s.modelName}`)
        .fontSize(11).fontColor(C('t2', this.isDark))
        .width('100%').margin({ top: 8 }).lineHeight(18)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })

      Text(`${this.maskKey(s.apiKey)} · ${s.verifiedAt > 0 ? '验证于 ' + TimeUtil.dateShort(s.verifiedAt) : '尚未验证'}`)
        .fontSize(10.5).fontColor(C('t3', this.isDark))
        .width('100%').margin({ top: 2 })

      Row({ space: 6 }) {
        Text(s.isDefault === 1 ? '默认' : '设为默认')
          .fontSize(10)
          .fontWeight(s.isDefault === 1 ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(s.isDefault === 1 ? C('brandInk', this.isDark) : C('t2', this.isDark))
          .backgroundColor(s.isDefault === 1 ? C('brand', this.isDark) : C('card2', this.isDark))
          .borderRadius(Radius.pill)
          .border({ width: 1, color: s.isDefault === 1 ? C('brand', this.isDark) : C('line', this.isDark) })
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .onClick(() => {
            this.cfg.setDefaultService(s.configId);
            this.refresh();
          })
        Text(s.fallbackOrder > 0 ? `备用 ${s.fallbackOrder}` : '设为备用')
          .fontSize(10)
          .fontColor(C('t2', this.isDark))
          .backgroundColor(C('card2', this.isDark))
          .borderRadius(Radius.pill)
          .border({ width: 1, color: C('line', this.isDark) })
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .onClick(() => this.navStack.pushPathByName('Fallback', null))
        Blank()
        Text('编辑')
          .fontSize(10)
          .fontColor(C('accent', this.isDark))
          .padding({ left: 10, right: 4, top: 4, bottom: 4 })
          .onClick(() => this.openForm(s.configId))
      }
      .width('100%').margin({ top: 10 })
    }
    .width('100%')
    .padding(13)
    .backgroundColor(C('card', this.isDark))
    .borderRadius(Radius.card)
    .border({ width: 1, color: C('line', this.isDark) })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
    .onClick(() => this.openForm(s.configId))
  }
}
