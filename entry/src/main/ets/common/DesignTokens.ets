/**
 * ArkFlux 设计令牌
 * 源自 design/arkflux-ui-design.html v1.0，品牌色取自 logo 双弧线。
 */

export enum ThemeMode {
  SYSTEM = 0,
  LIGHT = 1,
  DARK = 2
}

/** 颜色令牌表（浅色/深色共用结构） */
export interface ColorTable {
  bg: string;
  bgCanvas: string;
  card: string;
  card2: string;
  line: string;
  t1: string;
  t2: string;
  t3: string;
  brand: string;
  brandInk: string;
  accent: string;
  accentSoft: string;
  accentLine: string;
  soft: string;
  user: string;
  userInk: string;
  ok: string;
  okSoft: string;
  warn: string;
  warnSoft: string;
  err: string;
  errSoft: string;
  graySoft: string;
}

export const LightColor: ColorTable = {
  bg: '#FFEDF0F5', bgCanvas: '#FFF3F5F8', card: '#FFFFFFFF', card2: '#FFF7F9FC',
  line: '#FFE3E8EF', t1: '#FF1B2433', t2: '#FF5B6A80', t3: '#FF93A0B2',
  brand: '#FF0C447C', brandInk: '#FFFFFFFF', accent: '#FF378ADD',
  accentSoft: '#FFE9F2FC', accentLine: '#FFC8DFF6', soft: '#FF85B7EB',
  user: '#FF0C447C', userInk: '#FFFFFFFF', ok: '#FF1E9E60', okSoft: '#FFE2F5EB',
  warn: '#FFD9820B', warnSoft: '#FFFBF0DC', err: '#FFD64545', errSoft: '#FFFAE9E9',
  graySoft: '#FFF0F2F5'
};

export const DarkColor: ColorTable = {
  bg: '#FF0E131A', bgCanvas: '#FF0E131A', card: '#FF171E28', card2: '#FF121923',
  line: '#FF242E3C', t1: '#FFE6ECF4', t2: '#FF96A4B8', t3: '#FF647188',
  brand: '#FF4A96E8', brandInk: '#FF071D38', accent: '#FF5CA4EC',
  accentSoft: '#FF15293F', accentLine: '#FF274864', soft: '#FF85B7EB',
  user: '#FF3D8BE0', userInk: '#FF071D38', ok: '#FF3DBE7C', okSoft: '#FF12291D',
  warn: '#FFE8A33D', warnSoft: '#FF2E2412', err: '#FFE86A6A', errSoft: '#FF311617',
  graySoft: '#FF1A212C'
};

/** 颜色查询：根据是否深色返回对应令牌值 */
export function C(key: string, isDark: boolean): string {
  const t: ColorTable = isDark ? DarkColor : LightColor;
  switch (key) {
    case 'bg': return t.bg;
    case 'bgCanvas': return t.bgCanvas;
    case 'card': return t.card;
    case 'card2': return t.card2;
    case 'line': return t.line;
    case 't1': return t.t1;
    case 't2': return t.t2;
    case 't3': return t.t3;
    case 'brand': return t.brand;
    case 'brandInk': return t.brandInk;
    case 'accent': return t.accent;
    case 'accentSoft': return t.accentSoft;
    case 'accentLine': return t.accentLine;
    case 'soft': return t.soft;
    case 'user': return t.user;
    case 'userInk': return t.userInk;
    case 'ok': return t.ok;
    case 'okSoft': return t.okSoft;
    case 'warn': return t.warn;
    case 'warnSoft': return t.warnSoft;
    case 'err': return t.err;
    case 'errSoft': return t.errSoft;
    case 'graySoft': return t.graySoft;
    default: return '#FFFFFFFF';
  }
}

export class FontSize {
  static readonly caption: number = 10;
  static readonly small: number = 12;
  static readonly body: number = 14;
  static readonly titleSm: number = 16;
  static readonly title: number = 18;
  static readonly headline: number = 22;
  static readonly brand: number = 30;
}

export class Radius {
  static readonly tag: number = 6;
  static readonly chip: number = 8;
  static readonly btn: number = 12;
  static readonly card: number = 16;
  static readonly sheet: number = 22;
  static readonly dialog: number = 20;
  static readonly pill: number = 999;
}

export class Space {
  static readonly xxs: number = 4;
  static readonly xs: number = 8;
  static readonly sm: number = 12;
  static readonly md: number = 16;
  static readonly lg: number = 24;
  static readonly xl: number = 32;
  static readonly xxl: number = 48;
}

export interface TagPalette {
  fg: string;
  bg: string;
}

export function statusTag(status: string, isDark: boolean): TagPalette {
  switch (status) {
    case 'ready':
    case 'ok':
    case 'synced':
    case 'verified':
      return { fg: C('ok', isDark), bg: C('okSoft', isDark) };
    case 'parsing':
    case 'chunking':
    case 'embedding':
    case 'syncing':
    case 'info':
    case 'active':
      return { fg: C('accent', isDark), bg: C('accentSoft', isDark) };
    case 'warn':
    case 'pending':
    case 'fallback':
      return { fg: C('warn', isDark), bg: C('warnSoft', isDark) };
    case 'failed':
    case 'error':
      return { fg: C('err', isDark), bg: C('errSoft', isDark) };
    default:
      return { fg: C('t3', isDark), bg: C('graySoft', isDark) };
  }
}

/** 状态中文文案 */
export class StatusTextMap {
  private map: Map<string, string> = new Map<string, string>();
  constructor() {
    this.map.set('parsing', '解析中');
    this.map.set('chunking', '切分中');
    this.map.set('embedding', '向量化中');
    this.map.set('ready', '就绪');
    this.map.set('failed', '失败');
    this.map.set('pending', '待同步');
    this.map.set('syncing', '同步中');
    this.map.set('synced', '已同步');
    this.map.set('verified', '已验证');
    this.map.set('unverified', '未验证');
  }
  get(status: string): string {
    return this.map.get(status) ?? status;
  }
}
export const STATUS_TEXT: StatusTextMap = new StatusTextMap();
export function statusText(status: string): string {
  return STATUS_TEXT.get(status);
}

export interface ModeMeta {
  label: string;
  flow: string;
  desc: string;
}

export function modeMeta(mode: string): ModeMeta {
  switch (mode) {
    case 'llm':
      return {
        label: '快速问答',
        flow: '生成 → 整理',
        desc: '不检索知识库、不做校验，直接生成答案；速度最快，答案无引用。'
      };
    case 'rag':
      return {
        label: '检索问答',
        flow: '规划 → 检索 → 生成 → 整理',
        desc: '先检索知识库再生成，答案附可展开引用；不做事后校验与回退。'
      };
    default:
      return {
        label: '严谨问答',
        flow: '规划 → 检索 → 生成 → 校验 → 整理（可回退重检）',
        desc: '五类角色协作，校验不通过会自动重新检索；最可靠，耗时也最长。'
      };
  }
}
