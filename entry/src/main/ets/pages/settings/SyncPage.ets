/**
 * E19 同步状态页
 * 设备来源为 HarmonyOS 分布式设备管理的真实可信设备列表（同一华为账号 + 已组网）。
 * 未发现设备时展示空态与组网指引，绝不填充示例设备。
 */
import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { NavBar, StatusTag } from '../../components/CommonComponents';
import { AppIcon } from '../../components/Icons';
import { SyncService, SyncDeviceView } from '../../services/SyncService';
import { AppStorageHost } from '../../common/AppStorageHost';
import { common } from '@kit.AbilityKit';
import { Motion, riseIn } from '../../common/Motion';

@Component
export struct SyncPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private devices: SyncDeviceView[] = [];
  @State private scanning: boolean = false;
  @State private lastSync: string = '尚未同步';
  @State private notice: string = '';
  @State private needAuth: boolean = false;

  private svc: SyncService = SyncService.getInstance();

  aboutToAppear(): void {
    this.lastSync = this.svc.lastSyncText();
    this.scan(false);
  }

  private scan(requestPerm: boolean): void {
    this.scanning = true;
    this.notice = '';
    if (requestPerm) {
      const ctx = getContext(this) as common.UIAbilityContext;
      this.svc.requestPermission(ctx).then((granted: boolean) => {
        this.needAuth = !granted;
        this.loadDevices();
      });
    } else {
      this.loadDevices();
    }
  }

  private loadDevices(): void {
    const found: SyncDeviceView[] = this.svc.discover();
    const list: SyncDeviceView[] = [this.svc.localDevice()];
    for (const d of found) {
      list.push(d);
    }
    this.devices = list;
    this.scanning = false;
    if (found.length === 0) {
      this.needAuth = this.svc.lastReason === 'E201';
      this.notice = this.needAuth
        ? 'E201 未获分布式数据同步授权，授权后才能发现同账号设备'
        : 'E900 未发现可用设备，请确认已登录同一华为账号并完成组网';
    }
  }

  private statusLabel(status: string): string {
    if (status === 'local' || status === 'synced') {
      return '已同步';
    }
    if (status === 'syncing') {
      return '同步中';
    }
    if (status === 'pending') {
      return '待同步';
    }
    return '失败';
  }

  private tagStatus(status: string): string {
    if (status === 'local' || status === 'synced') {
      return 'ok';
    }
    if (status === 'syncing') {
      return 'info';
    }
    if (status === 'pending') {
      return 'gray';
    }
    return 'failed';
  }

  private doSync(): void {
    if (this.devices.length <= 1) {
      this.scan(true);
      AppStorageHost.toast('E900 未发现可用设备，请确认已登录同一华为账号并完成组网');
      return;
    }
    // 已发现组网设备，但跨设备传输通道尚未接入：如实告知，不伪造进度
    this.scan(false);
    AppStorageHost.toast('已发现组网设备；同步通道未接入（E901），本次仅刷新设备列表');
  }

  build() {
    Column() {
      NavBar({
        title: '多设备同步', showBack: true, onBack: () => this.navStack.pop(),
        rightIcon: 'sync', onRightClick: () => this.scan(true)
      })

      Scroll() {
        Column({ space: 10 }) {
          // 顶部说明横幅
          Row({ space: 9 }) {
            AppIcon({ name: 'sync', iconSize: 16, iconColor: C('accent', this.isDark) })
            Text('同一华为账号组网 · 仅同步会话与元数据')
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(C('accent', this.isDark))
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .backgroundColor(C('accentSoft', this.isDark))
          .borderRadius(Radius.btn)

          // 设备分组卡
          Column() {
            ForEach(this.devices, (d: SyncDeviceView, index: number) => {
              Row({ space: 11 }) {
                Row() {
                  AppIcon({
                    name: d.iconName, iconSize: 17,
                    iconColor: d.status === 'local' ? C('accent', this.isDark) : C('t3', this.isDark)
                  })
                }
                .width(34).height(34)
                .borderRadius(10)
                .backgroundColor(d.status === 'local' ? C('accentSoft', this.isDark) : C('card2', this.isDark))
                .justifyContent(FlexAlign.Center)

                Column() {
                  Text(d.name)
                    .fontSize(13.5).fontWeight(FontWeight.Medium)
                    .fontColor(C('t1', this.isDark)).width('100%')
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(d.errorCode.length > 0 ? `${d.detail} · ${d.errorCode}` : d.detail)
                    .fontSize(11).fontColor(C('t3', this.isDark)).width('100%')
                    .margin({ top: 2 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                StatusTag({ text: this.statusLabel(d.status), status: this.tagStatus(d.status) })
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 12.5, bottom: 12.5 })
              .border({ width: { top: index === 0 ? 0 : 1 }, color: C('line', this.isDark) })
            }, (d: SyncDeviceView) => d.deviceId)
          }
          .width('100%')
          .backgroundColor(C('card', this.isDark))
          .borderRadius(Radius.card)
          .border({ width: 1, color: C('line', this.isDark) })
          .clip(true)

          // 空态说明
          if (this.devices.length <= 1) {
            Column({ space: 6 }) {
              Text(this.scanning ? '正在扫描同账号组网设备…' : '未检测到同账号组网设备')
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(C('t2', this.isDark))
              Text(this.notice.length > 0 ? this.notice
                : '请在另一台设备上登录同一华为账号，并完成分布式组网后刷新')
                .fontSize(10.5)
                .fontColor(C('t3', this.isDark))
                .textAlign(TextAlign.Center)
                .lineHeight(17)
              if (this.needAuth) {
                Text('去授权')
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(C('accent', this.isDark))
                  .margin({ top: 4 })
                  .onClick(() => this.scan(true))
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 14 })
            .alignItems(HorizontalAlign.Center)
            .transition(riseIn(8))
          }

          // 上次同步
          Row({ space: 10 }) {
            Column() {
              Text('上次同步')
                .fontSize(12.5).fontWeight(FontWeight.Medium).fontColor(C('t1', this.isDark))
              Text(this.lastSync)
                .fontSize(10.5).fontColor(C('t3', this.isDark)).margin({ top: 2 })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Row({ space: 5 }) {
              Row() {
                AppIcon({ name: 'sync', iconSize: 14, iconColor: C('accent', this.isDark) })
              }
              .rotate({ angle: this.scanning ? 360 : 0 })
              .animation({
                duration: 900,
                curve: Curve.Linear,
                iterations: this.scanning ? -1 : 1
              })
              Text(this.scanning ? '刷新中…' : '立即同步')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(C('accent', this.isDark))
            }
            .height(34)
            .padding({ left: 12, right: 14 })
            .backgroundColor(C('accentSoft', this.isDark))
            .borderRadius(Radius.btn)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => this.doSync())
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .backgroundColor(C('card', this.isDark))
          .borderRadius(Radius.card)
          .border({ width: 1, color: C('line', this.isDark) })

          Row().width('100%').height(16)

          Text('仅同步会话文本与知识库 / 文档元数据；不同步全文、知识块、向量与 API Key\n对端未导入文档时问答返回 E903，需在本机导入')
            .fontSize(10)
            .fontColor(C('t3', this.isDark))
            .textAlign(TextAlign.Center)
            .lineHeight(17)
            .width('100%')
            .margin({ top: Space.sm, bottom: Space.sm })
        }
        .width('100%')
        .padding({ left: Space.sm, right: Space.sm, top: 2 })
        .constraintSize({ minHeight: '100%' })
      }.width('100%').align(Alignment.TopStart)
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }
}
