import { ImportProgressPage } from './ImportProgressPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct ImportProgressRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      ImportProgressPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
