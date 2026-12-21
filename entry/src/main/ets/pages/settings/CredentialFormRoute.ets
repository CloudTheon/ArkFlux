import { CredentialFormPage } from './CredentialFormPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct CredentialFormRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      CredentialFormPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
