import { promptAction } from '@kit.ArkUI'

@CustomDialog
export struct PageJumpDialog {
  controller: CustomDialogController
  pageCount: number = 0
  currentPage: number = 0

  private onConfirm: (pageIndex: number) => void = (): void => {}
  private onCancel: () => void = (): void => {}

  @State inputValue: string = ''

  build() {
    Column({ space: 16 }) {
      Text('跳转到')
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor('#333333')

      Text('当前第 ' + (this.currentPage + 1) + ' 页，共 ' + this.pageCount + ' 页')
        .fontSize(14)
        .fontColor('#999999')

      Row({ space: 8 }) {
        TextInput({ placeholder: '请输入页码', text: this.inputValue })
          .type(InputType.Number)
          .maxLength(4)
          .width(160)
          .height(44)
          .fontSize(16)
          .fontColor('#333333')
          .backgroundColor('#F5F5F5')
          .borderRadius(8)
          .padding({ left: 12, right: 12 })
          .onChange((value: string) => {
            this.inputValue = value.replace(/[^0-9]/g, '')
          })
          .onFocus(() => {
            this.inputValue = ''
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      Text('请输入 1-' + this.pageCount + ' 之间的页码')
        .fontSize(12)
        .fontColor('#CCCCCC')

      Row({ space: 12 }) {
        Button('取消')
          .width(100)
          .height(40)
          .fontSize(16)
          .fontColor('#999999')
          .backgroundColor('#F5F5F5')
          .borderRadius(8)
          .onClick(() => {
            this.onCancel()
            this.controller.close()
          })

        Button('跳转')
          .width(100)
          .height(40)
          .fontSize(16)
          .fontColor('#FFFFFF')
          .backgroundColor('#E86F17')
          .borderRadius(8)
          .onClick(() => {
            const pageNum = parseInt(this.inputValue, 10)
            if (pageNum >= 1 && pageNum <= this.pageCount) {
              this.onConfirm(pageNum - 1)
              this.controller.close()
            } else {
              promptAction.showToast({
                message: '请输入有效页码'
              })
            }
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width(280)
    .padding({ top: 24, right: 24, bottom: 24, left: 24 })
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
  }
}
