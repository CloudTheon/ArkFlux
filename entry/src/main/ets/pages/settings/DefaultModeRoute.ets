import { DefaultModePage } from './DefaultModePage';
import { AppStorageHost } from '../../common/AppStorageHost';

@Component
export struct DefaultModeRoute {
  navStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      DefaultModePage({ navStack: this.navStack })
    }
    .onShown(() => AppStorageHost.bumpPageRefresh())
    .onHidden(() => AppStorageHost.bumpPageRefresh())
    .hideTitleBar(true)
    .backgroundColor('#FFF3F5F8')
  }
}
