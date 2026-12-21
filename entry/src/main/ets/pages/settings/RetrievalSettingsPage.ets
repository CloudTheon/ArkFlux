import { C, FontSize, Radius, Space } from '../../common/DesignTokens';
import { NavBar } from '../../components/CommonComponents';
import { ConfigService } from '../../services/ConfigService';
import { AppStorageHost, AppKeys } from '../../common/AppStorageHost';

@Component
export struct RetrievalSettingsPage {
  @StorageLink('app.isDark') isDark: boolean = false;
  navStack: NavPathStack = new NavPathStack();
  @StorageLink(AppKeys.TOP_K) topK: number = 5;
  @StorageLink(AppKeys.THRESHOLD) threshold: number = 0.6;
  @StorageLink(AppKeys.CHUNK_SIZE) chunkSize: number = 400;
  @StorageLink(AppKeys.OVERLAP) overlap: number = 50;
  @StorageLink(AppKeys.CITATION_VISIBLE) citationVisible: boolean = true;
  @StorageLink(AppKeys.RETRIEVAL_DEBUG) retrievalDebug: boolean = false;
  @StorageLink(AppKeys.CONTEXT_WINDOW) contextWindow: number = 6;
  @StorageLink(AppKeys.SUMMARY_THRESHOLD) summaryThreshold: number = 10;
  private cfg: ConfigService = ConfigService.getInstance();

  build() {
    Column() {
      NavBar({ title: '检索与显示', showBack: true, onBack: () => this.navStack.pop() })
      Scroll() {
        Column() {
          Column() {
            Row() {
              Text('Top-K 返回数量').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
              Blank()
              Text(`${this.topK}`).fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
                .fontColor(C('accent', this.isDark))
            }.width('100%')
            Slider({ value: this.topK, min: 1, max: 20, step: 1 })
              .width('100%').onChange((v: number) => { this.topK = Math.round(v); this.save(); })

            Row() {
              Text('相似度阈值').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
              Blank()
              Text(this.threshold.toFixed(2)).fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
                .fontColor(C('accent', this.isDark))
            }.width('100%').margin({ top: Space.md })
            Slider({ value: this.threshold, min: 0.3, max: 0.95, step: 0.01 })
              .width('100%').onChange((v: number) => { this.threshold = Number(v.toFixed(2)); this.save(); })
          }.width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
          .borderRadius(Radius.card)

          Column() {
            Row() {
              Column() {
                Text('上下文记忆').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('按消息条数计算，2 条 = 1 轮问答；三档模式共用')
                  .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text(`${Math.floor(this.contextWindow / 2)} 轮`)
                .fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
                .fontColor(C('accent', this.isDark))
            }.width('100%')
            Slider({ value: this.contextWindow, min: 2, max: 20, step: 2 })
              .width('100%')
              .onChange((v: number) => {
                this.contextWindow = Math.round(v);
                this.save();
              })

            Divider().color(C('line', this.isDark)).margin({ top: Space.sm, bottom: Space.sm })
            Row() {
              Column() {
                Text('摘要阈值').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('未摘要历史超过该条数时，先滚动摘要再保留近期原文')
                  .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 2 })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text(`${this.summaryThreshold} 条`)
                .fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
                .fontColor(C('accent', this.isDark))
            }.width('100%')
            Slider({ value: this.summaryThreshold, min: 4, max: 40, step: 2 })
              .width('100%')
              .onChange((v: number) => {
                this.summaryThreshold = Math.round(v);
                this.save();
              })
          }.width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
          .borderRadius(Radius.card).margin({ top: Space.md })

          Column() {
            Row() {
              Column() {
                Text('切分块大小').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('单个片段的最大字数').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              TextInput({ text: `${this.chunkSize}` }).width(70).height(36)
                .fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                .backgroundColor(C('card2', this.isDark)).borderRadius(Radius.chip)
                .onChange((v: string) => { this.chunkSize = Number(v) || 400; this.save(); })
            }.width('100%')
            Divider().color(C('line', this.isDark)).margin({ top: Space.sm, bottom: Space.sm })
            Row() {
              Column() {
                Text('块重叠').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('相邻片段重叠字数').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              TextInput({ text: `${this.overlap}` }).width(70).height(36)
                .fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                .backgroundColor(C('card2', this.isDark)).borderRadius(Radius.chip)
                .onChange((v: string) => { this.overlap = Number(v) || 50; this.save(); })
            }.width('100%')
          }.width('100%').padding(Space.md).backgroundColor(C('card', this.isDark))
          .borderRadius(Radius.card).margin({ top: Space.md })

          Column() {
            Row() {
              Column() {
                Text('显示引用标记').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('答案内展示 [n] 出处角标').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Toggle({ type: ToggleType.Switch, isOn: this.citationVisible })
                .onChange((v: boolean) => { this.citationVisible = v; this.save(); })
            }.width('100%').height(56)
            Divider().color(C('line', this.isDark))
            Row() {
              Column() {
                Text('检索调试').fontSize(FontSize.body).fontColor(C('t1', this.isDark))
                Text('会话中展示命中片段与相似度').fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Toggle({ type: ToggleType.Switch, isOn: this.retrievalDebug })
                .onChange((v: boolean) => { this.retrievalDebug = v; this.save(); })
            }.width('100%').height(56)
          }.width('100%').padding({ left: Space.md, right: Space.md })
          .backgroundColor(C('card', this.isDark)).borderRadius(Radius.card).margin({ top: Space.md })
        }.width('100%').padding(Space.md)
      }.width('100%').align(Alignment.TopStart).layoutWeight(1).scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor(C('bgCanvas', this.isDark))
  }

  private save(): void {
    this.cfg.saveAppConfig({
      topK: this.topK, threshold: this.threshold, chunkSize: this.chunkSize,
      overlap: this.overlap, citationVisible: this.citationVisible, retrievalDebug: this.retrievalDebug,
      contextWindow: this.contextWindow, summaryThreshold: this.summaryThreshold
    });
  }
}
