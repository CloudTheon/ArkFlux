import { DocFormat, Chunk, IdUtil } from '../model/Entities';

export interface TextChunkRaw {
  content: string;
  startOffset: number;
  endOffset: number;
}

/** 文档解析与切分（M5） */
export class DocParserService {
  static detectFormat(fileName: string): DocFormat {
    const lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return 'pdf';
    }
    if (lower.endsWith('.docx') || lower.endsWith('.doc')) {
      return 'docx';
    }
    if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
      return 'md';
    }
    return 'txt';
  }

  /** 解析：目前支持纯文本入参；PDF/DOCX 由文件导入层抽取文本后传入 */
  static parse(content: string, format: DocFormat): string {
    let text = content;
    if (format === 'md') {
      // 去除 markdown  markup，保留标题文字
      text = content
        .replace(/^#{1,6}\s+/gm, '')
        .replace(/\*\*(.+?)\*\*/g, '$1')
        .replace(/\[(.+?)\]\(.+?\)/g, '$1')
        .replace(/`{1,3}/g, '');
    }
    return text.replace(/\r\n/g, '\n').trim();
  }

  /** 按字数切分，带重叠 */
  static split(text: string, chunkSize: number, overlap: number): Chunk[] {
    if (text.length === 0) {
      return [];
    }
    const size = Math.max(50, chunkSize);
    const ov = Math.max(0, Math.min(overlap, size - 1));
    const step = size - ov;
    const result: Chunk[] = [];
    let offset = 0;
    let seq = 0;
    while (offset < text.length) {
      const end = Math.min(offset + size, text.length);
      const segment = text.substring(offset, end).trim();
      if (segment.length > 0) {
        const c: Chunk = {
          chunkId: IdUtil.gen('chunk'), docId: '', kbId: '',
          seq, content: segment, startOffset: offset, endOffset: end
        };
        result.push(c);
        seq += 1;
      }
      if (end >= text.length) {
        break;
      }
      offset += step;
    }
    return result;
  }

  /** 内容哈希（去重） */
  static hash(content: string): string {
    let h1 = 0x811c9dc5;
    let h2 = 0x01000193;
    for (let i = 0; i < content.length; i++) {
      const c = content.charCodeAt(i);
      h1 = Math.imul(h1 ^ c, 0x01000193);
      h2 = Math.imul(h2 + c + i, 0x85ebca6b);
    }
    return `${(h1 >>> 0).toString(16)}${(h2 >>> 0).toString(16)}`;
  }

  /** GBK 乱码修正提示（检测常见乱码特征） */
  static looksLikeGarbled(text: string): boolean {
    return text.includes('\uFFFD') || (text.match(/[\u00C0-\u00FF]{4,}/g)?.length ?? 0) > 3;
  }
}
