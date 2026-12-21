import { ChatPage } from './ChatPage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct ChatRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      ChatPage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
