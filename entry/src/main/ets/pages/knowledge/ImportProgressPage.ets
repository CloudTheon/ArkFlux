import { C, FontSize, Radius, Space, statusText } from '../../common/DesignTokens';
import { NavBar, StatusTag } from '../../components/CommonComponents';
import { KnowledgeService } from '../../services/KnowledgeService';
import { Document } from '../../model/Entities';
import { Motion } from '../../common/Motion';

interface DocProgressItem {
  name: string;
  detail: string;
  status: string;
}

@Component
export struct ImportProgressPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @State private docs: DocProgressItem[] = [];
  @State private total: number = 0;
  @State private done: number = 0;
  @State private runningName: string = '';

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    const kbId: string = AppStorage.get<string>('app.activeKbId') as string ?? '';
    const list: Document[] = KnowledgeService.getInstance().listDocuments(kbId);
    this.total = list.length;
    let done = 0;
    let running = '';
    this.docs = list.map((d) => {
      if (d.status === 'ready') {
        done++;
      }
      if (running.length === 0 &&
        (d.status === 'parsing' || d.status === 'chunking' || d.status === 'embedding')) {
        running = d.fileName;
      }
      const item: DocProgressItem = {
        name: d.fileName, detail: `${d.chunkCount} 块 · ${statusText(d.status)}`, status: d.status
      };
      return item;
    });
    this.done = done;
    this.runningName = running;
  }

  /** 已完成占比，避免除零 */
  private percent(): number {
    if (this.total <= 0) {
      return 0;
    }
    return Math.round((this.done / this.total) * 100);
  }

  private summaryTitle(): string {
    if (this.runningName.length > 0) {
      return '正在导入';
    }
    if (this.total > 0 && this.done === this.total) {
      return '导入完成';
    }
    return '导入队列';
  }

  private summaryText(): string {
    const base = `${this.done} / ${this.total} 已完成`;
    return this.runningName.length > 0 ? `${base} · 正在处理《${this.runningName}》` : base;
  }

  build() {
    Column() {
      NavBar({ title: '导入进度', showBack: true, onBack: () => this.navStack.pop() })
      Scroll() {
        Column() {
          ForEach(this.docs, (d: DocProgressItem) => {
            Row() {
              Column() {
                Text(d.name).fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(d.detail).fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 3 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              StatusTag({ text: statusText(d.status), status: d.status })
            }
            .width('100%').padding(Space.sm).backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.card).margin({ bottom: Space.xs })
            .transition(TransitionEffect.OPACITY.animation({ duration: Motion.FAST }))
          })

          if (this.total > 0) {
            Column() {
              Row() {
                Text(this.summaryTitle())
                  .fontSize(FontSize.body).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
                Blank()
                Text(`${this.percent()}%`)
                  .fontSize(15).fontWeight(FontWeight.Bolder).fontColor(C('accent', this.isDark))
              }.width('100%')

              Text(this.summaryText())
                .fontSize(FontSize.small).fontColor(C('t2', this.isDark)).margin({ top: 6 })
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })

              Stack({ alignContent: Alignment.Start }) {
                Row().width('100%').height(6).backgroundColor(C('card2', this.isDark)).borderRadius(3)
                Row()
                  .width(`${this.percent()}%`)
                  .height(6)
                  .backgroundColor(C('accent', this.isDark))
                  .borderRadius(3)
                  .animation({ duration: Motion.SLOW, curve: Curve.FastOutSlowIn })
              }
              .width('100%')
              .margin({ top: Space.sm })

              Text('中断后自动保存断点，下次进入可继续处理')
                .fontSize(10).fontColor(C('t3', this.isDark)).margin({ top: Space.sm })
            }
            .width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
            .borderRadius(Radius.card).margin({ top: Space.md })
            .transition(TransitionEffect.OPACITY.animation({ duration: Motion.BASE }))
          }
        }.width('100%').padding(Space.md)
      }.width('100%').align(Alignment.TopStart).layoutWeight(1)
    }.width('100%').height('100%').backgroundColor(C('bgCanvas', this.isDark))
  }
}
