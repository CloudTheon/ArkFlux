import { FallbackPage } from './FallbackPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct FallbackRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      FallbackPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
