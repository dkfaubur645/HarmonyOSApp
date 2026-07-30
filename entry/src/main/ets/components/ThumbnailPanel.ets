import { PageDTO } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'

// ============================================================
// 接口定义
// ============================================================

interface IThumbnailDataSource {
  totalCount(): number
  getData(index: number): PageDTO
  getDataArray(): PageDTO[]
  registerDataChangeListener(listener: DataChangeListener): void
  unregisterDataChangeListener(): void
}

interface DataChangeListener {
  onDataReloaded(): void
  onDataAdded(index: number): void
  onDataChanged(index: number): void
  onDataDeleted(index: number): void
  onDataMoved(from: number, to: number): void
}

// ============================================================
// 缩略图数据源（遵循 LazyForEach 规范）
// ============================================================

class ThumbnailDataSource implements IThumbnailDataSource {
  private dataArray: PageDTO[] = []
  private listener: DataChangeListener | null = null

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
    if (this.listener) {
      this.listener.onDataReloaded()
    }
  }

  moveData(from: number, to: number): void {
    if (from < 0 || from >= this.dataArray.length || to < 0 || to >= this.dataArray.length) {
      return
    }
    const item: PageDTO = this.dataArray.splice(from, 1)[0]
    this.dataArray.splice(to, 0, item)
    if (this.listener) {
      this.listener.onDataMoved(from, to)
    }
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listener = listener
  }

  unregisterDataChangeListener(): void {
    this.listener = null
  }
}

// ============================================================
// 缩略图项组件（单个页面缩略图）
// ============================================================

@Component
struct ThumbnailItem {
  @Prop page: PageDTO
  @Prop pageIndex: number = 0
  @Prop isSelected: boolean = false
  @Prop isDragging: boolean = false
  @Prop thumbnailWidth: number = 60

  private onTap: () => void = (): void => {}
  private onLongPress: () => void = (): void => {}

  @State thumbnailHeight: number = 85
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
      Canvas(this.thumbnailContext)
        .width(this.thumbnailWidth)
        .height(this.thumbnailHeight)
        .backgroundColor('#FFFFFF')
        .borderRadius(4)
        .onReady(() => {
          this.renderThumbnail()
        })
        .onAreaChange(() => {
          this.renderThumbnail()
        })
        .scale({ x: this.isDragging ? 1.1 : 1.0, y: this.isDragging ? 1.1 : 1.0 })
        .shadow({
          radius: this.isSelected ? 8 : 2,
          color: this.isSelected ? '#33E86F17' : '#1A000000',
          offsetY: this.isSelected ? 4 : 1
        })
        .border({
          width: this.isSelected ? 2 : 1,
          color: this.isSelected ? '#E86F17' : '#E0E0E0',
          radius: 4
        })

      Text(String(this.pageIndex + 1))
        .fontSize(12)
        .fontColor(this.isSelected ? '#E86F17' : '#666666')
        .fontWeight(this.isSelected ? FontWeight.Medium : FontWeight.Normal)
        .margin({ top: 4 })
        .textAlign(TextAlign.Center)
    }
    .width(this.thumbnailWidth + 8)
    .padding(4)
    .borderRadius(8)
    .backgroundColor(this.isSelected ? '#FFF7ED' : 'transparent')
    .onClick(() => {
      this.onTap()
    })
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction(() => {
          this.onLongPress()
        })
    )
  }
}

// ============================================================
// 主组件：缩略图面板
// ============================================================

@Component
export struct ThumbnailPanel {
  @Prop pages: PageDTO[] = []
  @Prop currentPageIndex: number = 0
  @Prop isVisible: boolean = false

  private onClose: () => void = (): void => {}
  private onJumpToPage: (pageIndex: number) => void = (): void => {}
  private onPagesReordered: (pages: PageDTO[]) => void = (): void => {}

  @State dataSource: ThumbnailDataSource = new ThumbnailDataSource([])
  @State isDragging: boolean = false
  @State dragSourceIndex: number = -1
  @State dragTargetIndex: number = -1
  @State insertPosition: number = -1
  @State panelWidth: number = 90
  @State scrollOffset: number = 0
  @State displayPages: PageDTO[] = []

  private scrollController: Scroller = new Scroller()
  private dragStartY: number = 0
  private thumbnailItemHeight: number = 110
  private isDraggingInternal: boolean = false

  aboutToAppear(): void {
    this.displayPages = [...this.pages]
    this.dataSource = new ThumbnailDataSource(this.displayPages)
  }

  aboutToReappear(): void {
    this.displayPages = [...this.pages]
    this.dataSource.setData(this.displayPages)
    this.scrollToCurrentPage()
  }

  private scrollToCurrentPage(): void {
    if (this.currentPageIndex >= 0 && this.currentPageIndex < this.displayPages.length) {
      this.scrollController.scrollToIndex(this.currentPageIndex, false, ScrollAlign.CENTER)
    }
  }

  private handleItemTap(pageIndex: number): void {
    if (!this.isDraggingInternal) {
      this.onJumpToPage(pageIndex)
    }
  }

  private handleItemLongPress(pageIndex: number): void {
    this.isDragging = true
    this.isDraggingInternal = true
    this.dragSourceIndex = pageIndex
    this.dragTargetIndex = pageIndex
    this.insertPosition = pageIndex
    console.info('[ThumbnailPanel] 长按进入拖拽模式，源页:', pageIndex)
  }

  private handleTouchMove(event: TouchEvent): void {
    if (!this.isDragging || this.dragSourceIndex < 0) {
      return
    }

    const touchY: number = event.touches[0].y
    const relativeY: number = touchY - this.dragStartY

    let newIndex: number = Math.round(this.dragSourceIndex + relativeY / this.thumbnailItemHeight)
    newIndex = Math.max(0, Math.min(this.displayPages.length - 1, newIndex))

    if (newIndex !== this.dragTargetIndex) {
      this.dragTargetIndex = newIndex
      this.insertPosition = newIndex > this.dragSourceIndex ? newIndex + 1 : newIndex
    }
  }

  private handleTouchEnd(): void {
    if (!this.isDragging || this.dragSourceIndex < 0) {
      return
    }

    const from: number = this.dragSourceIndex
    let to: number = this.insertPosition

    if (to > from) {
      to--
    }

    if (from !== to && to >= 0 && to < this.displayPages.length) {
      this.dataSource.moveData(from, to)
      this.displayPages = this.dataSource.getDataArray()
      this.onPagesReordered(this.displayPages)
      console.info('[ThumbnailPanel] 页面重排: 从', from, '到', to)
    }

    this.isDragging = false
    this.isDraggingInternal = false
    this.dragSourceIndex = -1
    this.dragTargetIndex = -1
    this.insertPosition = -1
  }

  private calcInsertIndicatorTop(): number {
    if (this.insertPosition < 0) {
      return -100
    }
    return this.insertPosition * this.thumbnailItemHeight + this.scrollOffset
  }

  build() {
    Column() {
      Row() {
        Text('页')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Blank()

        Button() {
          Image($r('app.media.ic_close'))
            .width(16)
            .height(16)
            .fillColor('#999999')
        }
        .width(28)
        .height(28)
        .borderRadius(14)
        .backgroundColor('#F5F5F5')
        .onClick(() => {
          this.onClose()
        })
      }
      .width('100%')
      .padding({ left: 12, right: 8, top: 16, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      if (this.displayPages.length === 0) {
        Column() {
          Text('暂无页面')
            .fontSize(13)
            .fontColor('#999999')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Stack() {
          Scroll(this.scrollController) {
            Column() {
              LazyForEach(this.dataSource, (page: PageDTO, index: number) => {
                ThumbnailItem({
                  page: page,
                  pageIndex: index,
                  isSelected: index === this.currentPageIndex,
                  isDragging: this.isDragging && index === this.dragSourceIndex,
                  onTap: () => {
                    this.handleItemTap(index)
                  },
                  onLongPress: () => {
                    this.handleItemLongPress(index)
                  }
                })
                .width('100%')
                .margin({ bottom: 8 })
                .onTouch((event: TouchEvent) => {
                  if (event.type === TouchType.Down) {
                    this.dragStartY = event.touches[0].y
                  } else if (event.type === TouchType.Move) {
                    this.handleTouchMove(event)
                  } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                    this.handleTouchEnd()
                  }
                  return this.isDragging
                })
              }, (page: PageDTO, index: number) => 'thumb_' + page.pageIndex)
            }
            .width('100%')
            .padding({ top: 4, bottom: 16 })
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Auto)
          .onScroll((_scrollOffset: number) => {
            this.scrollOffset = _scrollOffset
          })

          if (this.isDragging && this.insertPosition >= 0) {
            Row() {}
              .width(76)
              .height(2)
              .backgroundColor('#FF3B30')
              .borderRadius(1)
              .position({
                left: 7,
                top: this.calcInsertIndicatorTop()
              })
              .shadow({ radius: 4, color: '#66FF3B30', offsetY: 0 })
          }
        }
        .width('100%')
        .layoutWeight(1)
      }

      Text('共 ' + this.displayPages.length + ' 页')
        .fontSize(11)
        .fontColor('#999999')
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: 8, bottom: 12 })
    }
    .width(this.panelWidth)
    .height('100%')
    .backgroundColor('#FAFAFA')
    .borderRadius({ topRight: 12, bottomRight: 12 })
    .shadow({ radius: 8, color: '#1A000000', offsetX: 4 })
  }
}