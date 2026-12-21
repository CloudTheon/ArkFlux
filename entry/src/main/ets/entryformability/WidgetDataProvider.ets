// 元服务卡片数据提供者：从本地数据库读取最近一条问答
import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export interface WidgetQuestion {
  sessionId: string;
  question: string;
  answer: string;
  timeText: string;
  hasContent: boolean;
}

export class WidgetDataProvider {
  /**
   * 卡片进程与主进程共享应用沙箱，直接只读打开本地库取最近一条问答。
   * 没有任何会话时返回 hasContent=false，由卡片展示空态，不使用示例数据。
   */
  static buildData(context: common.Context, formId: string, dimension: string): Record<string, Object> {
    let question: string = '';
    let answer: string = '';
    let timeText: string = '';
    let hasContent: boolean = false;
    try {
      const config: relationalStore.StoreConfig = {
        name: 'arkflux.db',
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store = relationalStore.getRdbStoreSync(context, config);
      const rs = store.querySqlSync(
        "SELECT session_id, content, created_at FROM message WHERE role='assistant' ORDER BY created_at DESC LIMIT 1");
      if (rs.goToNextRow()) {
        const sessionId: string = rs.getString(0);
        answer = rs.getString(1);
        const at: number = Number(rs.getString(2));
        timeText = WidgetDataProvider.relative(at);
        rs.close();
        const rs2 = store.querySqlSync(
          "SELECT content FROM message WHERE session_id=? AND role='user' AND created_at<? ORDER BY created_at DESC LIMIT 1",
          [sessionId, at]);
        if (rs2.goToNextRow()) {
          question = rs2.getString(0);
        }
        rs2.close();
        hasContent = answer.length > 0;
      } else {
        rs.close();
      }
    } catch (e) {
      // 库尚未创建或无权限：按无内容处理
      hasContent = false;
    }
    return {
      'question': question,
      'answer': answer,
      'timeText': timeText,
      'hasContent': hasContent,
      'dimension': dimension
    } as Record<string, Object>;
  }

  private static relative(ts: number): string {
    const diff = Date.now() - ts;
    if (diff < 60000) {
      return '刚刚';
    }
    if (diff < 3600000) {
      return `${Math.floor(diff / 60000)} 分钟前`;
    }
    if (diff < 86400000) {
      return `${Math.floor(diff / 3600000)} 小时前`;
    }
    const d = new Date(ts);
    return `${d.getMonth() + 1}-${d.getDate()}`;
  }
}
