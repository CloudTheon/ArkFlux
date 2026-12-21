import { CredentialPage } from './CredentialPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct CredentialRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      CredentialPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
