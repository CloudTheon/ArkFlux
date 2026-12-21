import { C, FontSize, Radius, Space, modeMeta } from '../../common/DesignTokens';
import { AgentRun } from '../../model/Entities';
import { scrimTransition, sheetTransition } from '../../common/Motion';

@Component
export struct AgentPanel {
  @StorageLink('app.isDark') isDark: boolean = false;
  // 由父组件传入的数据必须用 @Prop，普通成员变化时不会触发本组件 UI 刷新，
  // 会导致"查看执行过程"点开后始终显示空。
  @Prop runs: AgentRun[] = [];
  @Prop mode: string = 'multi';
  onClose: () => void = () => {};
  @Prop visible: boolean = false;

  private roleName(role: string): string {
    const map: Map<string, string> = new Map();
    map.set('planner', '规划 Planner');
    map.set('retriever', '检索 Retriever');
    map.set('generator', '生成 Generator');
    map.set('verifier', '校验 Verifier');
    map.set('formatter', '整理 Organizer');
    return map.get(role) ?? role;
  }

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#6609111E')
        .transition(scrimTransition())
        .onClick(() => this.onClose())

      Column() {
        Row() {
          Column() {
            Text('执行过程').fontSize(FontSize.titleSm).fontWeight(FontWeight.Bold)
              .fontColor(C('t1', this.isDark))
            Text(`${modeMeta(this.mode).label} · 总计 ${this.totalTime()}ms`)
              .fontSize(FontSize.caption).fontColor(C('t3', this.isDark)).margin({ top: 2 })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text('收起').fontSize(FontSize.small).fontColor(C('accent', this.isDark)).onClick(() => this.onClose())
        }.width('100%').margin({ bottom: Space.md })

        Scroll() {
          Column() {
            ForEach(this.runs, (run: AgentRun) => {
              Row() {
                Circle().width(8).height(8).fill(C('ok', this.isDark)).margin({ right: Space.sm })
                Column() {
                  Row() {
                    Text(this.roleName(run.agentRole))
                      .fontSize(FontSize.body).fontWeight(FontWeight.Bold).fontColor(C('t1', this.isDark))
                      .layoutWeight(1)
                    if (run.retryCount > 0) {
                      Text(`回退 ${run.retryCount} 次`).fontSize(FontSize.caption)
                        .fontColor(C('warn', this.isDark)).backgroundColor(C('warnSoft', this.isDark))
                        .borderRadius(Radius.tag).padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    }
                    Text(`${run.durationMs}ms`).fontSize(FontSize.caption).fontColor(C('t3', this.isDark))
                      .margin({ left: Space.xs })
                  }.width('100%')
                  if (run.output.length > 0) {
                    Text(run.output).fontSize(FontSize.small).fontColor(C('t2', this.isDark))
                      .lineHeight(18).maxLines(12).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .margin({ top: 4 })
                  }
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.width('100%').padding({ top: Space.sm, bottom: Space.sm })
            })
            if (this.runs.length === 0) {
              Text('本轮暂无执行记录').fontSize(FontSize.small).fontColor(C('t3', this.isDark))
                .width('100%').textAlign(TextAlign.Center).padding(Space.lg)
            }
          }.width('100%')
        }.width('100%').align(Alignment.TopStart).layoutWeight(1)
      }
      .width('100%')
      .height('82%')
      .padding({ left: Space.md, right: Space.md, top: Space.md, bottom: Space.lg })
      .backgroundColor(C('card', this.isDark))
      .borderRadius({ topLeft: Radius.sheet, topRight: Radius.sheet })
      .transition(sheetTransition(80))
    }
    .width('100%').height('100%')
    }
  }

  private totalTime(): number {
    let t = 0;
    for (const r of this.runs) {
      t += r.durationMs;
    }
    return t;
  }
}
