import { C, FontSize } from '../common/DesignTokens';
import { BrandLogo, Wordmark } from '../components/Icons';
import { Motion } from '../common/Motion';

/** A1 启动页：Logo 96vp + 字标 30fp，停留 ≤800ms */
@Component
export struct SplashPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  onFinish: () => void = () => {};
  @State private entered: boolean = false;

  aboutToAppear(): void {
    // 等首帧渲染后再触发，否则初始值就是终值，看不到动画
    setTimeout(() => {
      animateTo({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn }, () => {
        this.entered = true;
      });
    }, 20);
    setTimeout(() => {
      this.onFinish();
    }, 720);
  }

  build() {
    Stack() {
      // 品牌光晕
      Circle()
        .width(420)
        .height(320)
        .fill(C('accentSoft', this.isDark))
        .opacity(this.isDark ? 0.55 : 0.8)
        .offset({ y: -40 })

      Column() {
        Column() {
          BrandLogo({ logoSize: 96 })
        }
        .opacity(this.entered ? 1 : 0)
        .scale({ x: this.entered ? 1 : 0.88, y: this.entered ? 1 : 0.88 })
        .animation({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn })
        Column() {
          Wordmark({ fontSize: FontSize.brand })
        }
        .margin({ top: 18 })
        .opacity(this.entered ? 1 : 0)
        .translate({ y: this.entered ? 0 : 8 })
        .animation({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn, delay: 60 })
        Text('本地优先 · 私有知识问答')
          .fontSize(11)
          .fontColor(C('t3', this.isDark))
          .margin({ top: 8 })
          .opacity(this.entered ? 1 : 0)
          .animation({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn, delay: 120 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)

      Text('v1.0.0 · 数据仅存储于本机')
        .fontSize(9.5)
        .fontColor(C('t3', this.isDark))
        .position({ x: 0, y: '88%' })
        .width('100%')
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C('bgCanvas', this.isDark))
  }
}
