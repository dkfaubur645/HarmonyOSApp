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
// 网格缩略图项
// ============================================================

@Component
struct PagePanelItem {
  @Prop page: PageDTO
  @Prop pageIndex: number = 0
  @Prop isSelected: boolean = false
  @Prop isDragging: boolean = false
  @Prop isDropTarget: boolean = false
  @Prop itemWidth: number = 100
  @Prop itemHeight: number = 140

  private onSelect: () => void = (): void => {}
  private onBeginDrag: () => void = (): void => {}

  @State thumbHeight: number = 0
  @State isThumbnailReady: boolean = false

  private thumbnailSettings: RenderingContextSettings = new RenderingContextSettings(true)
  private thumbnailContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.thumbnailSettings)

  aboutToAppear(): void {
    this.calcThumbSize()
  }

  private calcThumbSize(): void {
    const pageWidthMm: number = this.page.width || 210
    const pageHeightMm: number = this.page.height || 297
    const ratio: number = pageHeightMm / pageWidthMm
    const availableWidth: number = this.itemWidth - 16
    const maxHeight: number = this.itemHeight - 30
    let calculatedHeight: number = Math.round(availableWidth * ratio)
    if (calculatedHeight > maxHeight) {
      calculatedHeight = maxHeight
    }
    this.thumbHeight = calculatedHeight
  }

  private renderThumbnail(): void {
    if (!this.page || this.thumbHeight <= 0) {
      return
    }
    RenderUtil.renderPage(this.thumbnailContext, this.page, 1.0, 0, 0)
    this.isThumbnailReady = true
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Canvas(this.thumbnailContext)
          .width(this.itemWidth - 16)
          .height(this.thumbHeight)
          .backgroundColor('#FFFFFF')
          .borderRadius(4)
          .onReady(() => {
            this.renderThumbnail()
          })
          .border({
            width: this.isDropTarget ? 2 : 1,
            color: this.isDropTarget ? '#007AFF' : '#E0E0E0',
            radius: 4
          })
          .scale({
            x: this.isDragging ? 1.05 : 1.0,
            y: this.isDragging ? 1.05 : 1.0
          })
      }
      .width('100%')
      .layoutWeight(1)
      .alignContent(Alignment.Center)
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
        .fontSize(11)
        .fontColor(this.isDropTarget ? '#007AFF' : (this.isSelected ? '#E86F17' : '#666666'))
        .fontWeight((this.isDropTarget || this.isSelected) ? FontWeight.Medium : FontWeight.Normal)
        .margin({ top: 2 })
        .textAlign(TextAlign.Center)
    }
    .width(this.itemWidth)
    .height(this.itemHeight)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(8)
    .backgroundColor(this.isDragging ? '#E6F4FF' : (this.isDropTarget ? '#E6F0FF' : (this.isSelected ? '#FFF7ED' : '#FAFAFA')))
    .border({
      width: this.isDropTarget ? 2 : (this.isSelected ? 1.5 : 1),
      color: this.isDropTarget ? '#007AFF' : (this.isSelected ? '#E86F17' : '#E8E8E8'),
      radius: 8
    })
    .shadow({
      radius: this.isDropTarget ? 8 : (this.isDragging ? 10 : (this.isSelected ? 4 : 1)),
      color: this.isDropTarget ? '#66007AFF' : (this.isDragging ? '#55E86F17' : (this.isSelected ? '#33E86F17' : '#0D000000')),
      offsetY: this.isDragging ? 4 : 1
    })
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
    Stack({ alignContent: Alignment.Center }) {
      // 遮罩层
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#00000066')
        .onClick(() => {
          this.onCancel()
        })

      // 弹窗内容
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
  @Link pages: PageDTO[]
  @Prop currentPageIndex: number = 0

  onClose: () => void = (): void => {}
  onPagesChanged: (pages: PageDTO[]) => void = (): void => {}
  onJumpToPage: (pageIndex: number) => void = (): void => {}

  @State dataSource: PagePanelDataSource = new PagePanelDataSource([])
  @State displayPages: PageDTO[] = []
  @State selectedIndex: number = -1
  @State isDeleteConfirmVisible: boolean = false

  // 拖拽状态
  @State isDragging: boolean = false
  @State dragSourceIndex: number = -1
  @State dragTargetIndex: number = -1
  @State dropTargetIndex: number = -1
  @State scrollOffsetY: number = 0

  private scrollController: Scroller = new Scroller()
  private readonly colCount: number = 3
  private readonly colSpacing: number = 8
  private readonly rowSpacing: number = 12
  private readonly gridPaddingTop: number = 8
  private readonly gridPaddingBottom: number = 16
  private readonly gridPaddingLeft: number = 12
  private readonly gridPaddingRight: number = 12

  private itemWidth: number = 100
  private itemHeight: number = 140

  private gridAreaLeft: number = 0
  private gridAreaTop: number = 0
  private uidCounter: number = 0

  private generateUid(): string {
    return 'p_' + (this.uidCounter++) + '_' + Date.now()
  }

  private ensureUid(page: PageDTO): void {
    if (!page.uid) {
      page.uid = this.generateUid()
    }
  }

  aboutToAppear(): void {
    this.displayPages = [...this.pages]
    // 为每个页面分配稳定唯一标识，防止 ForEach 组件复用错乱
    for (const page of this.displayPages) {
      this.ensureUid(page)
    }
    this.dataSource = new PagePanelDataSource(this.displayPages)
    this.selectedIndex = this.currentPageIndex
  }

  private refreshFromLinkedPages(): void {
    if (this.isDragging) {
      return
    }
    const newPages: PageDTO[] = [...this.pages]
    const currentDisplay: PageDTO[] = this.displayPages
    let needUpdate: boolean = false

    if (newPages.length !== currentDisplay.length) {
      needUpdate = true
    } else {
      for (let i = 0; i < newPages.length; i++) {
        if (newPages[i].pageIndex !== currentDisplay[i].pageIndex) {
          needUpdate = true
          break
        }
      }
    }

    if (needUpdate) {
      this.displayPages = newPages
      for (const page of this.displayPages) {
        this.ensureUid(page)
      }
      this.dataSource = new PagePanelDataSource(this.displayPages)
      this.selectedIndex = this.currentPageIndex
      console.info('[PagePanel] pages updated via @Link')
    }
  }

  private syncPages(): void {
    this.pages = [...this.displayPages]
  }

  private getRowPages(rowIndex: number): PageDTO[] {
    const start: number = rowIndex * this.colCount
    const end: number = Math.min(start + this.colCount, this.displayPages.length)
    const rowPages: PageDTO[] = []
    for (let i = start; i < end; i++) {
      rowPages.push(this.displayPages[i])
    }
    return rowPages
  }

  // ==================== 页面选择逻辑 ====================

  private handleSelectPage(index: number): void {
    if (this.isDragging) {
      return
    }
    // 单选模式：直接设置选中索引
    this.selectedIndex = index
    // 联动跳转：通知主页面跳转
    this.onJumpToPage(index)
    console.info('[PagePanel] 选中页面:', index + 1)
  }

  // ==================== 拖拽逻辑 ====================

  private handleDragStart(index: number): void {
    if (this.isDragging) {
      return
    }

    this.isDragging = true
    this.dragSourceIndex = index
    this.dragTargetIndex = index
    this.dropTargetIndex = index
    this.selectedIndex = index
    console.info('[PagePanel] 拖拽开始，源页:', index)
  }

  private handleTouchMove(event: TouchEvent): void {
    if (!this.isDragging || this.dragSourceIndex < 0) {
      return
    }

    const touchX: number = event.touches[0].x
    const touchY: number = event.touches[0].y

    const colTotalWidth: number = this.itemWidth + this.colSpacing
    const rowTotalHeight: number = this.itemHeight + this.rowSpacing

    const contentX: number = touchX - this.gridAreaLeft - this.gridPaddingLeft
    const contentY: number = touchY - this.gridAreaTop + this.scrollOffsetY - this.gridPaddingTop

    let col: number = Math.floor(contentX / colTotalWidth)
    col = Math.max(0, Math.min(this.colCount - 1, col))

    let row: number = Math.floor(contentY / rowTotalHeight)
    const maxRow: number = Math.ceil(this.displayPages.length / this.colCount) - 1
    row = Math.max(0, Math.min(maxRow, row))

    let newIndex: number = row * this.colCount + col
    newIndex = Math.max(0, Math.min(this.displayPages.length - 1, newIndex))

    if (newIndex !== this.dragTargetIndex) {
      this.dragTargetIndex = newIndex
      this.updateDropTarget()
    }
  }

  private updateDropTarget(): void {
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

    if (from !== to && to >= 0 && to < this.displayPages.length) {
      const insertPos: number = to
      this.movePage(from, insertPos)
    } else {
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
    // 取出源位置的页面
    const page: PageDTO = this.displayPages.splice(from, 1)[0]

    // 插入到目标位置：
    // - from < to（向下拖拽）：splice 后 from+1 到 to 的页面已自动前移一位，
    //   再 splice(to, 0, page) 将原 from 页面放到 to 位置
    // - from > to（向上拖拽）：splice(to, 0, page) 将原 from 页面插入 to 位置，
    //   原 to 到 from-1 的页面自动后移一位
    this.displayPages.splice(to, 0, page)

    this.reindexPages()
    this.dataSource.setData(this.displayPages)

    // 橙色高亮选中目标位置的页面（即被拖拽的页面最终所在位置）
    this.selectedIndex = to

    this.syncPages()
    this.onPagesChanged([...this.displayPages])
    this.resetDragState()
    promptAction.showToast({ message: '页面已移动' })
    console.info('[PagePanel] 拖拽完成: from=', from, 'to=', to)
  }

  // ==================== 页面操作 ====================

  private handleAddPage(): void {
    // 在当前选中页面后面插入，若无选中则在当前页后面插入
    const insertIndex: number = this.selectedIndex >= 0
      ? this.selectedIndex + 1
      : this.currentPageIndex + 1

    const newPage: PageDTO = {
      pageIndex: insertIndex,
      uid: this.generateUid(),
      width: 210,
      height: 297,
      elements: []
    }

    this.displayPages.splice(insertIndex, 0, newPage)
    this.reindexPages()
    this.dataSource.setData(this.displayPages)

    // 新页面创建后自动选中
    this.selectedIndex = insertIndex

    this.syncPages()
    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已添加新页面' })
    console.info('[PagePanel] 添加空白页在位置:', insertIndex, 'uid:', newPage.uid)
  }

  private handleCopyPage(): void {
    if (this.selectedIndex < 0) {
      promptAction.showToast({ message: '请先选择要复制的页面' })
      return
    }

    const index: number = this.selectedIndex
    const sourcePage: PageDTO = this.displayPages[index]
    const copy: PageDTO = {
      pageIndex: index + 1,
      sourcePageIndex: index,
      uid: this.generateUid(),
      width: sourcePage.width,
      height: sourcePage.height,
      elements: this.cloneElements(sourcePage.elements)
    }
    this.displayPages.splice(index + 1, 0, copy)

    this.reindexPages()
    this.dataSource.setData(this.displayPages)

    // 复制后选中新页面
    this.selectedIndex = index + 1

    this.syncPages()
    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已复制页面' })
    console.info('[PagePanel] 复制页面:', index)
  }

  private cloneElements(elements: ElementDTO[]): ElementDTO[] {
    return elements.map((el: ElementDTO): ElementDTO => {
      return AppState.cloneElement(el, el.id + '_copy_' + Date.now())
    })
  }

  private handleDeletePages(): void {
    if (this.selectedIndex < 0) {
      promptAction.showToast({ message: '请先选择要删除的页面' })
      return
    }
    this.isDeleteConfirmVisible = true
  }

  private confirmDelete(): void {
    const deleteIndex: number = this.selectedIndex
    
    if (deleteIndex >= 0 && deleteIndex < this.displayPages.length) {
      this.displayPages.splice(deleteIndex, 1)
    }

    if (this.displayPages.length === 0) {
      const emptyPage: PageDTO = {
        pageIndex: 0,
        uid: this.generateUid(),
        width: 210,
        height: 297,
        elements: []
      }
      this.displayPages.push(emptyPage)
    }

    this.reindexPages()
    this.dataSource.setData(this.displayPages)
    
    // 更新选中状态：选中删除位置前面的页面，若无则选中第一个
    this.selectedIndex = Math.min(deleteIndex, this.displayPages.length - 1)

    this.isDeleteConfirmVisible = false

    this.syncPages()
    this.onPagesChanged([...this.displayPages])
    promptAction.showToast({ message: '已删除页面' })
    console.info('[PagePanel] 删除页面:', deleteIndex)
  }

  private reindexPages(): void {
    for (let i = 0; i < this.displayPages.length; i++) {
      this.displayPages[i].pageIndex = i
    }
  }

  // ==================== 构建 UI ====================

  build() {
    Stack() {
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

        Text('页面')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        // 移除全选按钮
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 16, bottom: 8 })

      Text('长按缩略图可拖拽调整顺序')
        .fontSize(12)
        .fontColor('#999999')
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ bottom: 4 })

      Stack() {
        Scroll(this.scrollController) {
          Column({ space: this.rowSpacing }) {
            ForEach(this.displayPages, (page: PageDTO, rowIndex: number) => {
              Row({ space: this.colSpacing }) {
                ForEach(this.getRowPages(rowIndex), (rowPage: PageDTO, colIndex: number) => {
                  PagePanelItem({
                    page: rowPage,
                    pageIndex: rowIndex * this.colCount + colIndex,
                    isSelected: this.selectedIndex === rowIndex * this.colCount + colIndex,
                    isDragging: this.isDragging && rowIndex * this.colCount + colIndex === this.dragSourceIndex,
                    isDropTarget: this.isDragging && rowIndex * this.colCount + colIndex === this.dropTargetIndex,
                    itemWidth: this.itemWidth,
                    itemHeight: this.itemHeight,
                    onSelect: () => {
                      this.handleSelectPage(rowIndex * this.colCount + colIndex)
                    },
                    onBeginDrag: () => {
                      this.handleDragStart(rowIndex * this.colCount + colIndex)
                    }
                  })
                    .width(this.itemWidth)
                    .height(this.itemHeight)
                }, (rowPage: PageDTO) => rowPage.uid ?? rowPage.pageIndex.toString())
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
            }, (page: PageDTO) => 'row_' + (page.uid ?? page.pageIndex))
          }
          .width('100%')
          .padding({
            left: this.gridPaddingLeft,
            right: this.gridPaddingRight,
            top: this.gridPaddingTop,
            bottom: this.gridPaddingBottom
          })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Auto)
        .onScroll((offset: number) => {
          this.scrollOffsetY = offset
        })
      }
      .width('100%')
      .layoutWeight(1)
      .onAreaChange((oldArea: Area, newArea: Area) => {
        this.gridAreaLeft = newArea.globalPosition.x as number
        this.gridAreaTop = newArea.globalPosition.y as number
      })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Move) {
          this.handleTouchMove(event)
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.handleTouchEnd()
        }
        return this.isDragging
      })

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
              .fillColor(this.selectedIndex >= 0 ? '#E86F17' : '#CCCCCC')
            Text('复制页')
              .fontSize(11)
              .fontColor(this.selectedIndex >= 0 ? '#666666' : '#CCCCCC')
              .margin({ top: 3 })
          }
        }
        .layoutWeight(1)
        .height(56)
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .border({ width: 1, color: this.selectedIndex >= 0 ? '#E8E8E8' : '#F0F0F0' })
        .enabled(this.selectedIndex >= 0)
        .onClick(() => {
          this.handleCopyPage()
        })

        Button() {
          Column() {
            Image($r('app.media.ic_delete_page'))
              .width(22)
              .height(22)
              .fillColor(this.selectedIndex >= 0 ? '#FF3B30' : '#CCCCCC')
            Text('删除页')
              .fontSize(11)
              .fontColor(this.selectedIndex >= 0 ? '#FF3B30' : '#CCCCCC')
              .margin({ top: 3 })
          }
        }
        .layoutWeight(1)
        .height(56)
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .border({ width: 1, color: this.selectedIndex >= 0 ? '#FFE5E5' : '#F0F0F0' })
        .enabled(this.selectedIndex >= 0)
        .onClick(() => {
          this.handleDeletePages()
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 24 })
      .backgroundColor('#FFFFFF')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F5F5F5')
      .transition(TransitionEffect.OPACITY.animation({ duration: 250 }))

      if (this.isDeleteConfirmVisible) {
        DeleteConfirmDialog({
          deleteCount: 1,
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
  }
}
