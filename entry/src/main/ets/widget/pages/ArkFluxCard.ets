/**
 * ArkFlux 元服务卡片（E18）
 * 支持 2*2 与 2*4（横向 4*2）两种规格；
 * 点击整卡或发送键通过 postCardAction 唤起应用并进入最近会话。
 */
@Entry
@Component
struct ArkFluxCard {
  @LocalStorageProp('question') question: string = '';
  @LocalStorageProp('answer') answer: string = '';
  @LocalStorageProp('hasContent') hasContent: boolean = false;
  @LocalStorageProp('dimension') dimension: string = '2*2';

  private openApp(): void {
    postCardAction(this, {
      'action': 'startAbility',
      'abilityName': 'EntryAbility'
    });
  }

  build() {
    Column() {
      Row() {
        Text('Ark')
          .fontSize(14)
          .fontWeight(FontWeight.Bolder)
          .fontColor('#FFFFFFFF');
        Text('Flux')
          .fontSize(14)
          .fontWeight(FontWeight.Bolder)
          .fontColor('#FF85B7EB');
        Blank();
        if (this.dimension === '2*4') {
          Text('最近问答')
            .fontSize(11)
            .fontColor('#FF85B7EB');
        }
      }
      .width('100%')

      if (this.hasContent) {
        Text(this.question)
          .fontSize(this.dimension === '2*4' ? 13 : 12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFFFF')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .margin({ top: 10 })

        if (this.dimension === '2*4') {
          Text(this.answer)
            .fontSize(11)
            .fontColor('#FFC8DFF6')
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: 6 })
        }

        Text(this.dimension === '2*4' ? '继续追问…' : '点击继续提问')
          .fontSize(11)
          .fontColor('#FF85B7EB')
          .margin({ top: 8 })
      } else {
        Text('暂无最近问答，点击开始提问')
          .fontSize(12)
          .fontColor('#FFC8DFF6')
          .margin({ top: 12 })
      }
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .backgroundColor('#FF10233E')
    .borderRadius(18)
    .onClick(() => this.openApp())
  }
}
