import { connection } from '@kit.NetworkKit';
import { AppStorageHost, AppKeys } from '../common/AppStorageHost';

export class NetworkService {
  private static instance: NetworkService = new NetworkService();
  private netConn: connection.NetConnection | undefined = undefined;

  static getInstance(): NetworkService {
    return NetworkService.instance;
  }

  startWatch(): void {
    try {
      this.netConn = connection.createNetConnection();
      this.netConn.on('netAvailable', () => this.setOnline(true));
      this.netConn.on('netUnavailable', () => this.setOnline(false));
      this.netConn!.register(() => {});;
      this.isOnline().then((online) => this.setOnline(online));
    } catch (e) {
      // 监听不可用时默认在线
      AppStorage.setOrCreate<boolean>(AppKeys.IS_ONLINE, true);
    }
  }

  stopWatch(): void {
    try {
      this.netConn?.unregister(() => {});
    } catch (e) {
    }
  }

  async isOnline(): Promise<boolean> {
    try {
      const net = await connection.getDefaultNet();
      return net !== undefined;
    } catch (e) {
      return false;
    }
  }

  private setOnline(online: boolean): void {
    AppStorage.setOrCreate<boolean>(AppKeys.IS_ONLINE, online);
    if (!online) {
      AppStorage.setOrCreate<boolean>(AppKeys.OFFLINE_BAR_SHOWN, true);
    }
  }
}
