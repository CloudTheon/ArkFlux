/**
 * D13 设置首页
 * 顶部应用卡（品牌 + 就绪状态）+ 分组列表（模型服务 / 检索 / 显示 / 关于）+ 隐私信任文案
 */
import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { SettingRow, StatusTag } from '../../components/CommonComponents';
import { BrandLogo } from '../../components/Icons';
import { AppIcon } from '../../components/Icons';
import { ConfigService } from '../../services/ConfigService';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';
import { ThemeMode } from '../../common/DesignTokens';
import { ThemeSettings } from './ThemeSettings';

@Component
export struct SettingsPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp('app.themeMode') themeMode: number = 0;
  @StorageProp('app.serviceVersion') @Watch('onServiceChanged') serviceVersion: number = 0;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  navStack: NavPathStack = new NavPathStack();
  @State private serviceCount: number = 0;
  @State private showTheme: boolean = false;
  private cfg: ConfigService = ConfigService.getInstance();
  /** 构建标识：用于确认真机安装的是包含检索诊断/向量来源修复的最新包 */
  private readonly BUILD_TAG: string = 'v1.0.4-1124e';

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
    this.serviceCount = this.cfg.listServices().length;
  }

  build() {
    Stack() {
      Column() {
        // 标题栏
        Row() {
          Text('设置')
            .fontSize(15.5).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
            .layoutWeight(1)
          Row() {
            AppIcon({ name: 'moon', iconSize: 20, iconColor: C('accent', this.isDark) })
          }
          .width(34).height(34).borderRadius(10)
          .justifyContent(FlexAlign.Center)
          .onClick(() => this.showTheme = true)
        }
        .width('100%').height(47).padding({ left: Space.sm, right: Space.sm })

        Scroll() {
          Column() {
            // 应用卡
            Row({ space: 10 }) {
              BrandLogo({ logoSize: 34 })
              Column() {
                Text('ArkFlux')
                  .fontSize(14.5).fontWeight(FontWeight.Bolder).fontColor(C('t1', this.isDark))
                Text('本地优先 · 数据不出机')
                  .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              StatusTag({
                text: this.serviceCount > 0 ? '全部就绪' : '待配置',
                status: this.serviceCount > 0 ? 'ok' : 'warn'
              })
            }
            .width('100%')
            .padding(14)
            .backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.card)
            .border({ width: 1, color: C('line', this.isDark) })
            .margin({ bottom: 12 })

            // 模型与知识
            Column() {
              SettingRow({
                iconName: 'settings', label: '模型服务',
                value: `${this.serviceCount} 条凭据`,
                onClickAction: () => this.navStack.pushPathByName('Credential', null)
              })
              Divider().color(C('line', this.isDark)).margin({ left: 57 })
              SettingRow({
                iconName: 'search-kb', label: '检索', value: '',
                onClickAction: () => this.navStack.pushPathByName('RetrievalSettings', null)
              })
            }
            .width('100%')
            .backgroundColor(C('card', this.isDark))
            .borderRadius(14)
            .border({ width: 1, color: C('line', this.isDark) })
            .clip(true)
            .margin({ bottom: 12 })

            // 显示与关于
            Column() {
              SettingRow({
                iconName: 'moon', label: '显示', value: this.themeLabel(),
                onClickAction: () => this.showTheme = true
              })
              Divider().color(C('line', this.isDark)).margin({ left: 57 })
              SettingRow({
                iconName: 'info', label: '关于', value: this.BUILD_TAG,
                onClickAction: () => AppStorageHost.toast(
                  `ArkFlux ${this.BUILD_TAG} · HarmonyOS（含检索诊断与向量来源修复）`)
              })
            }
            .width('100%')
            .backgroundColor(C('card', this.isDark))
            .borderRadius(14)
            .border({ width: 1, color: C('line', this.isDark) })
            .clip(true)
            .margin({ bottom: 12 })

            // 同步与隐私
            Column() {
              SettingRow({
                iconName: 'devices', label: '多设备同步', value: '',
                onClickAction: () => this.navStack.pushPathByName('Sync', null)
              })
            }
            .width('100%')
            .backgroundColor(C('card', this.isDark))
            .borderRadius(14)
            .border({ width: 1, color: C('line', this.isDark) })
            .clip(true)

            Row().width('100%').height(24)
            Text('无需账号 · 跨设备同步需同一华为账号组网')
              .fontSize(10).fontColor(C('t3', this.isDark))
              .width('100%').textAlign(TextAlign.Center)
            Text('SD 加密存储已开启')
              .fontSize(10).fontColor(C('t3', this.isDark))
              .width('100%').textAlign(TextAlign.Center).margin({ top: 3 })
          }
          .width('100%')
          .padding({ left: Space.sm, right: Space.sm })
        }.width('100%').align(Alignment.TopStart)
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(C('bgCanvas', this.isDark))

      ThemeSettings({ visible: this.showTheme })
    }
    .width('100%')
    .height('100%')
  }

  private themeLabel(): string {
    return this.themeMode === ThemeMode.DARK ? '深色' : this.themeMode === ThemeMode.LIGHT ? '浅色' : '跟随系统';
  }
}
