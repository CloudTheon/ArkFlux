import { AbilityConstant, UIAbility, Want, common, Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { AppStorageHost } from '../common/AppStorageHost';
import { DatabaseService } from '../database/DatabaseService';
import { ConfigService } from '../services/ConfigService';

const DOMAIN: number = 0x0001;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'ArkFlux', 'EntryAbility onCreate');
    AppContext.setContext(this.context);
    AppStorageHost.bindContext(this.context);
    // 记录系统配色，供「跟随系统」主题使用
    AppStorageHost.setSystemDark(
      this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  async onWindowStageCreate(windowStage: window.WindowStage): Promise<void> {
    hilog.info(DOMAIN, 'ArkFlux', 'onWindowStageCreate');

    // 先写入 AppStorage 默认值与主题偏好
    AppStorageHost.applyThemeToAppStorage();

    // 再初始化持久化存储与配置：ConfigService.init 会用数据库中的真实值
    // 覆盖 setupDone 等默认值，顺序不可颠倒
    try {
      DatabaseService.getInstance().init();
      AppStorage.setOrCreate<boolean>('app.storageReady', DatabaseService.getInstance().isReady());
      await ConfigService.getInstance().init();
    } catch (e) {
      hilog.error(DOMAIN, 'ArkFlux', 'init failed: %{public}s', JSON.stringify(e));
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'ArkFlux', 'loadContent failed: %{public}s', JSON.stringify(err));
        return;
      }
      // 设置状态栏: 深色文字适配浅色主题
      const win = windowStage.getMainWindowSync();
      win.setWindowLayoutFullScreen(false);
      const dark = AppStorage.get<boolean>('app.isDark') ?? false;
      win.setWindowBackgroundColor(dark ? '#FF0E131A' : '#FFF3F5F8');
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    const dark = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorageHost.onSystemColorModeChanged(dark);
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'ArkFlux', 'onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'ArkFlux', 'onBackground');
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'ArkFlux', 'onWindowStageDestroy');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'ArkFlux', 'onDestroy');
    DatabaseService.getInstance().close();
  }
}

// 全局 context 持有者（供无 UIAbility 引用的模块使用）
export class AppContext {
  private static ctx: common.UIAbilityContext | undefined = undefined;
  static setContext(ctx: common.UIAbilityContext): void {
    AppContext.ctx = ctx;
  }
  static getContext(): common.UIAbilityContext {
    if (!AppContext.ctx) {
      throw new Error('AppContext not initialized');
    }
    return AppContext.ctx;
  }
}
