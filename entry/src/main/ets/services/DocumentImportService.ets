/**
 * 文档选择与导入
 * 统一「选择真实文件 → 读取文本 → 交给 KnowledgeService 切分索引」的流程，
 * 供知识库页与对话页的「＋」共用，避免任何示例文本兜底。
 */
import { picker, fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { KnowledgeService } from './KnowledgeService';

export type ImportFileStart = (fileName: string) => void;
export type ImportChunkProgress = (fileName: string, done: number, total: number, phase: string) => void;

export class DocumentImportService {
  /**
   * 打开系统文件选择器并导入所选文件。
   * 返回成功导入的文档数量；用户取消返回 0。
   */
  static async pickAndImport(kbId: string, onFileStart: ImportFileStart,
    onProgress: ImportChunkProgress): Promise<number> {
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 5;
    const uris: string[] = await new picker.DocumentViewPicker().select(options);
    if (!uris || uris.length === 0) {
      return 0;
    }
    let count = 0;
    for (const uri of uris) {
      const fileName = DocumentImportService.decodeFileName(uri);
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(file.fd);
      const buf = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buf);
      fileIo.closeSync(file);
      const content: string = new util.TextDecoder().decodeToString(new Uint8Array(buf));
      onFileStart(fileName);
      await KnowledgeService.getInstance().importDocument(kbId, fileName, content,
        (done: number, total: number, phase: string) => {
          onProgress(fileName, done, total, phase);
        });
      count++;
    }
    return count;
  }

  /**
   * 从文件 URI 提取并解码文件名。
   * picker 返回的 URI 中文件名常含 %XX（中文/空格被转义），直接 substring 会显示成乱码。
   */
  static decodeFileName(uri: string): string {
    const raw = uri.substring(uri.lastIndexOf('/') + 1).split('?')[0];
    try {
      return decodeURIComponent(raw);
    } catch (e) {
      return raw;
    }
  }
}
