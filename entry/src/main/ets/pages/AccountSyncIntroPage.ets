/**
 * A1b 账号与同步说明（可跳过，不阻塞进入应用）
 * 这是一次性说明页：没有账号、没有登录输入框；跨设备同步的前提是同一华为账号组网。
 */
import { C, FontSize, Radius, Space } from '../common/DesignTokens';
import { AppIcon } from '../components/Icons';
import { AppStorageHost } from '../common/AppStorageHost';
import { SyncService, SyncDeviceView } from '../services/SyncService';
import { Motion } from '../common/Motion';

@Component
export struct AccountSyncIntroPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  /** 完成（我知道了 / 跳过） */
  onDone: () => void = () => {};
  /** 了解同步范围 → 同步状态页 */
  onOpenSync: () => void = () => {};

  @State private deviceCount: number = 0;
  @State private entered: boolean = false;

  aboutToAppear(): void {
    // 仅静默查询：未授权或无设备都返回空，不在此处弹权限
    const list: SyncDeviceView[] = SyncService.getInstance().discover();
    this.deviceCount = list.length;
  }

  private finish(): void {
    AppStorageHost.markIntroSeen();
    this.onDone();
  }

  private statusText(): string {
    if (this.deviceCount > 0) {
      return `已检测到 ${this.deviceCount} 台设备`;
    }
    return '未检测到同账号设备';
  }

  build() {
    Column() {
      // 导航栏：右侧跳过
      Row() {
        Blank()
        Text('跳过')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(C('t3', this.isDark))
          .padding({ left: 8, right: 4 })
          .onClick(() => this.finish())
      }
      .width('100%')
      .height(47)
      .padding({ left: Space.sm, right: Space.sm })

      Column() {
        // 标题区
        Column() {
          Text('无需登录')
            .fontSize(20)
            .fontWeight(FontWeight.Bolder)
            .fontColor(C('t1', this.isDark))
            .width('100%')
          Text('ArkFlux 没有账号，数据只属于这台设备。')
            .fontSize(12)
            .fontColor(C('t2', this.isDark))
            .lineHeight(19)
            .width('100%')
            .margin({ top: 6 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        // 说明卡片一 · 本地优先
        Row({ space: 10 }) {
          Row() {
            AppIcon({ name: 'lock', iconSize: 17, iconColor: C('accent', this.isDark) })
          }
          .width(36).height(36)
          .borderRadius(11)
          .backgroundColor(C('accentSoft', this.isDark))
          .justifyContent(FlexAlign.Center)
          .alignSelf(ItemAlign.Start)

          Column() {
            Text('无需注册，无需密码')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(C('t1', this.isDark))
              .width('100%')
            Text('你的服务密钥、文档与向量只保存在本机，不经由任何账号上传。')
              .fontSize(11.5)
              .fontColor(C('t2', this.isDark))
              .lineHeight(19)
              .width('100%')
              .margin({ top: 4 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(14)
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.card)
        .border({ width: 1, color: C('line', this.isDark) })

        // 说明卡片二 · 跨设备同步
        Column() {
          Row({ space: 10 }) {
            Row() {
              AppIcon({ name: 'devices', iconSize: 17, iconColor: C('accent', this.isDark) })
            }
            .width(36).height(36)
            .borderRadius(11)
            .backgroundColor(C('accentSoft', this.isDark))
            .justifyContent(FlexAlign.Center)
            .alignSelf(ItemAlign.Start)

            Column() {
              Text('多设备同步的前提')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(C('t1', this.isDark))
                .width('100%')
              Text('若要同步会话与知识库目录，需在各设备上登录同一华为账号并完成组网。应用不读取你的华为账号信息。')
                .fontSize(11.5)
                .fontColor(C('t2', this.isDark))
                .lineHeight(19)
                .width('100%')
                .margin({ top: 4 })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

          Row() {
            Text('同步准备状态')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(C('t1', this.isDark))
            Blank()
            Text(this.statusText())
              .fontSize(10.5)
              .fontColor(C('t3', this.isDark))
          }
          .width('100%')
          .padding({ top: 10 })
          .margin({ top: 12 })
          .border({ width: { top: 1 }, color: C('line', this.isDark), style: BorderStyle.Dashed })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.card)
        .border({ width: 1, color: C('line', this.isDark) })

        // 主按钮
        Text('我知道了')
          .width('100%')
          .height(44)
          .textAlign(TextAlign.Center)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(C('brandInk', this.isDark))
          .backgroundColor(C('brand', this.isDark))
          .borderRadius(Radius.btn)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => this.finish())

        // 次按钮：了解同步范围
        Text('了解同步范围 →')
          .fontSize(12.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(C('accent', this.isDark))
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 2, bottom: 2 })
          .onClick(() => this.onOpenSync())

        Blank()

        Text('同步仅含会话文本与知识库 / 文档元数据\n文档全文、向量与 API Key 不同步，对端需在本机导入文档')
          .fontSize(10)
          .fontColor(C('t3', this.isDark))
          .textAlign(TextAlign.Center)
          .lineHeight(18)
          .width('100%')
          .margin({ bottom: Space.sm })
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: Space.sm, right: Space.sm })
      .alignItems(HorizontalAlign.Center)
      .opacity(this.entered ? 1 : 0)
      .translate({ y: this.entered ? 0 : 10 })
      .onAppear(() => {
        animateTo({ duration: Motion.BASE, curve: Curve.FastOutSlowIn }, () => {
          this.entered = true;
        });
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }
}
