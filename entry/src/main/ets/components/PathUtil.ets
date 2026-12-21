/**
 * SVG path 坐标换算
 * ArkUI 的 Path.commands 坐标单位是 px，而组件尺寸属性是 vp。
 * 直接把 24 基准的设计坐标写进 commands，在 3x 屏上只有约 8vp —— 图标会显得极小。
 * 这里按 k = vp2px(1) × (目标尺寸 / 基准尺寸) 统一换算。
 *
 * 处理规则：
 * - 普通命令的所有数值都乘 k；
 * - 圆弧命令 A/a 的 rx、ry 与终点 x、y 乘 k；
 *   旋转角、large-arc-flag、sweep-flag 保持不变（flag 只能是 0/1，乘 k 会解析失败）。
 */
export function scalePath(d: string, k: number): string {
  const re: RegExp = new RegExp('[a-zA-Z]|-?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?', 'g');
  const tokens: string[] | null = d.match(re);
  if (!tokens) {
    return d;
  }
  let out: string = '';
  let cmd: string = '';
  let idx: number = 0;
  for (let i = 0; i < tokens.length; i++) {
    const t: string = tokens[i];
    const isCmd: boolean = t.length === 1 && t >= 'A' && t <= 'z' && !(t >= '0' && t <= '9');
    if (isCmd) {
      cmd = t;
      idx = 0;
      out += ` ${t}`;
      continue;
    }
    const v: number = Number(t);
    let scaled: number = v;
    if (cmd === 'A' || cmd === 'a') {
      const p: number = idx % 7;
      if (p === 2 || p === 3 || p === 4) {
        // 旋转角与 large-arc / sweep flag 必须保持原值，且输出为整数
        out += ` ${v}`;
        idx++;
        continue;
      }
      scaled = v * k;
    } else {
      scaled = v * k;
    }
    const rounded: number = Math.round(scaled * 100) / 100;
    out += ` ${rounded}`;
    idx++;
  }
  return out;
}
