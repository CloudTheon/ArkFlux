/**
 * ArkFlux 图标与品牌标识
 * - BrandLogo：直接引用 logo/*.svg 资源（arkflux_icon.svg / arkflux_icon_reverse.svg），
 *   与品牌源文件、设计稿完全一致。
 * - Wordmark：arkflu + 强调色 x
 * - AppIcon：24×24 基准坐标的线性图标；因 Path.commands 的单位是 px，
 *   绘制前统一按 vp2px(1)×(iconSize/24) 换算，避免在 3x 屏上缩成约 1/3 大小
 */
import { scalePath } from './PathUtil';

/** 品牌双弧线标识 */
@Component
export struct BrandLogo {
  @StorageLink('app.isDark') isDark: boolean = false;
  /** 显示尺寸（vp） */
  logoSize: number = 96;
  /** 强制反色（深色底用） */
  reverse: boolean = false;

  build() {
    Image(this.reverse || this.isDark
      ? $r('app.media.arkflux_icon_reverse')
      : $r('app.media.arkflux_icon'))
      .width(this.logoSize)
      .height(this.logoSize)
      .objectFit(ImageFit.Contain)
      .draggable(false)
  }
}

/** 字标 arkflux（x 用强调色） */
@Component
export struct Wordmark {
  @StorageLink('app.isDark') isDark: boolean = false;
  fontSize: number = 30;
  reverse: boolean = false;

  build() {
    Text() {
      Span('arkflu')
        .fontSize(this.fontSize)
        .fontWeight(FontWeight.Bolder)
        .fontColor(this.reverse || this.isDark ? '#FFFFFFFF' : '#FF0C447C')
      Span('x')
        .fontSize(this.fontSize)
        .fontWeight(FontWeight.Bolder)
        .fontColor(this.reverse || this.isDark ? '#FF85B7EB' : '#FF378ADD')
    }
    .letterSpacing(-1)
  }
}

/** 会话空态插画：严格按设计稿 B3-empty 的实际渲染（150×120）
 * 气泡 rect(20,18,110×70,r14) + 左下尾巴。
 * 注：设计稿里两条弧线的 transform 把坐标算到了画布外（x 为负），浏览器中不可见，
 * 因此这里按实际可见效果只保留气泡与尾巴。
 */
@Component
export struct BrandIllustration {
  @StorageLink('app.isDark') isDark: boolean = false;

  /** 1 个设计单位 = 1vp，commands 单位是 px，故换算系数为 vp2px(1) */
  private ik(): number {
    return vp2px(1);
  }

  build() {
    Shape() {
      // 气泡
      Path()
        .commands(scalePath('M34 18 H116 A14 14 0 0 1 130 32 V74 A14 14 0 0 1 116 88 H34 A14 14 0 0 1 20 74 V32 A14 14 0 0 1 34 18 Z', this.ik()))
        .fill(this.isDark ? '#FF15293F' : '#FFE9F2FC')
        .stroke(this.isDark ? '#FF274864' : '#FFC8DFF6')
        .strokeWidth(1.5)
      // 尾巴
      Path()
        .commands(scalePath('M45 88 L38 104 L58 91 Z', this.ik()))
        .fill(this.isDark ? '#FF15293F' : '#FFE9F2FC')
        .stroke(this.isDark ? '#FF274864' : '#FFC8DFF6')
        .strokeWidth(1.5)
        .strokeLineJoin(LineJoinStyle.Round)
    }
    .width(150)
    .height(120)
    .clip(true)
  }
}

/**
 * 线性图标：24×24 基准，2px 描边、圆头圆角。
 * 坐标按 vp2px 换算为 px 后绘制，组件尺寸以 vp 给出，二者视觉一致。
 */
@Component
export struct AppIcon {
  @StorageLink('app.isDark') isDark: boolean = false;
  name: string = 'info';
  iconSize: number = 20;
  /** 传空则使用主文本色 */
  iconColor: string = '';
  strokeW: number = 2;

  private clr(): string {
    return this.iconColor.length > 0 ? this.iconColor : (this.isDark ? '#FFE6ECF4' : '#FF1B2433');
  }

  /** 坐标换算系数：24 基准 → 目标尺寸（commands 单位是 px） */
  private k(): number {
    return vp2px(1) * (this.iconSize / 24);
  }

  private pd(cmd: string): string {
    return scalePath(cmd, this.k());
  }

  /** 描边随尺寸等比缩放（单位 vp） */
  private sw(): number {
    return this.strokeW * (this.iconSize / 24);
  }

  build() {
    Shape() {
      if (this.name === 'chat') {
        Path()
          .commands(this.pd('M21 12A8 8 0 0 1 9.4 19.1L4 20l1-4.9A8 8 0 1 1 21 12z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'book') {
        Path()
          .commands(this.pd('M4 19.5A2.5 2.5 0 0 1 6.5 17H20V3H6.5A2.5 2.5 0 0 0 4 5.5v14z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M4 19.5A2.5 2.5 0 0 0 6.5 22H20v-5'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'settings') {
        Path()
          .commands(this.pd('M4 7h10M18 7h2M4 17h2M10 17h10'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M13.8 7a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0-4.4 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M5.8 17a2.2 2.2 0 1 0 4.4 0a2.2 2.2 0 1 0-4.4 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'plus') {
        Path()
          .commands(this.pd('M12 5v14M5 12h14'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'search' || this.name === 'search-kb') {
        Path()
          .commands(this.pd('M4 11a7 7 0 1 0 14 0a7 7 0 1 0-14 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M16.2 16.2L20.5 20.5'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'back') {
        Path()
          .commands(this.pd('M15 5L8 12l7 7'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'chevron') {
        Path()
          .commands(this.pd('M9 5l7 7-7 7'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'eye') {
        Path()
          .commands(this.pd('M2 12C5.5 5 12 5 12 5s6.5 0 10 7c-3.5 7-10 7-10 7S5.5 19 2 12z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'eye-off') {
        Path()
          .commands(this.pd('M2 12C5.5 5 12 5 12 5s6.5 0 10 7c-3.5 7-10 7-10 7S5.5 19 2 12z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M3 3l18 18'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'lock') {
        Path()
          .commands(this.pd('M6 10h12a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M8 10V7a4 4 0 0 1 8 0v3'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'devices') {
        Path()
          .commands(this.pd('M3.5 9.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M15.5 3.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M15.5 15.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M8.2 10.8L15.8 7.2M8.2 13.2l7.6 3.6'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'phone') {
        Path()
          .commands(this.pd('M7 2h10a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M10 18h4'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'tablet') {
        Path()
          .commands(this.pd('M5 2h14a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M10 18h4'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'laptop') {
        Path()
          .commands(this.pd('M4 5h16v11H4z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M2 19h20'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'sync') {
        Path()
          .commands(this.pd('M20.5 12a8.5 8.5 0 1 1-2.5-6'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M21 3v6h-6'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'check') {
        Path()
          .commands(this.pd('M5 13l4 4L19 7'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'close') {
        Path()
          .commands(this.pd('M6 6l12 12M18 6L6 18'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'warning') {
        Path()
          .commands(this.pd('M10.3 4.3L1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 4.3a2 2 0 0 0-3.4 0z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M12 9v4M12 17h0.01'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'file') {
        Path()
          .commands(this.pd('M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M14 2v6h6'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'send') {
        Path()
          .commands(this.pd('M12 19V5M5 12l7-7 7 7'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'trash') {
        Path()
          .commands(this.pd('M3 6h18M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'edit') {
        Path()
          .commands(this.pd('M12 20h9'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else if (this.name === 'moon') {
        Path()
          .commands(this.pd('M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      } else {
        Path()
          .commands(this.pd('M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
        Path()
          .commands(this.pd('M12 8h0.01M11 12h1v5h1'))
          .fill(Color.Transparent).stroke(this.clr())
          .strokeWidth(this.sw()).strokeLineCap(LineCapStyle.Round)
      }
    }
    .width(this.iconSize)
    .height(this.iconSize)
  }
}
