/**
 * ArkFlux 应用根容器
 * 启动流程：A1 启动页 → A1b 账号与同步说明（仅首次）→ A2 配置引导（未完成配置时）/ 主框架
 */
import { AppStorageHost, AppKeys } from '../common/AppStorageHost';
import { C } from '../common/DesignTokens';
import { fadeIn, Motion } from '../common/Motion';
import { SplashPage } from './SplashPage';
import { AccountSyncIntroPage } from './AccountSyncIntroPage';
import { GuidePage } from './GuidePage';
import { MainPage } from './MainPage';
import { ToastOverlay } from '../components/ToastOverlay';
import { NetworkService } from '../services/NetworkService';
import { ChatRoute } from './session/ChatRoute';
import { DocumentsRoute } from './knowledge/DocumentsRoute';
import { DocDetailRoute } from './knowledge/DocDetailRoute';
import { ImportProgressRoute } from './knowledge/ImportProgressRoute';
import { CredentialRoute } from './settings/CredentialRoute';
import { CredentialFormRoute } from './settings/CredentialFormRoute';
import { FallbackRoute } from './settings/FallbackRoute';
import { RetrievalSettingsRoute } from './settings/RetrievalSettingsRoute';
import { DefaultModeRoute } from './settings/DefaultModeRoute';
import { SyncRoute } from './settings/SyncRoute';

@Entry
@Component
struct Index {
  @StorageLink(AppKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppKeys.SETUP_DONE) setupDone: boolean = false;
  @StorageProp(AppKeys.INTRO_SEEN) introSeen: boolean = false;
  @State private showSplash: boolean = true;
  @State private navStack: NavPathStack = new NavPathStack();
  private netService: NetworkService = NetworkService.getInstance();

  aboutToAppear(): void {
    // 默认值已在 EntryAbility 中初始化，这里只启动网络监听
    this.netService.startWatch();
  }

  aboutToDisappear(): void {
    this.netService.stopWatch();
  }

  @Builder
  pageMap(name: string) {
    if (name === 'Chat') {
      ChatRoute({ navStack: this.navStack });
    } else if (name === 'Documents') {
      DocumentsRoute({ navStack: this.navStack });
    } else if (name === 'DocDetail') {
      DocDetailRoute({ navStack: this.navStack });
    } else if (name === 'Credential') {
      CredentialRoute({ navStack: this.navStack });
    } else if (name === 'CredentialForm') {
      CredentialFormRoute({ navStack: this.navStack });
    } else if (name === 'Fallback') {
      FallbackRoute({ navStack: this.navStack });
    } else if (name === 'RetrievalSettings') {
      RetrievalSettingsRoute({ navStack: this.navStack });
    } else if (name === 'DefaultMode') {
      DefaultModeRoute({ navStack: this.navStack });
    } else if (name === 'Sync') {
      SyncRoute({ navStack: this.navStack });
    } else if (name === 'ImportProgress') {
      ImportProgressRoute({ navStack: this.navStack });
    }
  }

  build() {
    Navigation(this.navStack) {
      if (this.showSplash) {
        Column() {
          SplashPage({
            onFinish: () => {
              this.showSplash = false;
            }
          })
        }
        .width('100%').height('100%')
        .transition(fadeIn(Motion.SLOW))
      } else if (this.setupDone) {
        Column() {
          MainPage({ navStack: this.navStack })
        }
        .width('100%').height('100%')
        .transition(fadeIn(Motion.BASE))
      } else if (!this.introSeen) {
        AccountSyncIntroPage({
          onDone: () => {
            // 已写入 AppStorage.INTRO_SEEN，状态变化会自动切到引导页
          },
          onOpenSync: () => {
            this.navStack.pushPathByName('Sync', null);
          }
        })
      } else {
        GuidePage({ navStack: this.navStack })
      }
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .hideToolBar(true)
    .navDestination(this.pageMap)
    .backgroundColor(C('bgCanvas', this.isDark))
    .overlay(this.toastOverlay(), { align: Alignment.Bottom, offset: { x: 0, y: -96 } })
  }

  @Builder
  toastOverlay() {
    ToastOverlay()
  }
}
