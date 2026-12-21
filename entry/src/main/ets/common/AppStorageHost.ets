import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';
import { ThemeMode } from './DesignTokens';

/**
 * 全局 AppStorage 键与应用偏好设置
 */
export class AppKeys {
  static readonly IS_DARK: string = 'app.isDark';
  static readonly THEME_MODE: string = 'app.themeMode';
  static readonly SETUP_DONE: string = 'app.setupDone';
  /** A1b 账号与同步说明页已读（跳过或「我知道了」都记为已读，不再重复弹出） */
  static readonly INTRO_SEEN: string = 'app.introSeen';
  static readonly IS_ONLINE: string = 'app.isOnline';
  /** 本地数据库是否可用；false 时主界面显示告警条 */
  static readonly STORAGE_READY: string = 'app.storageReady';
  static readonly OFFLINE_BAR_SHOWN: string = 'app.offlineBarShown';
  static readonly ACTIVE_KB_ID: string = 'app.activeKbId';
  static readonly ACTIVE_KB_NAME: string = 'app.activeKbName';
  static readonly NAV_STACK: string = 'app.navStack';
  static readonly CURRENT_SESSION_ID: string = 'app.currentSessionId';
  static readonly CITATION_VISIBLE: string = 'app.citationVisible';
  static readonly RETRIEVAL_DEBUG: string = 'app.retrievalDebug';
  static readonly TOP_K: string = 'app.topK';
  static readonly THRESHOLD: string = 'app.threshold';
  static readonly CHUNK_SIZE: string = 'app.chunkSize';
  static readonly OVERLAP: string = 'app.overlap';
  static readonly DEFAULT_MODE: string = 'app.defaultMode';
  /** 多轮上下文窗口（消息条数，2 条=1 轮问答） */
  static readonly CONTEXT_WINDOW: string = 'app.contextWindow';
  /** 滚动摘要阈值（条） */
  static readonly SUMMARY_THRESHOLD: string = 'app.summaryThreshold';
  static readonly TOAST_TEXT: string = 'app.toastText';
  static readonly TOAST_VERSION: string = 'app.toastVersion';
  /** 凭据变更版本号：保存/删除后自增，列表页据此刷新 */
  static readonly SERVICE_VERSION: string = 'app.serviceVersion';
  /** 页面可见性刷新计数：NavDestination onShown/onHidden 时自增，列表页据此重读数据 */
  static readonly PAGE_REFRESH_TICK: string = 'app.pageRefreshTick';
}

const PREF_NAME: string = 'arkflux_settings';

export class AppStorageHost {
  private static pref: preferences.Preferences | undefined = undefined;
  /** 系统当前是否深色（由 EntryAbility 注入，供 SYSTEM 模式使用） */
  private static systemDark: boolean = false;

  /** 初始化 AppStorage 默认值（已存在的键不覆盖，避免冲掉已加载的配置） */
  static initDefaults(): void {
    AppStorage.setOrCreate<boolean>(AppKeys.IS_DARK, false);
    AppStorage.setOrCreate<number>(AppKeys.THEME_MODE, ThemeMode.SYSTEM);
    if (!AppStorage.has(AppKeys.SETUP_DONE)) {
      AppStorage.setOrCreate<boolean>(AppKeys.SETUP_DONE, false);
    }
    AppStorage.setOrCreate<boolean>(AppKeys.INTRO_SEEN,
      AppStorageHost.getBoolean(AppKeys.INTRO_SEEN, false));
    AppStorage.setOrCreate<boolean>(AppKeys.IS_ONLINE, true);
    if (!AppStorage.has(AppKeys.STORAGE_READY)) {
      AppStorage.setOrCreate<boolean>(AppKeys.STORAGE_READY, true);
    }
    AppStorage.setOrCreate<boolean>(AppKeys.OFFLINE_BAR_SHOWN, false);
    AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_ID, '');
    AppStorage.setOrCreate<string>(AppKeys.ACTIVE_KB_NAME, '默认知识库');
    AppStorage.setOrCreate<string>(AppKeys.CURRENT_SESSION_ID, '');
    AppStorage.setOrCreate<boolean>(AppKeys.CITATION_VISIBLE, true);
    AppStorage.setOrCreate<boolean>(AppKeys.RETRIEVAL_DEBUG, false);
    AppStorage.setOrCreate<number>(AppKeys.TOP_K, 5);
    AppStorage.setOrCreate<number>(AppKeys.THRESHOLD, 0.6);
    AppStorage.setOrCreate<number>(AppKeys.CHUNK_SIZE, 400);
    AppStorage.setOrCreate<number>(AppKeys.OVERLAP, 50);
    AppStorage.setOrCreate<string>(AppKeys.DEFAULT_MODE, 'multi');
    AppStorage.setOrCreate<number>(AppKeys.CONTEXT_WINDOW, 6);
    AppStorage.setOrCreate<number>(AppKeys.SUMMARY_THRESHOLD, 10);
    AppStorage.setOrCreate<string>(AppKeys.TOAST_TEXT, '');
    AppStorage.setOrCreate<number>(AppKeys.TOAST_VERSION, 0);
    AppStorage.setOrCreate<number>(AppKeys.SERVICE_VERSION, 0);
    AppStorage.setOrCreate<number>(AppKeys.PAGE_REFRESH_TICK, 0);
  }

  /** 页面显示/隐藏时调用，通知所有监听页重读数据（解决 pop 返回后 aboutToAppear 不重跑） */
  static bumpPageRefresh(): void {
    const cur = AppStorage.get<number>(AppKeys.PAGE_REFRESH_TICK) ?? 0;
    AppStorage.setOrCreate<number>(AppKeys.PAGE_REFRESH_TICK, cur + 1);
  }

  /** 从偏好设置加载主题到 AppStorage */
  static applyThemeToAppStorage(): void {
    AppStorageHost.initDefaults();
    try {
      const p = AppStorageHost.getPref();
      if (p) {
        const mode = p.getSync(AppKeys.THEME_MODE, ThemeMode.SYSTEM) as number;
        AppStorage.setOrCreate<number>(AppKeys.THEME_MODE, mode);
        AppStorage.setOrCreate<boolean>(AppKeys.IS_DARK, AppStorageHost.resolveDark(mode));
      }
    } catch (e) {
      // 偏好不可用时保持默认浅色
    }
  }

  /** 记录系统配色（EntryAbility onCreate 调用） */
  static setSystemDark(dark: boolean): void {
    AppStorageHost.systemDark = dark;
  }

  /** 系统配色变化：仅当用户选择「跟随系统」时才切换应用主题 */
  static onSystemColorModeChanged(dark: boolean): void {
    AppStorageHost.systemDark = dark;
    const mode = AppStorage.get<number>(AppKeys.THEME_MODE) ?? ThemeMode.SYSTEM;
    if (mode === ThemeMode.SYSTEM) {
      AppStorage.setOrCreate<boolean>(AppKeys.IS_DARK, dark);
    }
  }

  static resolveDark(mode: number): boolean {
    if (mode === ThemeMode.LIGHT) {
      return false;
    }
    if (mode === ThemeMode.DARK) {
      return true;
    }
    return AppStorageHost.systemDark;
  }

  static setThemeMode(mode: number): void {
    AppStorage.setOrCreate<number>(AppKeys.THEME_MODE, mode);
    AppStorage.setOrCreate<boolean>(AppKeys.IS_DARK, AppStorageHost.resolveDark(mode));
    AppStorageHost.saveSync(AppKeys.THEME_MODE, mode);
  }

  static toggleDark(): void {
    const cur = AppStorage.get<boolean>(AppKeys.IS_DARK) ?? false;
    AppStorage.setOrCreate<boolean>(AppKeys.IS_DARK, !cur);
    AppStorageHost.setThemeMode(!cur ? ThemeMode.DARK : ThemeMode.LIGHT);
  }

  /** A1b 说明页标记为已读，持久化后不再重复出现 */
  static markIntroSeen(): void {
    AppStorage.setOrCreate<boolean>(AppKeys.INTRO_SEEN, true);
    AppStorageHost.saveSync(AppKeys.INTRO_SEEN, true);
  }

  private static getPref(): preferences.Preferences | undefined {
    if (!AppStorageHost.pref) {
      try {
        // 延迟获取：依赖 EntryAbility 已设置 context
        const ctx = AppStorage.get<Context>('app.context');
        if (ctx) {
          AppStorageHost.pref = preferences.getPreferencesSync(ctx, { name: PREF_NAME });
        }
      } catch (e) {
        return undefined;
      }
    }
    return AppStorageHost.pref;
  }

  /** 由 EntryAbility 注入 context 并初始化偏好 */
  static bindContext(ctx: Context): void {
    AppStorage.setOrCreate<Context>('app.context', ctx);
    try {
      AppStorageHost.pref = preferences.getPreferencesSync(ctx, { name: PREF_NAME });
    } catch (e) {
      AppStorageHost.pref = undefined;
    }
  }

  static saveSync(key: string, value: number | string | boolean): void {
    try {
      const p = AppStorageHost.getPref();
      if (p) {
        p.putSync(key, value);
        p.flushSync();
      }
    } catch (e) {
      // 忽略持久化失败
    }
  }

  static getNumber(key: string, def: number): number {
    const p = AppStorageHost.getPref();
    if (!p) {
      return def;
    }
    try {
      return p.getSync(key, def) as number;
    } catch (e) {
      return def;
    }
  }

  static getString(key: string, def: string): string {
    const p = AppStorageHost.getPref();
    if (!p) {
      return def;
    }
    try {
      return p.getSync(key, def) as string;
    } catch (e) {
      return def;
    }
  }

  static getBoolean(key: string, def: boolean): boolean {
    const p = AppStorageHost.getPref();
    if (!p) {
      return def;
    }
    try {
      return p.getSync(key, def) as boolean;
    } catch (e) {
      return def;
    }
  }

  /** 轻量 Toast：通过 AppStorage 广播 */
  static toast(message: string): void {
    AppStorage.setOrCreate<string>(AppKeys.TOAST_TEXT, message);
    AppStorage.setOrCreate<number>(AppKeys.TOAST_VERSION,
      (AppStorage.get<number>(AppKeys.TOAST_VERSION) ?? 0) + 1);
  }
}
