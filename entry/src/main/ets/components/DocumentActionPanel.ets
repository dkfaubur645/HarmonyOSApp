export class DocumentAction {
  static readonly TO_PDF: string = 'TO_PDF'
  static readonly TO_WORD: string = 'TO_WORD'
  static readonly TO_PPT: string = 'TO_PPT'
  static readonly TO_HTML: string = 'TO_HTML'
  static readonly TO_TEXT: string = 'TO_TEXT'
  static readonly MERGE_OFD: string = 'MERGE_OFD'
  static readonly MERGE_PDF: string = 'MERGE_PDF'
  static readonly SPLIT_OFD: string = 'SPLIT_OFD'
  static readonly PAGE_COUNT: string = 'PAGE_COUNT'
  static readonly EXTRACT_PDF: string = 'EXTRACT_PDF'
  static readonly VERIFY: string = 'VERIFY'
  static readonly SIGN: string = 'SIGN'
  static readonly WATERMARK: string = 'WATERMARK'
}

@Component
export struct DocumentActionPanel {
  onClose: () => void = (): void => {}
  onAction: (action: string) => void = (action: string): void => {}

  @Builder
  private actionButton(label: string, action: string) {
    Button(label)
      .fontSize(14)
      .height(40)
      .width('48%')
      .backgroundColor('#F3F3F3')
      .fontColor('#333333')
      .onClick(() => this.onAction(action))
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Text('文档工具')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
        Button('关闭')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .onClick(() => this.onClose())
      }
      .width('100%')

      Text('格式转换')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#E86F17')
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.actionButton('转 PDF', DocumentAction.TO_PDF)
        this.actionButton('转 Word', DocumentAction.TO_WORD)
        this.actionButton('转 PPT', DocumentAction.TO_PPT)
        this.actionButton('转 HTML', DocumentAction.TO_HTML)
        this.actionButton('转 Text', DocumentAction.TO_TEXT)
      }
      .width('100%')

      Divider().color('#EEEEEE')
      Text('文档处理')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#E86F17')
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.actionButton('合并 OFD', DocumentAction.MERGE_OFD)
        this.actionButton('合并 PDF', DocumentAction.MERGE_PDF)
        this.actionButton('拆分当前 OFD', DocumentAction.SPLIT_OFD)
        this.actionButton('查看页数', DocumentAction.PAGE_COUNT)
        this.actionButton('提取 PDF 页面', DocumentAction.EXTRACT_PDF)
      }
      .width('100%')

      Divider().color('#EEEEEE')
      Text('保护与水印')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#E86F17')
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.actionButton('验签', DocumentAction.VERIFY)
        this.actionButton('签章', DocumentAction.SIGN)
        this.actionButton('添加水印', DocumentAction.WATERMARK)
      }
      .width('100%')
      Blank()
    }
    .width('88%')
    .height('100%')
    .padding(16)
    .backgroundColor('#FAFAFA')
    .shadow({ radius: 16, color: '#33000000', offsetX: -3 })
  }
}
