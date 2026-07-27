import { PageDTO, ElementDTO } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AppState } from '../store/AppState'
import { promptAction } from '@kit.ArkUI'

// ============================================================
// 接口与数据源
// ============================================================

interface IPagePanelDataSource {
  totalCount(): number
  getData(index: number): PageDTO
  getDataArray(): PageDTO[]
}

class PagePanelDataSource implements IPagePanelDataSource {
  private dataArray: PageDTO[] = []

  constructor(pages: PageDTO[]) {
    this.dataArray = pages
  }

  totalCount(): number {
    return this.dataArray.length
  }

  getData(index: number): PageDTO {
    return this.dataArray[index]
  }

  getDataArray(): PageDTO[] {
    return this.dataArray
  }

  setData(pages: PageDTO[]): void {
    this.dataArray = pages
  }

  moveData(from: number, to: number): void {
    if (from < 0 || from >= this.dataArray.length || to < 0 || to >= this.dataArray.length) {
      return
    }
    const item: PageDTO = this.dataArray.splice(from, 1)[0]
    this.dataArray.splice(to, 0, item)
  }
}

// ============================================================
// 缩略图项
// ============================================================

@Component
struct PagePanelItem {
  @Prop page: PageDTO
  @Prop pageIndex: number = 0
  @Prop isSelected: boolean = false
  @Prop isDragging: boolean = false
  @Prop isDropTarget: boolean = false
  @Prop thumbnailWidth: number = 80

  private onSelect: () => void = (): void => {}
  private onBeginDrag: () => void = (): void => {}

  @State thumbnailHeight: number = 113
  @State isThumbnailReady: boolean = false

  private thumbnailSettings: RenderingContextSettings = new RenderingContextSettings(true)
  private thumbnailContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.thumbnailSettings)

  aboutToAppear(): void {
    this.calcThumbnailHeight()
  }

  private calcThumbnailHeight(): void {
    const pageWidthMm: number = this.page.width || 210
    const pageHeightMm: number = this.page.height || 297
    const ratio: number = pageHeightMm / pageWidthMm
    this.thumbnailHeight = Math.round(this.thumbnailWidth * ratio)
  }

  private renderThumbnail(): void {
    if (!this.page || this.thumbnailWidth <= 0 || this.thumbnailHeight <= 0) {
      return
    }
    RenderUtil.renderPage(this.thumbnailContext, this.page, 1.0, 0, 0)
    this.isThumbnailReady = true
  }

  build() {
    Column() {
      Stack() {
        Canvas(this.thumbnailContext)
          .width(this.thumbnailWidth)
          .height(this.thumbnailHeight)
          .backgroundColor('#FFFFFF')
          .borderRadius(6)
          .onReady(() => {
            this.renderThumbnail()
          })
          .onAreaChange(() => {
            this.renderThumbnail()
          })
          .border({
            width: this.isDropTarget ? 3 : (this.isSelected ? 2 : 1),
            color: this.isDropTarget ? '#007AFF' : (this.isSelected ? '#E86F17' : '#E0E0E0'),
            radius: 6
          })
          .shadow({
            radius: this.isDropTarget ? 10 : (this.isDragging ? 12 : (this.isSelected ? 6 : 2)),
            color: this.isDropTarget ? '#99007AFF' : (this.isDragging ? '#66E86F17' : (this.isSelected ? '#33E86F17' : '#1A000000')),
            offsetY: this.isDragging ? 6 : 1
          })
          .scale({
            x: this.isDragging ? 1.08 : 1.0,
            y: this.isDragging ? 1.08 : 1.0
          })
          .transition(TransitionEffect.scale({ x: 0.95, y: 0.95 }).animation({ duration: 150 }))

        // 右上角复选框
        Circle({ width: 22, height: 22 })
          .fill(this.isSelected ? '#E86F17' : '#FFFFFF')
          .stroke(this.isSelected ? '#E86F17' : '#CCCCCC')
          .strokeWidth(2)
          .position({ right: 4, top: 4 })
          .onClick(() => {
            this.onSelect()
          })

        if (this.isSelected) {
          Text('✓')
            .fontSize(14)
            .fontColor('#FFFFFF')
            .position({ right: 7, top: 3 })
        }
      }
      .alignContent(Alignment.TopEnd)
      .onClick(() => {
        if (!this.isDragging) {
          this.onSelect()
        }
      })
      .gesture(
        LongPressGesture({ repeat: false, duration: 500 })
          .onAction(() => {
            this.onBeginDrag()
          })
      )

      Text(String(this.pageIndex + 1))
        .fontSize(12)
        .fontColor(this.isDropTarget ? '#007AFF' : (this.isSelected ? '#E86F17' : '#666666'))
        .fontWeight((this.isDropTarget || this.isSelected) ? FontWeight.Medium : FontWeight.Normal)
        .margin({ top: 6 })
        .textAlign(TextAlign.Center)
    }
    .width(this.thumbnailWidth + 12)
    .padding(6)
    .borderRadius(10)
    .backgroundColor(this.isDragging ? '#E6F4FF' : (this.isDropTarget ? '#E6F0FF' : (this.isSelected ? '#FFF7ED' : 'transparent')))
    .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
  }
}

// ============================================================
// 删除确认弹窗
// ============================================================

@Component
struct DeleteConfirmDialog {
  @Prop deleteCount: number = 0

  onConfirm: () => void = (): void => {}
  onCancel: () => void = (): void => {}

  build() {
    Column() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#00000066')
        .onClick(() => {
          this.onCancel()
        })

      Column() {
        Text('确认删除')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .margin({ bottom: 12 })

        Text('确定要删除选中的 ' + this.deleteCount + ' 页吗？此操作不可恢复。')
          .fontSize(15)
          .fontColor('#666666')
          .textAlign(TextAlign.Center)
          .margin({ bottom: 24 })

        Row({ space: 16 }) {
          Button('取消')
            .layoutWeight(1)
            .height(44)
            .fontSize(15)
            .backgroundColor('#F2F2F2')
            .fontColor('#555555')
            .borderRadius(10)
            .onClick(() => {
              this.onCancel()
            })

          Button('删除')
            .layoutWeight(1)
            .height(44)
            .fontSize(15)
            .backgroundColor('#FF3B30')
            .fontColor('#FFFFFF')
            .borderRadius(10)
            .onClick(() => {
              this.onConfirm()
            })
        }
        .width('100%')
      }
      .width('80%')
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .padding(24)
      .position({ left: '10%', top: '35%' })
    }
    .width('100%')
    .height('100%')
  }
}

// ============================================================
// 主组件：页面管理面板
// ============================================================

@Component
export struct PagePanel {
  @Prop pages: PageDTO[] = []
  @Prop currentPageIndex: number = 0

  onClose: () => void = (): void => {}
  onPagesChanged: (pages: PageDTO[]) => void = (): void => {}
  onJumpToPage: (pageIndex: number) => void = (): void => {}

  @State dataSource: PagePanelDataSource = new PagePanelDataSource([])
  @State displayPages: PageDTO[] = []
  @State selectedIndices: number[] = []
  @State isAllSelected: boolean = false
  @State isDeleteConfirmVisible: boolean = false

  // 拖拽状态
  @State isDragging: boolean = false
  @State dragSourceIndex: number = -1
  @State dragTargetIndex: number = -1
  @State dropTargetIndex: number = -1
  @State scrollOffsetY: number = 0

  private scrollController: Scroller = new Scroller()
  private itemHeight: number = 130
  private itemSpacing: number = 8
  private listPaddingTop: number = 8
  private listPaddingBottom: number = 16
  private thumbnailWidth: number = 80
  private headerOffset: number = 80  // 标题栏 + 提示文字的总高度

  aboutToAppear(): void {
    this.displayPages = [...this.pages]
    this.dataSource = new PagePanelDataSource(this.displayPages)
    this.selectedIndices = [this.currentPageIndex]
    this.updateAllSelectedState()
    this.calcItemHeight()
  }

  private calcItemHeight(): void {
    const firstPage: PageDTO = this.displayPages[0]
    if (firstPage) {
      const pageWidthMm: number = firstPage.width || 210
      const pageHeightMm: number = firstPage.height || 297
      const ratio: number = pageHeightMm / pageWidthMm
      const thumbH: number = Math.round(this.thumbnailWidth * ratio)
      this.itemHeight = thumbH + 12 + 6 + 8
    }
  }

  private updateAllSelectedState(): void {
    this.isAllSelected = this.selectedIndices.length === this.displayPages.length && this.displayPages.length > 0
  }

  private handleSelectPage(index: number): void {
    if (this.isDragging) {
      return
    }
    const pos: number = this.selectedIndices.indexOf(index)
    if (pos !== -1) {
      this.selectedIndices.splice(pos, 1)
    } else {
      this.selectedIndices.push(index)
    }
    this.updateAllSelectedState()
  }

  private handleSelectAll(): void {
    if (this.isDragging) {
      return
    }
    if (this.isAllSelected) {
      this.selectedIndices = []
    } else {
      this.selectedIndices = []
      for (let i = 0; i < this.displayPages.length; i++) {
        this.selectedIndices.push(i)
      }
    }
    this.updateAllSelectedState()
  }

  // ==================== 拖拽逻辑 ====================

  private handleDragStart(index: number): void {
    if (this.isDragging) {
      return
    }

    // ✅ 拖拽开始时重新计算高度，确保定位准确
    this.calcItemHeight()

    this.isDragging = true
    this.dragSourceIndex = index
    this.dragTargetIndex = index
    this.dropTargetIndex = index  // ✅ 蓝框初始显示在被拖拽的文件上
    this.selectedIndices = [index]
    this.updateAllSelectedState()
    console.info('[PagePanel] 拖拽开始，源页:', index, 'itemHeight:', this.itemHeight)
  }

  private handleTouchMove(event: TouchEvent): void {
    if (!this.isDragging || this.dragSourceIndex < 0) {
      return
    }

    const touchY: number = event.touches[0].y

    // ✅ 计算触摸点相对于内容顶部的偏移
    // 使用固定偏移量，避免 getRectById 不可用的问题
    const relativeY: number = touchY - this.headerOffset + this.scrollOffsetY - this.listPaddingTop
    const itemTotalHeight: number = this.itemHeight + this.itemSpacing
    let newIndex: number = Math.floor(relativeY / itemTotalHeight)
    newIndex = Math.max(0, Math.min(this.displayPages.length - 1, newIndex))

    if (newIndex !== this.dragTargetIndex) {
      this.dragTargetIndex = newIndex
      this.updateDropTarget()
    }
  }

  private updateDropTarget(): void {
    // ✅ 蓝框跟随目标位置，初始在被拖拽文件上
    // 当拖拽到其他位置时，蓝框移到目标位置
    this.dropTargetIndex = this.dragTargetIndex

    console.info('[PagePanel] 蓝框更新:', {
      dragSourceIndex: this.dragSourceIndex,
      dragTargetIndex: this.dragTargetIndex,
      dropTargetIndex: this.dropTargetIndex
    })
  }

  private handleTouchEnd(): void {
    if (!this.isDragging || this.dragSourceIndex < 0) {
      return
    }

    const from: number = this.dragSourceIndex
    const to: number = this.dragTargetIndex

    // ✅ 只有真正移动了才执行移动操作
    if (from !== to && to >= 0 && to < this.displayPages.length) {
      // 计算实际插入位置
      let insertPos: number = to
      if (to > from) {
        insertPos = to + 1
      }
      this.movePage(from, insertPos)
    } else {
      // 没有移动，重置状态
      this.resetDragState()
    }
  }

  private resetDragState(): void {
    this.isDragging = false
    this.dragSourceIndex = -1
    this.dragTargetIndex = -1
    this.dropTargetIndex = -1
  }

  private movePage(from: number, to: number): void {
    // from: 源索引, to: 插入位置
    const page: PageDTO = this.displayPages.splice(from, 1)[0]

    // 调整插入位置
    let insertPos: number = to
    if (to > from) {
      insertPos = to - 1
    }
    this.displayPages.splice(insertPos, 0, page)

    this.reindexPages()
    this.dataSource.moveData(from, insertPos)
    this.dataSource.setData(this.displayPages)

    // ✅ 页面变化后重新计算 itemHeight
    this.calcItemHeight()

    const newSelected: number = insertPos
    this.selectedIndices = [newSelected]
    this.updateAllSelectedState()

    this.resetDragState()
    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '页面已移动' })
    console.info('[PagePanel] 拖拽完成: 从', from, '到', insertPos, '新itemHeight:', this.itemHeight)
  }

  // ==================== 页面操作 ====================

  private sortIndicesDesc(): number[] {
    return [...this.selectedIndices].sort((a: number, b: number) => b - a)
  }

  private handleAddPage(): void {
    const insertIndex: number = this.selectedIndices.length > 0
      ? Math.min(...this.selectedIndices) + 1
      : this.currentPageIndex + 1

    const newPage: PageDTO = {
      pageIndex: insertIndex,
      width: 210,
      height: 297,
      elements: []
    }

    this.displayPages.splice(insertIndex, 0, newPage)
    this.reindexPages()
    this.dataSource.setData(this.displayPages)

    // ✅ 添加页面后重新计算高度
    this.calcItemHeight()

    this.selectedIndices = [insertIndex]
    this.updateAllSelectedState()

    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已添加新页面' })
    console.info('[PagePanel] 添加空白页在位置:', insertIndex)
  }

  private handleCopyPage(): void {
    if (this.selectedIndices.length === 0) {
      promptAction.showToast({ message: '请先选择要复制的页面' })
      return
    }

    const sortedIndices: number[] = this.sortIndicesDesc()
    let offset: number = 0

    for (const index of sortedIndices) {
      const sourcePage: PageDTO = this.displayPages[index]
      const copy: PageDTO = {
        pageIndex: index + 1 + offset,
        sourcePageIndex: index,
        width: sourcePage.width,
        height: sourcePage.height,
        elements: this.cloneElements(sourcePage.elements)
      }
      this.displayPages.splice(index + 1 + offset, 0, copy)
      offset++
    }

    this.reindexPages()
    this.dataSource.setData(this.displayPages)

    // ✅ 复制页面后重新计算高度
    this.calcItemHeight()

    const newSelected: number[] = []
    for (const index of this.selectedIndices) {
      newSelected.push(index + 1)
    }
    this.selectedIndices = newSelected
    this.updateAllSelectedState()

    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已复制 ' + sortedIndices.length + ' 页' })
    console.info('[PagePanel] 复制页面:', sortedIndices)
  }

  private cloneElements(elements: ElementDTO[]): ElementDTO[] {
    return elements.map((el: ElementDTO): ElementDTO => {
      return AppState.cloneElement(el, el.id + '_copy_' + Date.now())
    })
  }

  private handleDeletePages(): void {
    if (this.selectedIndices.length === 0) {
      promptAction.showToast({ message: '请先选择要删除的页面' })
      return
    }
    this.isDeleteConfirmVisible = true
  }

  private confirmDelete(): void {
    const sortedIndices: number[] = this.sortIndicesDesc()
    for (const index of sortedIndices) {
      this.displayPages.splice(index, 1)
    }

    if (this.displayPages.length === 0) {
      const emptyPage: PageDTO = {
        pageIndex: 0,
        width: 210,
        height: 297,
        elements: []
      }
      this.displayPages.push(emptyPage)
    }

    this.reindexPages()
    this.dataSource.setData(this.displayPages)
    this.selectedIndices = []
    this.updateAllSelectedState()
    this.isDeleteConfirmVisible = false

    // ✅ 删除页面后重新计算高度
    this.calcItemHeight()

    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已删除 ' + sortedIndices.length + ' 页' })
    console.info('[PagePanel] 删除页面:', sortedIndices)
  }

  private reindexPages(): void {
    for (let i = 0; i < this.displayPages.length; i++) {
      this.displayPages[i].pageIndex = i
    }
  }

  // ==================== 构建 UI ====================

  build() {
    Column() {
      Row() {
        Button() {
          Image($r('app.media.ic_close'))
            .width(22)
            .height(22)
            .fillColor('#333333')
        }
        .width(36)
        .height(36)
        .borderRadius(18)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.onClose()
        })

        Text(this.selectedIndices.length > 0
          ? '已选' + this.selectedIndices.length + '页'
          : '页面')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        Button(this.isAllSelected ? '取消全选' : '全选')
          .fontSize(14)
          .height(32)
          .backgroundColor(Color.Transparent)
          .fontColor('#E86F17')
          .onClick(() => {
            this.handleSelectAll()
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 16, bottom: 8 })

      Text('长按页面可拖拽调整顺序')
        .fontSize(12)
        .fontColor('#999999')
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ bottom: 4 })

      Stack() {
        Scroll(this.scrollController) {
          Column() {
            ForEach(this.displayPages, (page: PageDTO, index: number) => {
              PagePanelItem({
                page: page,
                pageIndex: index,
                isSelected: this.selectedIndices.indexOf(index) !== -1,
                isDragging: this.isDragging && index === this.dragSourceIndex,
                isDropTarget: this.isDragging && index === this.dropTargetIndex,
                onSelect: () => {
                  this.handleSelectPage(index)
                },
                onBeginDrag: () => {
                  this.handleDragStart(index)
                }
              })
                .width('100%')
                .margin({ bottom: this.itemSpacing })
                .onTouch((event: TouchEvent) => {
                  if (event.type === TouchType.Move) {
                    this.handleTouchMove(event)
                  } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                    this.handleTouchEnd()
                  }
                  return this.isDragging
                })
            }, (page: PageDTO, index: number) => 'page_item_' + page.pageIndex)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: this.listPaddingTop, bottom: this.listPaddingBottom })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Auto)
        .onScroll((offset: number) => {
          this.scrollOffsetY = offset
          if (this.isDragging) {
            this.updateDropTarget()
          }
        })
        .id('scroll_container')
      }
      .width('100%')
      .layoutWeight(1)

      Row({ space: 12 }) {
        Button() {
          Column() {
            Image($r('app.media.ic_add_page'))
              .width(22)
              .height(22)
              .fillColor('#E86F17')
            Text('添加页')
              .fontSize(11)
              .fontColor('#666666')
              .margin({ top: 3 })
          }
        }
        .layoutWeight(1)
        .height(56)
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .border({ width: 1, color: '#E8E8E8' })
        .onClick(() => {
          this.handleAddPage()
        })

        Button() {
          Column() {
            Image($r('app.media.ic_copy_page'))
              .width(22)
              .height(22)
              .fillColor(this.selectedIndices.length > 0 ? '#E86F17' : '#CCCCCC')
            Text('复制页')
              .fontSize(11)
              .fontColor(this.selectedIndices.length > 0 ? '#666666' : '#CCCCCC')
              .margin({ top: 3 })
          }
        }
        .layoutWeight(1)
        .height(56)
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .border({ width: 1, color: this.selectedIndices.length > 0 ? '#E8E8E8' : '#F0F0F0' })
        .enabled(this.selectedIndices.length > 0)
        .onClick(() => {
          this.handleCopyPage()
        })

        Button() {
          Column() {
            Image($r('app.media.ic_delete_page'))
              .width(22)
              .height(22)
              .fillColor(this.selectedIndices.length > 0 ? '#FF3B30' : '#CCCCCC')
            Text('删除页')
              .fontSize(11)
              .fontColor(this.selectedIndices.length > 0 ? '#FF3B30' : '#CCCCCC')
              .margin({ top: 3 })
          }
        }
        .layoutWeight(1)
        .height(56)
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .border({ width: 1, color: this.selectedIndices.length > 0 ? '#FFE5E5' : '#F0F0F0' })
        .enabled(this.selectedIndices.length > 0)
        .onClick(() => {
          this.handleDeletePages()
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 24 })
      .backgroundColor('#FFFFFF')

      if (this.isDeleteConfirmVisible) {
        DeleteConfirmDialog({
          deleteCount: this.selectedIndices.length,
          onConfirm: () => {
            this.confirmDelete()
          },
          onCancel: () => {
            this.isDeleteConfirmVisible = false
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
    .transition(TransitionEffect.OPACITY.animation({ duration: 250 }))
  }
}