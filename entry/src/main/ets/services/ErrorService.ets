import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppStorageHost } from '../common/AppStorageHost';
import { ApiError } from '../model/Entities';

const DOMAIN: number = 0x0001;

/** 错误码文案表（对齐《错误码与日志规范》） */
class ErrorMessageMap {
  private map: Map<string, string> = new Map<string, string>();
  constructor() {
    this.map.set('E101', '网络连接失败，请检查网络后重试。');
    this.map.set('E200', '服务凭据无效或已过期，请检查 API Key 后重新验证。');
    this.map.set('E201', '密钥无效或无权限，请检查 API Key。');
    this.map.set('E203', '请求参数有误，已自动恢复默认配置，请重试。');
    this.map.set('E207', '所选模型不可用，已回退默认服务。');
    this.map.set('E301', '文档解析失败：文件损坏或格式不支持，可转换后重新导入。');
    this.map.set('E400', '请求参数有误，已自动恢复默认配置，请重试。');
    this.map.set('E406', '文档暂无可用全文，原文定位不可用。');
    this.map.set('E500', '本地安全存储初始化失败，请重启应用。');
    this.map.set('E600', '模型不存在，请检查模型名。');
    this.map.set('E601', '请求限流，请稍后重试。');
    this.map.set('E602', '服务内部错误，请稍后重试。');
    this.map.set('E603', '服务返回格式异常，请重试。');
    this.map.set('E604', '所有模型调用失败，请检查服务配置。');
    this.map.set('E704', '问答模式无效，已回退默认模式。');
    this.map.set('E804', '反馈参数无效。');
    this.map.set('E805', '分享或剪贴板写入失败。');
    this.map.set('E903', '对端设备内容不可用。');
  }
  get(code: string): string {
    return this.map.get(code) ?? `发生错误（${code}），请重试。`;
  }
}
const ERR_MSGS: ErrorMessageMap = new ErrorMessageMap();

export class ErrorService {
  static message(code: string): string {
    return ERR_MSGS.get(code);
  }

  static make(code: string, cause?: string): ApiError {
    const e: ApiError = {
      code: code,
      message: ErrorService.message(code),
      recoverable: ErrorService.isRecoverable(code)
    };
    if (cause !== undefined) {
      e.cause = cause;
    }
    return e;
  }

  static isRecoverable(code: string): boolean {
    return ['E101', 'E203', 'E601', 'E602', 'E603', 'E604', 'E805'].includes(code);
  }

  static report(code: string, operation: string, fields: Map<string, Object>): void {
    hilog.error(DOMAIN, 'ArkFlux', '[%{public}s] %{public}s', code, operation);
  }

  static reportSimple(code: string, operation: string): void {
    hilog.error(DOMAIN, 'ArkFlux', '[%{public}s] %{public}s', code, operation);
  }

  static info(event: string, fields: Map<string, Object>): void {
    hilog.info(DOMAIN, 'ArkFlux', '%{public}s', event);
  }

  static toastError(code: string): void {
    AppStorageHost.toast(ErrorService.message(code));
  }
}
