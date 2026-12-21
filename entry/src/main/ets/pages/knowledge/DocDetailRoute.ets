import { DocDetailPage } from './DocDetailPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct DocDetailRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      DocDetailPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
