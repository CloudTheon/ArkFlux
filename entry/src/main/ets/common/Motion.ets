/**
 * 动效令牌（Motion Tokens）
 * 统一时长与曲线，保证全局节奏一致：
 * - PRESS 110ms：点击反馈，必须即时
 * - FAST  160ms：小范围状态变化（颜色、淡入淡出）
 * - BASE  220ms：常规进场、内容切换
 * - SLOW  300ms：浮层/弹窗，允许被感知
 */

export class Motion {
  static readonly PRESS: number = 110;
  static readonly FAST: number = 160;
  static readonly BASE: number = 220;
  static readonly SLOW: number = 300;
}

/** 纯淡入淡出（用于页面内容切换） */
export function fadeIn(duration: number = Motion.FAST): TransitionEffect {
  return TransitionEffect.OPACITY.animation({ duration: duration, curve: Curve.FastOutSlowIn });
}

/** 上浮淡入（用于卡片、结果横幅、新出现的块） */
export function riseIn(offset: number = 10, duration: number = Motion.BASE): TransitionEffect {
  return TransitionEffect.OPACITY
    .combine(TransitionEffect.translate({ y: offset }))
    .animation({ duration: duration, curve: Curve.FastOutSlowIn });
}

/** 遮罩层：快速淡入，退场更快，避免拖沓 */
export function scrimTransition(): TransitionEffect {
  const appear: TransitionEffect = TransitionEffect.OPACITY
    .animation({ duration: Motion.FAST, curve: Curve.EaseOut });
  const vanish: TransitionEffect = TransitionEffect.OPACITY
    .animation({ duration: 120, curve: Curve.EaseOut });
  return TransitionEffect.asymmetric(appear, vanish);
}

/** 底部浮层：从下方滑入 + 淡入，退场向下收回 */
export function sheetTransition(offset: number = 56): TransitionEffect {
  const appear: TransitionEffect = TransitionEffect.OPACITY
    .combine(TransitionEffect.translate({ y: offset }))
    .animation({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn });
  const vanish: TransitionEffect = TransitionEffect.OPACITY
    .combine(TransitionEffect.translate({ y: offset }))
    .animation({ duration: Motion.FAST, curve: Curve.FastOutLinearIn });
  return TransitionEffect.asymmetric(appear, vanish);
}

/** 弹窗：轻微放大 + 淡入，符合"从中心出现"的直觉 */
export function dialogTransition(): TransitionEffect {
  const appear: TransitionEffect = TransitionEffect.OPACITY
    .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }))
    .animation({ duration: Motion.BASE, curve: Curve.FastOutSlowIn });
  const vanish: TransitionEffect = TransitionEffect.OPACITY
    .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
    .animation({ duration: 120, curve: Curve.FastOutLinearIn });
  return TransitionEffect.asymmetric(appear, vanish);
}
