import { AnnotationType as OfdAnnotationType } from '../model/OfdTypes'
import { AnnotationToolConfig, AnnotationToolItem, AnnotationUiOptions } from '../model/AnnotationUiTypes'

/** 画布下方的批注配置工具栏，由 B 通过 onConfigChange 接收当前配置。 */
@Component
export struct AnnotationToolbar {
  initialConfig: AnnotationToolConfig = new AnnotationToolConfig()
  @State private currentType: OfdAnnotationType = 'HIGHLIGHT'
  @State private currentColor: string = '#FFF59D'
  @State private currentLineWidth: number = 0.5
  @State private currentOpacity: number = 0.45

  onConfigChange: (config: AnnotationToolConfig) => void = (config: AnnotationToolConfig): void => {}
  onStampRequest: () => void = (): void => {}
  onClose: () => void = (): void => {}

  aboutToAppear(): void {
    const config: AnnotationToolConfig = this.initialConfig.copy()
    this.currentType = config.type
    this.currentColor = config.color
    this.currentLineWidth = config.lineWidth
    this.currentOpacity = config.opacity
  }

  private notifyConfigChange(): void {
    this.onConfigChange(new AnnotationToolConfig(
      this.currentType, this.currentColor, this.currentLineWidth, this.currentOpacity))
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Text('批注工具')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)

        Text(AnnotationUiOptions.typeLabel(this.currentType))
          .fontSize(13)
          .fontColor('#E86F17')
          .margin({ right: 12 })

        Button('收起')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .onClick(() => this.onClose())
      }
      .width('100%')

      Scroll() {
        Row({ space: 8 }) {
          ForEach(AnnotationUiOptions.toolItems(), (item: AnnotationToolItem) => {
            Button(item.label)
              .fontSize(13)
              .height(36)
              .fontColor(this.currentType === item.type ? '#FFFFFF' : '#444444')
              .backgroundColor(this.currentType === item.type ? '#E86F17' : '#F2F2F2')
              .borderRadius(18)
              .onClick(() => {
                this.currentType = item.type
                this.notifyConfigChange()
                if (item.type === 'STAMP') {
                  this.onStampRequest()
                }
              })
          }, (item: AnnotationToolItem) => item.type)
        }
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)

      Row({ space: 10 }) {
        Text('颜色')
          .fontSize(13)
          .fontColor('#666666')

        ForEach(AnnotationUiOptions.COLORS, (color: string) => {
          Button()
            .width(30)
            .height(30)
            .borderRadius(15)
            .backgroundColor(color)
            .border({
              width: this.currentColor === color ? 3 : 1,
              color: this.currentColor === color ? '#E86F17' : '#DDDDDD'
            })
            .onClick(() => {
              this.currentColor = color
              this.notifyConfigChange()
            })
        }, (color: string) => color)
      }
      .width('100%')

      Row({ space: 8 }) {
        Text('线宽')
          .fontSize(13)
          .fontColor('#666666')

        ForEach(AnnotationUiOptions.LINE_WIDTHS, (lineWidth: number) => {
          Button(String(lineWidth))
            .fontSize(12)
            .height(30)
            .fontColor(this.currentLineWidth === lineWidth ? '#FFFFFF' : '#444444')
            .backgroundColor(this.currentLineWidth === lineWidth ? '#E86F17' : '#F2F2F2')
            .onClick(() => {
              this.currentLineWidth = lineWidth
              this.notifyConfigChange()
            })
        }, (lineWidth: number) => String(lineWidth))
      }
      .width('100%')

      Row({ space: 10 }) {
        Text('透明度')
          .fontSize(13)
          .fontColor('#666666')

        Slider({ value: this.currentOpacity * 100, min: 25, max: 100, step: 25 })
          .layoutWeight(1)
          .selectedColor('#E86F17')
          .onChange((value: number) => {
            this.currentOpacity = value / 100
            this.notifyConfigChange()
          })

        Text(String(Math.round(this.currentOpacity * 100)) + '%')
          .fontSize(13)
          .width(42)
          .textAlign(TextAlign.End)
      }
      .width('100%')
    }
    .width('100%')
    .padding(14)
    .backgroundColor('#FFFFFF')
    .borderRadius({ topLeft: 16, topRight: 16 })
    .shadow({ radius: 12, color: '#22000000', offsetY: -2 })
  }
}
