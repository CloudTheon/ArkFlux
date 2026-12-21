import { RetrievalSettingsPage } from './RetrievalSettingsPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct RetrievalSettingsRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      RetrievalSettingsPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
