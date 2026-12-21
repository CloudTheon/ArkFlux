import { DocumentsPage } from './DocumentsPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct DocumentsRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      DocumentsPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
