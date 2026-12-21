import { C, FontSize, Radius, Space, statusTag, statusText } from '../../common/DesignTokens';
import { NavBar, StatusTag, EmptyState, ConfirmDialog } from '../../components/CommonComponents';
import { KnowledgeService } from '../../services/KnowledgeService';
import { Document, TimeUtil } from '../../model/Entities';
import { promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';
import { util } from '@kit.ArkTS';
import { DocumentImportService } from '../../services/DocumentImportService';

@Component
export struct DocumentsPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  navStack: NavPathStack = new NavPathStack();
  @State private kbId: string = '';
  @State private kbName: string = '知识库';
  @State private docs: Document[] = [];
  @State private showDelete: boolean = false;
  @State private targetDoc: Document | undefined = undefined;
  @State private importing: boolean = false;
  @State private progressText: string = '';
  private service: KnowledgeService = KnowledgeService.getInstance();

  aboutToAppear(): void {
    this.refresh();
  }

  onPageRefresh(): void {
    this.refresh();
  }

  private refresh(): void {
    this.kbId = AppStorage.get<string>('app.activeKbId') ?? '';
    this.docs = this.service.listDocuments(this.kbId);
  }

  build() {
    Stack() {
      Column() {
        NavBar({ title: this.kbName, subtitle: `${this.docs.length} 篇`, showBack: true,
          onBack: () => this.navStack.pop() })

        Button('导入文档（TXT / MD / PDF / DOCX）')
          .width('calc(100% - 32vp)')
          .height(40)
          .fontSize(FontSize.small)
          .backgroundColor(C('brand', this.isDark))
          .fontColor(C('brandInk', this.isDark))
          .borderRadius(Radius.btn)
          .margin({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
          .onClick(() => this.pickFiles())

        if (this.docs.length === 0) {
          EmptyState({ title: '还没有文档', description: '导入 TXT、MD、PDF、DOCX 文档开始构建本地知识库。',
            actionText: '导入文档', onAction: () => this.pickFiles() })
        } else {
          List() {
            ForEach(this.docs, (d: Document) => {
              ListItem() {
                this.docItem(d)
              }
            }, (d: Document) => d.docId)
          }.width('100%').layoutWeight(1)
        }

        if (this.importing) {
          Row() {
            Text(this.progressText).fontSize(FontSize.small).fontColor(C('accent', this.isDark))
              .layoutWeight(1)
            Text('查看进度 ›').fontSize(FontSize.small).fontColor(C('accent', this.isDark))
              .onClick(() => this.navStack.pushPathByName('ImportProgress', null))
          }.width('100%').padding(Space.md).backgroundColor(C('accentSoft', this.isDark))
        }
      }
      .width('100%').height('100%')
      .backgroundColor(C('bgCanvas', this.isDark))

      ConfirmDialog({
        visible: this.showDelete,
        title: '删除该文档？',
        message: `将删除「${this.targetDoc?.fileName ?? ''}」及其全部知识块与向量，此操作不可恢复。`,
        confirmText: '删除', danger: true,
        onConfirm: () => {
          if (this.targetDoc) {
            this.service.deleteDocument(this.targetDoc.docId);
            this.docs = this.service.listDocuments(this.kbId);
          }
        }
      })
    }.width('100%').height('100%')
  }

  @Builder
  docItem(d: Document) {
    Row() {
      Text(d.format.toUpperCase()).fontSize(10).fontWeight(FontWeight.Bold)
        .fontColor(C('t2', this.isDark)).backgroundColor(C('graySoft', this.isDark))
        .borderRadius(Radius.chip).padding({ left: 6, right: 6, top: 3, bottom: 3 })
        .margin({ right: Space.sm })
      Column() {
        Text(d.fileName).fontSize(FontSize.body).fontWeight(FontWeight.Bold)
          .fontColor(C('t1', this.isDark)).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${this.formatSize(d.fileSize)} · ${d.chunkCount} 块 · ${TimeUtil.relative(d.importedAt)}`)
          .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 3 })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      StatusTag({ text: statusText(d.status), status: d.status })
    }
    .width('100%').padding({ left: Space.md, right: Space.md, top: 12, bottom: 12 })
    .backgroundColor(C('card', this.isDark)).borderRadius(Radius.card)
    .margin({ bottom: Space.xs })
    .onClick(() => {
      AppStorage.setOrCreate<string>('app.currentDocId', d.docId);
      AppStorage.setOrCreate<string>('app.locateChunkId', '');
      this.navStack.pushPathByName('DocDetail', null);
    })
  }

  private formatSize(size: number): string {
    if (size < 1024) {
      return `${size} B`;
    }
    if (size < 1024 * 1024) {
      return `${(size / 1024).toFixed(0)} KB`;
    }
    return `${(size / 1024 / 1024).toFixed(1)} MB`;
  }

  private async pickFiles(): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 5;
      const uris = await new picker.DocumentViewPicker().select(options);
      if (!uris || uris.length === 0) {
        return;
      }
      this.importing = true;
      for (const uri of uris) {
        const fileName = DocumentImportService.decodeFileName(uri);
        const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
        const stat = fileIo.statSync(file.fd);
        const buf = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buf);
        fileIo.closeSync(file);
        let content = '';
        const lower = fileName.toLowerCase();
        const decoder = new util.TextDecoder();
        content = lower.endsWith('.md') || lower.endsWith('.txt')
          ? decoder.decodeToString(new Uint8Array(buf))
          : decoder.decodeToString(new Uint8Array(buf));
        this.progressText = `正在导入 ${fileName}`;
        await this.service.importDocument(this.kbId, fileName, content,
          (done: number, total: number, phase: string) => {
            this.progressText = `${fileName} · ${phase} ${done}/${total}`;
          });
      }
      this.importing = false;
      this.progressText = '';
      this.docs = this.service.listDocuments(this.kbId);
      AppStorageHost.toast('文档导入完成');
    } catch (e) {
      this.importing = false;
      AppStorageHost.toast('E301 文档解析失败，请检查文件');
    }
  }
}
