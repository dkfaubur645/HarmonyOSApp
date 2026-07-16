// pages/EditorPage.ets

import { AppState } from '../store/AppState'
import router from '@ohos.router'

@Entry
@Component
struct EditorPage {
  // ===== 状态 =====
  private state: AppState = AppState.getInstance()
  @State currentPageIndex: number = 0
  @State pageCount: number = 0
  @State title: string = '未命名'

  // ===== 生命周期 =====
  aboutToAppear(): void {
    // 从 AppState 获取数据
    this.title = this.state.title
    this.pageCount = this.state.pages.length
    this.currentPageIndex = this.state.currentPageIndex
    console.info('[EditorPage] 进入编辑器，文档: ' + this.title + ', 页数: ' + this.pageCount)
  }

  // ===== 翻页方法 =====
  goToPreviousPage(): void {
    if (this.currentPageIndex > 0) {
      this.currentPageIndex--
      this.state.goToPage(this.currentPageIndex)
      console.info('[EditorPage] 跳转到第 ' + (this.currentPageIndex + 1) + ' 页')
    }
  }

  goToNextPage(): void {
    if (this.currentPageIndex < this.pageCount - 1) {
      this.currentPageIndex++
      this.state.goToPage(this.currentPageIndex)
      console.info('[EditorPage] 跳转到第 ' + (this.currentPageIndex + 1) + ' 页')
    }
  }

  // ===== 返回首页 =====
  goBack(): void {
    router.back()
  }

  // ===== 构建 =====
  build() {
    Column() {
      // ----- 顶部标题栏 -----
      Row() {
        Button('← 返回')
          .fontSize(14)
          .backgroundColor('#007AFF')
          .height(36)
          .onClick(() => {
            this.goBack()
          })

        Text(this.title)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        Text('📄 ' + this.pageCount + '页')
          .fontSize(14)
          .fontColor('#666666')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor('#F8F8F8')

      // ----- 页面显示区域（B 角在这里添加 Canvas） -----
      Column() {
        // 页面信息
        Text('📖 第 ' + (this.currentPageIndex + 1) + ' / ' + this.pageCount + ' 页')
          .fontSize(16)
          .fontColor('#333333')
          .margin({ bottom: 12 })

        // ✅ B 角在此处添加 Canvas 渲染组件
        // 示例：<Canvas id="pageCanvas" ...></Canvas>
        // 或者用占位组件，等 B 角替换
        Column() {
          Text('🖼️ 页面渲染区域')
            .fontSize(20)
            .fontColor('#999999')
          Text('(等待 B 角实现 Canvas 渲染)')
            .fontSize(14)
            .fontColor('#BBBBBB')
        }
        .width('100%')
        .height(500)
        .backgroundColor('#F0F0F0')
        .borderRadius(8)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        // 当前页信息
        Text('📍 pageIndex: ' + this.currentPageIndex + ' (0基)')
          .fontSize(12)
          .fontColor('#999999')
          .margin({ top: 8 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding(16)
      .justifyContent(FlexAlign.Start)

      // ----- 底部翻页栏 -----
      Row() {
        Button('⬅ 上一页')
          .fontSize(16)
          .height(44)
          .width('40%')
          .enabled(this.currentPageIndex > 0)
          .backgroundColor(this.currentPageIndex > 0 ? '#007AFF' : '#CCCCCC')
          .onClick(() => {
            this.goToPreviousPage()
          })

        Text(this.currentPageIndex + 1 + ' / ' + this.pageCount)
          .fontSize(16)
          .fontColor('#333333')
          .width('20%')
          .textAlign(TextAlign.Center)

        Button('下一页 ➡')
          .fontSize(16)
          .height(44)
          .width('40%')
          .enabled(this.currentPageIndex < this.pageCount - 1)
          .backgroundColor(this.currentPageIndex < this.pageCount - 1 ? '#007AFF' : '#CCCCCC')
          .onClick(() => {
            this.goToNextPage()
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor('#F8F8F8')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}