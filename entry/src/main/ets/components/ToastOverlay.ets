import { C, Radius, FontSize, Space } from '../common/DesignTokens';
import { AppKeys } from '../common/AppStorageHost';
import { Motion, riseIn } from '../common/Motion';

@Component
export struct ToastOverlay {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp(AppKeys.TOAST_TEXT) message: string = '';
  @StorageProp(AppKeys.TOAST_VERSION) @Watch('onTrigger') triggerVersion: number = 0;
  @State private visible: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    if (this.message.length > 0) {
      this.show();
    }
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
    }
  }

  onTrigger(): void {
    if (this.message.length > 0) {
      this.show();
    }
  }

  private show(): void {
    this.visible = true;
    if (this.timer >= 0) {
      clearTimeout(this.timer);
    }
    this.timer = setTimeout(() => {
      this.visible = false;
    }, 2600);
  }

  build() {
    if (this.visible && this.message.length > 0) {
      Column() {
        Text(this.message)
          .fontSize(FontSize.small)
          .fontColor('#FFFFFFFF')
          .textAlign(TextAlign.Center)
          .padding({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
      }
      .backgroundColor('#CC1F2937')
      .borderRadius(Radius.btn)
      .padding({ left: 4, right: 4 })
      .constraintSize({ maxWidth: '86%' })
      .transition(riseIn(-8, Motion.FAST))
    }
  }
}
