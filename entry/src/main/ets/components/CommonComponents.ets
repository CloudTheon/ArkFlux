import { C, FontSize, Radius, Space } from '../common/DesignTokens';
import { AppIcon, BrandIllustration } from './Icons';
import { Motion, dialogTransition, riseIn, scrimTransition } from '../common/Motion';

/**
 * 顶部导航栏（设计稿 navbar：高 47vp，标题 15.5fp/700，右侧动作）
 * 动作按钮使用显式属性，避免 @BuilderParam 内联箭头不渲染的问题。
 */
@Component
export struct NavBar {
  @StorageLink('app.isDark') isDark: boolean = false;
  title: string = '';
  subtitle: string = '';
  showBack: boolean = false;
  onBack: () => void = () => {};
  /** 右侧图标名（AppIcon），传空则不显示 */
  rightIcon: string = '';
  /** 右侧文字（优先级低于图标） */
  rightText: string = '';
  onRightClick: () => void = () => {};

  build() {
    Row({ space: 2 }) {
      if (this.showBack) {
        Row() {
          AppIcon({ name: 'back', iconSize: 20, iconColor: C('t1', this.isDark) })
        }
        .width(34).height(34).borderRadius(10)
        .justifyContent(FlexAlign.Center)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => this.onBack())
      }
      Column() {
        Text(this.title)
          .fontSize(15.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(11)
            .fontColor(C('t3', this.isDark))
            .maxLines(1)
            .margin({ top: 1 })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.rightIcon.length > 0) {
        Row() {
          AppIcon({ name: this.rightIcon, iconSize: 20, iconColor: C('accent', this.isDark) })
        }
        .width(34).height(34).borderRadius(10)
        .justifyContent(FlexAlign.Center)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => this.onRightClick())
      } else if (this.rightText.length > 0) {
        Text(this.rightText)
          .fontSize(12)
          .fontColor(C('t3', this.isDark))
          .fontWeight(FontWeight.Medium)
          .padding({ left: 8, right: 4 })
          .onClick(() => this.onRightClick())
      }
    }
    .width('100%')
    .height(47)
    .padding({ left: Space.sm, right: Space.sm })
    .backgroundColor(C('bgCanvas', this.isDark))
  }
}

/** 状态标签 */
@Component
export struct StatusTag {
  @StorageLink('app.isDark') isDark: boolean = false;
  text: string = '';
  status: string = '';

  private fg(): string {
    if (this.status === 'ok' || this.status === 'synced' || this.status === 'verified' || this.status === 'ready') {
      return C('ok', this.isDark);
    }
    if (this.status === 'info' || this.status === 'syncing' || this.status === 'active') {
      return C('accent', this.isDark);
    }
    if (this.status === 'warn' || this.status === 'pending' || this.status === 'fallback') {
      return C('warn', this.isDark);
    }
    if (this.status === 'failed' || this.status === 'error') {
      return C('err', this.isDark);
    }
    return C('t3', this.isDark);
  }

  private bg(): string {
    if (this.status === 'ok' || this.status === 'synced' || this.status === 'verified' || this.status === 'ready') {
      return C('okSoft', this.isDark);
    }
    if (this.status === 'info' || this.status === 'syncing' || this.status === 'active') {
      return C('accentSoft', this.isDark);
    }
    if (this.status === 'warn' || this.status === 'pending' || this.status === 'fallback') {
      return C('warnSoft', this.isDark);
    }
    if (this.status === 'failed' || this.status === 'error') {
      return C('errSoft', this.isDark);
    }
    return C('graySoft', this.isDark);
  }

  build() {
    Text(this.text)
      .fontSize(10)
      .fontWeight(FontWeight.Bold)
      .fontColor(this.fg())
      .backgroundColor(this.bg())
      .borderRadius(Radius.tag)
      .padding({ left: 7, right: 7, top: 2.5, bottom: 2.5 })
  }
}

/** 分组标题 */
@Component
export struct SectionHeader {
  @StorageLink('app.isDark') isDark: boolean = false;
  text: string = '';

  build() {
    Text(this.text)
      .fontSize(FontSize.small)
      .fontColor(C('t3', this.isDark))
      .width('100%')
      .margin({ top: Space.sm, bottom: 7 })
  }
}

/** 设置项行（图标软底 32vp、行高 ≥56vp） */
@Component
export struct SettingRow {
  @StorageLink('app.isDark') isDark: boolean = false;
  iconName: string = 'info';
  label: string = '';
  value: string = '';
  onClickAction: () => void = () => {};

  build() {
    Row({ space: 11 }) {
      Row() {
        AppIcon({ name: this.iconName, iconSize: 20, iconColor: C('accent', this.isDark) })
      }
      .width(32).height(32)
      .borderRadius(9)
      .backgroundColor(C('accentSoft', this.isDark))
      .justifyContent(FlexAlign.Center)

      Text(this.label)
        .fontSize(13.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(C('t1', this.isDark))
        .layoutWeight(1)
      if (this.value.length > 0) {
        Text(this.value)
          .fontSize(11)
          .fontColor(C('t3', this.isDark))
          .margin({ right: 2 })
      }
      AppIcon({ name: 'chevron', iconSize: 15, iconColor: C('t3', this.isDark) })
    }
    .width('100%')
    .height(56)
    .padding({ left: 14, right: 14 })
    .backgroundColor(C('card', this.isDark))
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
    .onClick(() => this.onClickAction())
  }
}

/** 通用对话框（E21 破坏性操作规范） */
@Component
export struct ConfirmDialog {
  @StorageLink('app.isDark') isDark: boolean = false;
  @Link visible: boolean;
  title: string = '';
  message: string = '';
  confirmText: string = '删除';
  danger: boolean = true;
  onConfirm: () => void = () => {};

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Center }) {
        // 遮罩：破坏性弹窗点击不关闭，防误触
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#9909111E')
          .transition(scrimTransition())

        Column() {
          Row() {
            AppIcon({ name: 'trash', iconSize: 20, iconColor: C('err', this.isDark) })
          }
          .width(44).height(44)
          .borderRadius(22)
          .backgroundColor(C('errSoft', this.isDark))
          .justifyContent(FlexAlign.Center)
          .margin({ bottom: 10 })

          Text(this.title)
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(C('t1', this.isDark))
          Text(this.message)
            .fontSize(12)
            .fontColor(C('t2', this.isDark))
            .lineHeight(19)
            .textAlign(TextAlign.Center)
            .margin({ top: 7 })

          Row() {
            Text('取消')
              .layoutWeight(1).height(46)
              .textAlign(TextAlign.Center)
              .fontSize(14)
              .fontColor(C('accent', this.isDark))
              .border({ width: { right: 1 }, color: C('line', this.isDark) })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => this.visible = false)
            Text(this.confirmText)
              .layoutWeight(1).height(46)
              .textAlign(TextAlign.Center)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.danger ? C('err', this.isDark) : C('accent', this.isDark))
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                this.visible = false;
                this.onConfirm();
              })
          }
          .width('100%')
          .margin({ top: 14 })
          .border({ width: { top: 1 }, color: C('line', this.isDark) })
        }
        .width(288)
        .padding({ left: 18, right: 18, top: 20, bottom: 0 })
        .backgroundColor(C('card', this.isDark))
        .borderRadius(Radius.dialog)
        .transition(dialogTransition())
      }
      .width('100%')
      .height('100%')
    }
  }
}

/** 空状态（B3-empty：品牌插画 + 一句指引 + 单一主按钮） */
@Component
export struct EmptyState {
  @StorageLink('app.isDark') isDark: boolean = false;
  title: string = '';
  description: string = '';
  actionText: string = '';
  onAction: () => void = () => {};

  build() {
    Column() {
      BrandIllustration()
        .margin({ bottom: Space.xs })

      Text(this.title)
        .fontSize(18)
        .fontWeight(FontWeight.Bolder)
        .fontColor(C('t1', this.isDark))
      Text(this.description)
        .fontSize(12)
        .fontColor(C('t2', this.isDark))
        .textAlign(TextAlign.Center)
        .lineHeight(20)
        .constraintSize({ maxWidth: 220 })
        .margin({ top: 7 })
      if (this.actionText.length > 0) {
        Row({ space: 6 }) {
          AppIcon({ name: 'plus', iconSize: 16, iconColor: C('brandInk', this.isDark) })
          Text(this.actionText)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(C('brandInk', this.isDark))
        }
        .height(42)
        .padding({ left: 22, right: 22 })
        .backgroundColor(C('brand', this.isDark))
        .borderRadius(Radius.btn)
        .margin({ top: 18 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
        .onClick(() => this.onAction())
      }
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .transition(riseIn(8))
  }
}
