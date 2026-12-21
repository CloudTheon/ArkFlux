import { SyncPage } from './SyncPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct SyncRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      SyncPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
