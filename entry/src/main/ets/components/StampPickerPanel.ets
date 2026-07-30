import { StampCatalog, StampTemplate } from '../model/StampTypes'

@Component
export struct StampPickerPanel {
  selectedStampId: string = ''
  onSelect: (stamp: StampTemplate) => void = (_stamp: StampTemplate): void => {}
  onCancel: () => void = (): void => {}

  @Builder
  private stampGrid(items: StampTemplate[]) {
    Grid() {
      ForEach(items, (item: StampTemplate) => {
        GridItem() {
          Button(item.label)
            .width('100%')
            .height(44)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(item.color)
            .borderRadius(5)
            .border({
              width: this.selectedStampId === item.id ? 3 : 1,
              color: this.selectedStampId === item.id ? '#FFB300' : '#D9D9D9'
            })
            .onClick(() => {
              this.onSelect(item)
            })
        }
      }, (item: StampTemplate) => item.id)
    }
    .columnsTemplate('1fr 1fr')
    .columnsGap(10)
    .rowsGap(10)
    .width('100%')
  }

  build() {
    Column({ space: 14 }) {
      Row() {
        Text('图章')
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Button('关闭')
          .height(34)
          .fontSize(13)
          .fontColor('#555555')
          .backgroundColor('#F2F2F2')
          .onClick(() => {
            this.onCancel()
          })
      }
      .width('100%')

      Scroll() {
        Column({ space: 12 }) {
          Text('在此签名')
            .width('100%')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#444444')

          this.stampGrid(StampCatalog.SIGNING)

          Text('标准图章')
            .width('100%')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor('#444444')
            .margin({ top: 8 })

          this.stampGrid(StampCatalog.STANDARD)

          Text('选择图章后，在页面上点击或拖动即可放置。')
            .width('100%')
            .fontSize(13)
            .fontColor('#888888')
            .margin({ top: 6, bottom: 4 })
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
    .width('92%')
    .height('76%')
    .padding(18)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
    .shadow({ radius: 18, color: '#33000000', offsetY: 5 })
  }
}
