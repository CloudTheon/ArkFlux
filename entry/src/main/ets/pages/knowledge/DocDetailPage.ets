import { C, FontSize, Radius, Space, statusText } from '../../common/DesignTokens';
import { NavBar, StatusTag } from '../../components/CommonComponents';
import { KnowledgeService } from '../../services/KnowledgeService';
import { Document, Chunk, TimeUtil } from '../../model/Entities';
import { DatabaseService } from '../../database/DatabaseService';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';

@Component
export struct DocDetailPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  @StorageProp(AppKeys.PAGE_REFRESH_TICK) @Watch('onPageRefresh') pageRefreshTick: number = 0;
  navStack: NavPathStack = new NavPathStack();
  @State private doc: Document | undefined = undefined;
  /** 从引用溯源跳转过来时定位到的片段 */
  @State private located: Chunk | undefined = undefined;
  @State private reindexing: boolean = false;
  private service: KnowledgeService = KnowledgeService.getInstance();

  aboutToAppear(): void {
    this.refresh();
  }

  onPageRefresh(): void {
    this.refresh();
  }

  private refresh(): void {
    const id: string = AppStorage.get<string>('app.currentDocId') as string ?? '';
    this.doc = this.service.getDocument(id);
    const chunkId: string = AppStorage.get<string>('app.locateChunkId') as string ?? '';
    if (chunkId.length > 0) {
      this.located = DatabaseService.getInstance().getChunk(chunkId);
    }
  }

  build() {
    Column() {
      NavBar({ title: '文档详情', showBack: true, onBack: () => this.navStack.pop() })
      if (this.doc) {
        Scroll() {
          Column() {
            Column() {
              Row() {
                Text(this.doc.format.toUpperCase()).fontSize(10).fontWeight(FontWeight.Bold)
                  .fontColor(C('t2', this.isDark)).backgroundColor(C('graySoft', this.isDark))
                  .borderRadius(Radius.chip).padding({ left: 6, right: 6, top: 3, bottom: 3 })
                Text(this.doc.fileName).fontSize(FontSize.body).fontWeight(FontWeight.Bold)
                  .fontColor(C('t1', this.isDark)).margin({ left: Space.xs }).layoutWeight(1)
                StatusTag({ text: statusText(this.doc.status), status: this.doc.status })
              }.width('100%')
              Text(`${this.doc.chunkCount} 块 · 索引于 ${TimeUtil.relative(this.doc.importedAt)}`)
                .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                .width('100%').margin({ top: Space.sm })
              Row({ space: 4 }) {
                Button(this.reindexing ? '重新索引中…' : '重新索引')
                  .height(32).fontSize(FontSize.small)
                  .backgroundColor(C('accentSoft', this.isDark)).fontColor(C('accent', this.isDark))
                  .borderRadius(Radius.btn).enabled(!this.reindexing)
                  .onClick(() => this.doReindex())
                Button('删除文档')
                  .height(32).fontSize(FontSize.small)
                  .backgroundColor(C('errSoft', this.isDark)).fontColor(C('err', this.isDark))
                  .borderRadius(Radius.btn).onClick(() => {
                    this.service.deleteDocument(this.doc!.docId);
                    this.navStack.pop();
                  })
              }.width('100%').margin({ top: Space.sm })
            }
            .width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.card).margin({ bottom: Space.md })

            if (this.located) {
              Column() {
                Row() {
                  Text(`定位片段 #${this.located.seq + 1}`)
                    .fontSize(11).fontWeight(FontWeight.Bold).fontColor(C('accent', this.isDark))
                  Blank()
                  Text('来自引用溯源')
                    .fontSize(10).fontColor(C('t3', this.isDark))
                }.width('100%')
                Text(this.located.content)
                  .fontSize(FontSize.small).fontColor(C('t1', this.isDark))
                  .lineHeight(20).width('100%').margin({ top: 6 })
              }
              .width('100%').padding(Space.sm)
              .backgroundColor(C('accentSoft', this.isDark))
              .border({ width: { left: 2.5 }, color: C('accent', this.isDark) })
              .borderRadius(Radius.card)
              .margin({ bottom: Space.md })
            }

            Text('全文预览').fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
              .fontColor(C('t1', this.isDark)).width('100%').margin({ left: 2, bottom: Space.xs })
            Column() {
              Text(this.previewText())
                .fontSize(FontSize.body).fontColor(C('t2', this.isDark)).lineHeight(22)
                .width('100%')
              Text(`仅展示前 2000 字预览 · 原文共 ${this.doc.plainText.length} 字`)
                .fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                .width('100%').margin({ top: Space.md })
            }
            .width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.card)
          }.width('100%').padding(Space.md)
        }.width('100%').align(Alignment.TopStart).layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(C('bgCanvas', this.isDark))
  }

  private previewText(): string {
    if (!this.doc || this.doc.plainText.length === 0) {
      return '暂无可用全文';
    }
    return this.doc.plainText.substring(0, 2000);
  }

  private async doReindex(): Promise<void> {
    if (!this.doc) {
      return;
    }
    this.reindexing = true;
    AppStorageHost.toast('正在重新索引，原文保留');
    await this.service.reindex(this.doc.docId);
    this.reindexing = false;
    this.doc = this.service.getDocument(this.doc.docId);
    AppStorageHost.toast('重新索引完成');
  }
}
