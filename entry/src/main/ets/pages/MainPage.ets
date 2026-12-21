import { C, Radius } from '../common/DesignTokens';
import { SessionListPage } from './session/SessionListPage';
import { KnowledgeListPage } from './knowledge/KnowledgeListPage';
import { SettingsPage } from './settings/SettingsPage';
import { AppKeys } from '../common/AppStorageHost';
import { AppIcon } from '../components/Icons';
import { Motion, fadeIn, sheetTransition } from '../common/Motion';

/**
 * 主框架：内容区自适应 + 固定 58vp 底部 TabBar
 * 之前子页面 height('100%') 会把 TabBar 挤出屏幕，这里用 layoutWeight(1) 明确划分区域。
 */
@Component
export struct MainPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp('app.isOnline') isOnline: boolean = true;
  @StorageProp('app.storageReady') storageReady: boolean = true;
  @StorageLink('app.offlineBarShown') offlineBarShown: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private currentTab: number = 0;

  build() {
    Column() {
      // 内容区
      Column() {
        if (this.currentTab === 0) {
          Column() {
            SessionListPage({ navStack: this.navStack })
          }
          .width('100%').height('100%')
          .transition(fadeIn(Motion.FAST))
        } else if (this.currentTab === 1) {
          Column() {
            KnowledgeListPage({ navStack: this.navStack })
          }
          .width('100%').height('100%')
          .transition(fadeIn(Motion.FAST))
        } else {
          Column() {
            SettingsPage({ navStack: this.navStack })
          }
          .width('100%').height('100%')
          .transition(fadeIn(Motion.FAST))
        }
      }
      .layoutWeight(1)
      .width('100%')

      // 存储不可用告警（常驻，不提供关闭，避免用户以为数据已保存）
      if (!this.storageReady) {
        Row({ space: 8 }) {
          AppIcon({ name: 'warning', iconSize: 16, iconColor: C('err', this.isDark) })
          Text('本地存储不可用，数据无法保存；请重启应用后重试')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(C('err', this.isDark))
            .layoutWeight(1)
            .maxLines(2)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .backgroundColor(C('errSoft', this.isDark))
        .borderRadius(Radius.btn)
        .border({ width: 1, color: C('err', this.isDark) })
        .margin({ left: 12, right: 12, bottom: 8 })
      }

      // 离线提示条（悬浮于内容与 TabBar 之间）
      if (!this.isOnline && this.offlineBarShown) {
        Row({ space: 8 }) {
          AppIcon({ name: 'warning', iconSize: 16, iconColor: C('warn', this.isDark) })
          Text('当前离线，云端模型不可用；恢复网络后可继续提问')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(C('warn', this.isDark))
            .layoutWeight(1)
            .maxLines(2)
          Text('知道了')
            .fontSize(10.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(C('warn', this.isDark))
            .onClick(() => this.offlineBarShown = false)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .backgroundColor(C('warnSoft', this.isDark))
        .borderRadius(Radius.btn)
        .border({ width: 1, color: C('warn', this.isDark) })
        .margin({ left: 12, right: 12, bottom: 8 })
        .transition(sheetTransition(24))
      }

      // TabBar（58vp）
      Row() {
        this.tabItem(0, '会话', 'chat')
        this.tabItem(1, '知识库', 'book')
        this.tabItem(2, '设置', 'settings')
      }
      .width('100%')
      .height(58)
      .backgroundColor(C('card', this.isDark))
      .border({ width: { top: 1 }, color: C('line', this.isDark) })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }

  @Builder
  tabItem(index: number, label: string, iconName: string) {
    Column({ space: 3 }) {
      AppIcon({
        name: iconName,
        iconSize: 20,
        iconColor: this.currentTab === index ? C('brand', this.isDark) : C('t3', this.isDark),
        strokeW: this.currentTab === index ? 2.2 : 2
      })
      Text(label)
        .fontSize(10.5)
        .fontColor(this.currentTab === index ? C('brand', this.isDark) : C('t3', this.isDark))
        .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
    .onClick(() => {
      animateTo({ duration: Motion.FAST, curve: Curve.FastOutSlowIn }, () => {
        this.currentTab = index;
      });
    })
  }
}
