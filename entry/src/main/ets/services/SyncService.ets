/**
 * 多设备同步（M12）
 * 设备来源：HarmonyOS 分布式设备管理，仅返回「同一华为账号 + 已完成组网」的可信设备。
 * 应用不读取、不保存华为账号信息；无设备时不编造数据。
 */
import { distributedDeviceManager } from '@kit.DistributedServiceKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { abilityAccessCtrl, bundleManager, common, Permissions } from '@kit.AbilityKit';
import { DatabaseService } from '../database/DatabaseService';
import { SyncState } from '../model/Entities';

/** 同步页设备视图 */
export interface SyncDeviceView {
  deviceId: string;
  name: string;
  detail: string;
  /** local / pending / syncing / synced / failed */
  status: string;
  errorCode: string;
  iconName: string;
}

const FALLBACK_BUNDLE_NAME: string = 'com.arkflux.qa';
const PERM: Permissions = 'ohos.permission.DISTRIBUTED_DATASYNC';

export class SyncService {
  private static inst: SyncService | undefined = undefined;
  /** 最近一次发现失败原因码：E201 未授权 / E900 未发现设备 */
  lastReason: string = '';

  static getInstance(): SyncService {
    if (!SyncService.inst) {
      SyncService.inst = new SyncService();
    }
    return SyncService.inst;
  }

  private static bundleNameCache: string = '';

  /** 本应用包名：动态获取（含 .name 校验），失败回退常量，避免包名变更后失配 */
  private bundleName(): string {
    if (SyncService.bundleNameCache.length > 0) {
      return SyncService.bundleNameCache;
    }
    try {
      const info = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      if (info && info.name && info.name.length > 0) {
        SyncService.bundleNameCache = info.name;
      }
    } catch (e) {
      // 获取失败时使用回退常量
    }
    if (SyncService.bundleNameCache.length === 0) {
      SyncService.bundleNameCache = FALLBACK_BUNDLE_NAME;
    }
    return SyncService.bundleNameCache;
  }

  /** 本机名称（无需权限） */
  localName(): string {
    const market = deviceInfo.marketName;
    if (market && market.length > 0) {
      return market;
    }
    const model = deviceInfo.productModel;
    if (model && model.length > 0) {
      return model;
    }
    return '本机';
  }

  private localIcon(): string {
    const t = deviceInfo.deviceType;
    if (t === 'tablet') {
      return 'tablet';
    }
    if (t === '2in1' || t === 'pc') {
      return 'laptop';
    }
    return 'phone';
  }

  /** 本机行 */
  localDevice(): SyncDeviceView {
    const db = DatabaseService.getInstance();
    let kbCount = 0;
    try {
      kbCount = db.listKnowledgeBases().length;
    } catch (e) {
      kbCount = 0;
    }
    return {
      deviceId: 'local', name: `本机（${this.localName()}）`,
      detail: `当前设备 · ${kbCount} 个知识库`,
      status: 'local', errorCode: '', iconName: this.localIcon()
    };
  }

  /**
   * 查询同一华为账号下已组网的可信设备。
   * 无权限或无设备时返回空数组，由界面展示空态，不填充示例数据。
   */
  discover(): SyncDeviceView[] {
    const out: SyncDeviceView[] = [];
    this.lastReason = '';
    let dm: distributedDeviceManager.DeviceManager | undefined = undefined;
    try {
      dm = distributedDeviceManager.createDeviceManager(this.bundleName());
      const list = dm.getAvailableDeviceListSync();
      for (const d of list) {
        out.push({
          deviceId: d.deviceId,
          name: d.deviceName && d.deviceName.length > 0 ? d.deviceName : '未命名设备',
          detail: '同一华为账号 · 已组网',
          status: 'pending', errorCode: '', iconName: 'tablet'
        });
      }
      if (out.length === 0) {
        this.lastReason = 'E900';
      }
    } catch (e) {
      const err = e as BusinessError;
      this.lastReason = err.code === 201 ? 'E201' : 'E900';
    } finally {
      if (dm) {
        try {
          distributedDeviceManager.releaseDeviceManager(dm);
        } catch (e) {
          // 释放失败不影响界面
        }
      }
    }
    return out;
  }

  /** 申请分布式数据同步权限（用户授权后才能真正发现组网设备） */
  async requestPermission(ctx: common.UIAbilityContext): Promise<boolean> {
    try {
      const at = abilityAccessCtrl.createAtManager();
      const res = await at.requestPermissionsFromUser(ctx, [PERM]);
      return res.authResults.length > 0 && res.authResults[0] === 0;
    } catch (e) {
      return false;
    }
  }

  /** 上次同步摘要（来自本机 sync_state，没有记录就不编造时间） */
  lastSyncText(): string {
    let states: SyncState[] = [];
    try {
      states = DatabaseService.getInstance().listSyncStates();
    } catch (e) {
      states = [];
    }
    if (states.length === 0) {
      return '尚未同步';
    }
    let latest = 0;
    for (const s of states) {
      if (s.lastSyncedAt > latest) {
        latest = s.lastSyncedAt;
      }
    }
    if (latest <= 0) {
      return '尚未同步';
    }
    const d = new Date(latest);
    const hm = `${d.getHours().toString().padStart(2, '0')}:${d.getMinutes().toString().padStart(2, '0')}`;
    return `${d.getMonth() + 1}-${d.getDate()} ${hm}`;
  }
}
