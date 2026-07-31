import { AnnotationReplyDTO } from '../model/OfdTypes'

@Component
export struct AnnotationReplyPanel {
  @Prop annotationId: string = ''
  @Prop replies: AnnotationReplyDTO[] = []
  @Prop isLoading: boolean = false

  onClose: () => void = (): void => {}
  onBack: () => void = (): void => {}
  onSubmit: (replyId: string, content: string) => void =
    (replyId: string, content: string): void => {}
  onDelete: (reply: AnnotationReplyDTO) => void =
    (reply: AnnotationReplyDTO): void => {}

  @State private draft: string = ''
  @State private editingReplyId: string = ''

  private annotationReplies(): AnnotationReplyDTO[] {
    return this.replies.filter((reply: AnnotationReplyDTO) =>
      reply.annotationId === this.annotationId)
  }

  private beginEdit(reply: AnnotationReplyDTO): void {
    this.editingReplyId = reply.id || ''
    this.draft = reply.content
  }

  private cancelEdit(): void {
    this.editingReplyId = ''
    this.draft = ''
  }

  private submit(): void {
    const content: string = this.draft.trim()
    if (content.length === 0) {
      return
    }
    this.onSubmit(this.editingReplyId, content)
    this.cancelEdit()
  }

  build() {
    Column() {
      Row() {
        Button('← 返回')
          .type(ButtonType.Normal)
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .borderRadius(8)
          .onClick(() => this.onBack())

        Text(String(this.annotationReplies().length) + ' 条')
          .fontSize(13)
          .fontColor('#888888')
          .margin({ left: 12, right: 12 })

        Text('批注回复')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Button('关闭')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .borderRadius(8)
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 16, right: 12, top: 14, bottom: 10 })

      Divider().color('#EEEEEE')

      if (this.isLoading) {
        Column({ space: 10 }) {
          LoadingProgress()
            .width(34)
            .height(34)
            .color('#E86F17')
          Text('正在加载回复…')
            .fontSize(14)
            .fontColor('#888888')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.annotationReplies().length === 0) {
        Column({ space: 8 }) {
          Text('暂无回复')
            .fontSize(17)
            .fontColor('#999999')
          Text('可以在下方输入第一条回复')
            .fontSize(13)
            .fontColor('#BBBBBB')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.annotationReplies(), (reply: AnnotationReplyDTO) => {
            ListItem() {
              Column({ space: 8 }) {
                Row() {
                  Text(reply.author || '用户')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#E86F17')
                  Blank()
                  Button('编辑')
                    .fontSize(12)
                    .height(28)
                    .backgroundColor('#F1F1F1')
                    .fontColor('#555555')
                    .onClick(() => this.beginEdit(reply))
                  Button('删除')
                    .fontSize(12)
                    .height(28)
                    .backgroundColor('#FFF0F0')
                    .fontColor('#D93025')
                    .margin({ left: 6 })
                    .onClick(() => this.onDelete(reply))
                }
                .width('100%')

                Text(reply.content)
                  .fontSize(14)
                  .fontColor('#333333')
                  .width('100%')
              }
              .width('100%')
              .padding(12)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#EEEEEE' })
              .borderRadius(10)
            }
          }, (reply: AnnotationReplyDTO) => reply.id || reply.content)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      }

      Column({ space: 8 }) {
        TextInput({
          placeholder: this.editingReplyId.length > 0 ? '修改回复内容' : '输入回复内容',
          text: this.draft
        })
          .height(42)
          .backgroundColor('#FFFFFF')
          .border({ width: 1, color: '#DDDDDD' })
          .borderRadius(8)
          .onChange((value: string) => this.draft = value)

        Row({ space: 8 }) {
          if (this.editingReplyId.length > 0) {
            Button('取消编辑')
              .fontSize(13)
              .height(36)
              .backgroundColor('#F1F1F1')
              .fontColor('#555555')
              .onClick(() => this.cancelEdit())
          }
          Button(this.editingReplyId.length > 0 ? '保存修改' : '发送回复')
            .fontSize(13)
            .height(36)
            .layoutWeight(1)
            .backgroundColor(this.draft.trim().length > 0 ? '#E86F17' : '#CCCCCC')
            .fontColor('#FFFFFF')
            .enabled(this.draft.trim().length > 0)
            .onClick(() => this.submit())
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 16 })
      .backgroundColor('#FAFAFA')
    }
    .width('88%')
    .height('100%')
    .backgroundColor('#FAFAFA')
    .shadow({ radius: 16, color: '#33000000', offsetX: -3 })
  }
}
