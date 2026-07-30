import { AnnotationDTO, AnnotationReplyDTO } from '../model/OfdTypes'
import { AnnotationUiOptions } from '../model/AnnotationUiTypes'

/** 手机端右侧批注抽屉，网络操作由外部通过回调交给 AnnotationManager。 */
@Component
export struct AnnotationPanel {
  @Prop annotations: AnnotationDTO[] = []
  @Prop replies: AnnotationReplyDTO[] = []
  @Prop currentPageIndex: number = 0
  @Prop isLoading: boolean = false
  @Prop errorMessage: string = ''

  onClose: () => void = (): void => {}
  onLocate: (pageIndex: number, annotationId: string) => void =
    (pageIndex: number, annotationId: string): void => {}
  onSelect: (annotation: AnnotationDTO) => void = (annotation: AnnotationDTO): void => {}
  onToggleHidden: (annotation: AnnotationDTO, hidden: boolean) => void =
    (annotation: AnnotationDTO, hidden: boolean): void => {}
  onDelete: (annotation: AnnotationDTO) => void = (annotation: AnnotationDTO): void => {}
  onOpenReplies: (annotation: AnnotationDTO) => void = (annotation: AnnotationDTO): void => {}

  @State private currentPageOnly: boolean = true
  @State private showHidden: boolean = false
  @State private selectedId: string = ''

  private visibleAnnotations(): AnnotationDTO[] {
    return this.annotations.filter((annotation: AnnotationDTO) => {
      if (this.currentPageOnly && annotation.pageIndex !== this.currentPageIndex) {
        return false
      }
      return this.showHidden || annotation.hidden !== true
    })
  }

  private replyCount(annotationId: string | undefined): number {
    if (annotationId === undefined) {
      return 0
    }
    return this.replies.filter((reply: AnnotationReplyDTO) =>
      reply.annotationId === annotationId).length
  }

  private contentSummary(annotation: AnnotationDTO): string {
    if (typeof annotation.content === 'string' && annotation.content.trim().length > 0) {
      return annotation.content
    }
    return '位于第 ' + String(annotation.pageIndex + 1) + ' 页'
  }

  build() {
    Column() {
      Row() {
        Text('批注列表')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Text(String(this.visibleAnnotations().length) + ' 条')
          .fontSize(13)
          .fontColor('#888888')
          .margin({ right: 12 })

        Button('关闭')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 16, right: 12, top: 14, bottom: 10 })

      Row({ space: 8 }) {
        Button('当前页')
          .fontSize(13)
          .height(32)
          .fontColor(this.currentPageOnly ? '#FFFFFF' : '#555555')
          .backgroundColor(this.currentPageOnly ? '#E86F17' : '#F2F2F2')
          .onClick(() => this.currentPageOnly = true)

        Button('全部')
          .fontSize(13)
          .height(32)
          .fontColor(!this.currentPageOnly ? '#FFFFFF' : '#555555')
          .backgroundColor(!this.currentPageOnly ? '#E86F17' : '#F2F2F2')
          .onClick(() => this.currentPageOnly = false)

        Blank()

        Text('含隐藏')
          .fontSize(12)
          .fontColor('#777777')

        Toggle({ type: ToggleType.Switch, isOn: this.showHidden })
          .selectedColor('#E86F17')
          .onChange((isOn: boolean) => this.showHidden = isOn)
      }
      .width('100%')
      .padding({ left: 16, right: 12, bottom: 10 })

      Divider()
        .color('#EEEEEE')

      if (this.isLoading) {
        Column({ space: 12 }) {
          LoadingProgress()
            .width(36)
            .height(36)
            .color('#E86F17')
          Text('正在加载批注…')
            .fontSize(14)
            .fontColor('#888888')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.errorMessage.length > 0) {
        Column({ space: 10 }) {
          Text('批注加载失败')
            .fontSize(17)
            .fontColor('#D93025')
          Text(this.errorMessage)
            .fontSize(13)
            .fontColor('#888888')
            .textAlign(TextAlign.Center)
            .maxLines(3)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 24, right: 24 })
        .justifyContent(FlexAlign.Center)
      } else if (this.visibleAnnotations().length === 0) {
        Column({ space: 10 }) {
          Text('暂无批注')
            .fontSize(17)
            .fontColor('#999999')
          Text(this.currentPageOnly ? '当前页面还没有批注' : '文档中还没有批注')
            .fontSize(13)
            .fontColor('#BBBBBB')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.visibleAnnotations(), (annotation: AnnotationDTO) => {
            ListItem() {
              Column({ space: 8 }) {
                Row() {
                  Text(AnnotationUiOptions.typeLabel(annotation.type))
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#E86F17')

                  Text('第 ' + String(annotation.pageIndex + 1) + ' 页')
                    .fontSize(12)
                    .fontColor('#888888')
                    .margin({ left: 8 })

                  Blank()

                  if (annotation.hidden === true) {
                    Text('已隐藏')
                      .fontSize(11)
                      .fontColor('#999999')
                  }
                }
                .width('100%')

                Text(this.contentSummary(annotation))
                  .fontSize(13)
                  .fontColor('#444444')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                Row({ space: 8 }) {
                  Button('定位')
                    .fontSize(12)
                    .height(30)
                    .onClick(() => this.onLocate(annotation.pageIndex, annotation.id || ''))

                  Button(annotation.hidden === true ? '显示' : '隐藏')
                    .fontSize(12)
                    .height(30)
                    .backgroundColor('#F1F1F1')
                    .fontColor('#555555')
                    .onClick(() => this.onToggleHidden(annotation, annotation.hidden !== true))

                  Button('回复 ' + String(this.replyCount(annotation.id)))
                    .fontSize(12)
                    .height(30)
                    .backgroundColor('#F1F1F1')
                    .fontColor('#555555')
                    .onClick(() => this.onOpenReplies(annotation))

                  Blank()

                  Button('删除')
                    .fontSize(12)
                    .height(30)
                    .backgroundColor('#FFF0F0')
                    .fontColor('#D93025')
                    .onClick(() => this.onDelete(annotation))
                }
                .width('100%')
              }
              .width('100%')
              .padding(12)
              .backgroundColor(this.selectedId === (annotation.id || '') ? '#FFF6EF' : '#FFFFFF')
              .border({ width: 1, color: '#EEEEEE' })
              .borderRadius(10)
              .onClick(() => {
                this.selectedId = annotation.id || ''
                this.onSelect(annotation)
              })
            }
          }, (annotation: AnnotationDTO) => annotation.id ||
            annotation.type + '-' + String(annotation.pageIndex) + '-' + String(annotation.x))
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 12 })
      }
    }
    .width('88%')
    .height('100%')
    .backgroundColor('#FAFAFA')
    .shadow({ radius: 16, color: '#33000000', offsetX: -3 })
  }
}
