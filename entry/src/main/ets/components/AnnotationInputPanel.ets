@Component
export struct AnnotationInputPanel {
  @Prop title: string = '批注内容'
  @Prop placeholder: string = '请输入内容'
  @Prop submitLabel: string = '确定创建'

  onCancel: () => void = (): void => {}
  onSubmit: (value: string) => void = (value: string): void => {}

  @State private value: string = ''

  build() {
    Column({ space: 14 }) {
      Row() {
        Text(this.title)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
        Button('取消')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .onClick(() => this.onCancel())
      }
      .width('100%')

      TextInput({ placeholder: this.placeholder, text: this.value })
        .height(44)
        .backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#DDDDDD' })
        .borderRadius(8)
        .onChange((value: string) => this.value = value)

      Button(this.submitLabel)
        .width('100%')
        .height(42)
        .backgroundColor(this.value.trim().length > 0 ? '#E86F17' : '#CCCCCC')
        .fontColor('#FFFFFF')
        .enabled(this.value.trim().length > 0)
        .onClick(() => this.onSubmit(this.value.trim()))
    }
    .width('88%')
    .padding(18)
    .backgroundColor('#FAFAFA')
    .borderRadius(16)
    .shadow({ radius: 16, color: '#33000000' })
  }
}
