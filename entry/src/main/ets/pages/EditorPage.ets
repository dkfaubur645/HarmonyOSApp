import { AppState } from '../store/AppState'
import { router, promptAction } from '@kit.ArkUI'
import { mmToPx } from '../utils/CoordinateUtil'
import { PageDTO, AnnotationDTO, AnnotationReplyDTO, AnnotationType as OfdAnnotationType } from '../model/OfdTypes'
import { PageCanvas } from '../components/PageCanvas'
import { Toolbar } from '../components/Toolbar'
import { AnnotationPanel } from '../components/AnnotationPanel'
import { AnnotationToolbar } from '../components/AnnotationToolbar'
import { AnnotationToolConfig } from '../model/AnnotationUiTypes'
import { OutlinePanel } from '../components/OutlinePanel'
import { OutlineItem } from '../model/OfdTypes'
import { PageJumpDialog } from '../components/PageJumpDialog'
import { ThumbnailPanel } from '../components/ThumbnailPanel'
import { EditToolbar } from '../components/EditToolbar'
import { PagePanel } from '../components/PagePanel'
import { EditToolItem } from '../model/EditToolTypes'

interface IDataSource {
  totalCount(): number
  getData(index: number): PageDTO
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

class PageDataSource implements IDataSource {
  private dataArray: PageDTO[] = []
  private listener: DataChangeListener | null = null

  constructor(data: PageDTO[]) {
    this.dataArray = data
  }

  totalCount(): number {
    return this.dataArray.length
  }

  getData(index: number): PageDTO {
    return this.dataArray[index]
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listener = listener
  }

  unregisterDataChangeListener(): void {
    this.listener = null
  }

  notifyDataReloaded(): void {
    if (this.listener) {
      this.listener.onDataReloaded()
    }
  }

  updateData(data: PageDTO[]): void {
    this.dataArray = data
    this.notifyDataReloaded()
  }
}

interface GeneratedTypeLiteralInterface_1 {
  index: number;
}

@Entry
@Component
struct EditorPage {
  private state: AppState = AppState.getInstance()
  @State currentPageIndex: number = 0
  @State pageCount: number = 0
  @State title: string = '未命名'
  @State zoom: number = 1.0
  @State canvasWidth: number = 360
  @State isEditing: boolean = false
  @State viewMode: 'single' | 'continuous' = 'continuous'
  @State selectedAnnotationType: string = ''
  @State annotations: AnnotationDTO[] = []
  @State replies: AnnotationReplyDTO[] = []
  @State selectedAnnotationId: string = ''
  @State isAnnotationPanelOpen: boolean = false
  @State isAnnotationToolbarOpen: boolean = false
  @State annotationToolConfig: AnnotationToolConfig = new AnnotationToolConfig()
  @State translateX: number = 0
  @State isOutlinePanelOpen: boolean = false
  @State outlines: OutlineItem[] = []
  @State isDragging: boolean = false
  @State isThumbnailPanelOpen: boolean = false
  @State isEditToolbarOpen: boolean = false
  @State isPagePanelOpen: boolean = false
  @State pages: PageDTO[] = []
  @State dataSource: PageDataSource = new PageDataSource([])
  private startX: number = 0
  private startTranslateX: number = 0

  private listScroller: Scroller = new Scroller()
  private pageJumpDialogController: CustomDialogController = new CustomDialogController({
    builder: PageJumpDialog({
      pageCount: this.pageCount,
      currentPage: this.currentPageIndex,
      onConfirm: (pageIndex: number) => {
        this.goToPage(pageIndex)
        promptAction.showToast({
          message: '跳转到第 ' + (pageIndex + 1) + ' 页'
        })
      },
      onCancel: () => {
        console.info('[EditorPage] 跳转取消')
      }
    }),
    alignment: DialogAlignment.Center,
    autoCancel: true
  })

  aboutToAppear(): void {
    this.title = this.state.title
    this.pageCount = this.state.pages.length
    this.currentPageIndex = this.state.currentPageIndex
    this.pages = [...this.state.pages]
    this.dataSource = new PageDataSource(this.pages)
    this.initAnnotations()
    this.initOutlines()
    console.info('[EditorPage] 进入编辑器，文档: ' + this.title + ', 页数: ' + this.pageCount)
  }

  private initOutlines(): void {
    this.outlines = this.state.getOutlines()
    console.info('[EditorPage] 加载大纲: ' + this.outlines.length + ' 项')
  }

  private initAnnotations(): void {
    const allAnnotations: AnnotationDTO[] = []
    for (let index: number = 0; index < this.pageCount; index++) {
      const pageAnnotations: AnnotationDTO[] = this.state.getAnnotations(index)
      allAnnotations.push(...pageAnnotations)
    }
    this.annotations = allAnnotations
    console.info('[EditorPage] 加载批注: ' + allAnnotations.length + ' 条')
  }

  // ============================================================
  // 翻页方法
  // ============================================================

  goToPreviousPage(): void {
    if (this.currentPageIndex > 0) {
      this.currentPageIndex--
      this.state.goToPage(this.currentPageIndex)
      this.listScroller.scrollToIndex(this.currentPageIndex)
      console.info('[EditorPage] 跳转到第 ' + (this.currentPageIndex + 1) + ' 页')
    }
  }

  goToNextPage(): void {
    if (this.currentPageIndex < this.pageCount - 1) {
      this.currentPageIndex++
      this.state.goToPage(this.currentPageIndex)
      this.listScroller.scrollToIndex(this.currentPageIndex)
      console.info('[EditorPage] 跳转到第 ' + (this.currentPageIndex + 1) + ' 页')
    }
  }

  goToPage(index: number): void {
    if (index >= 0 && index < this.pageCount) {
      this.currentPageIndex = index
      this.state.goToPage(index)
      this.listScroller.scrollToIndex(index)
    }
  }

  goBack(): void {
    router.back()
  }

  // ============================================================
  // 页面高度计算
  // ============================================================

  private calcPageHeight(page: PageDTO): number {
    const pageWidthMm = page.width || 210
    const pageHeightMm = page.height || 297
    const canvasWidth = this.canvasWidth || 360

    const pagePxWidth = mmToPx(pageWidthMm)
    const scale = canvasWidth / pagePxWidth

    return mmToPx(pageHeightMm) * scale * this.zoom
  }

  private getCanvasWidth(): number {
    return this.canvasWidth || 360
  }

  // ============================================================
  // 水平平移相关方法
  // ============================================================

  private getMaxTranslateX(): number {
    const currentPage = this.dataSource.getData(this.currentPageIndex)
    if (!currentPage) {
      return 0
    }
    const pageWidthMm = currentPage.width || 210
    const pagePxWidth = mmToPx(pageWidthMm) * this.zoom
    const screenWidth = this.canvasWidth || 360
    return Math.max(0, (pagePxWidth - screenWidth) / 2)
  }

  private getMinTranslateX(): number {
    return -this.getMaxTranslateX()
  }

  private clampTranslateX(value: number): number {
    const min = this.getMinTranslateX()
    const max = this.getMaxTranslateX()
    if (value < min) {
      return min + (value - min) * 0.3
    }
    if (value > max) {
      return max + (value - max) * 0.3
    }
    return value
  }

  onTouchStart(event: TouchEvent): void {
    if (this.zoom <= 1.0) {
      return
    }
    this.isDragging = true
    this.startX = event.touches[0].x
    this.startTranslateX = this.translateX
  }

  onTouchMove(event: TouchEvent): void {
    if (!this.isDragging || this.zoom <= 1.0) {
      return
    }
    const deltaX = event.touches[0].x - this.startX
    const newTranslateX = this.startTranslateX + deltaX
    this.translateX = this.clampTranslateX(newTranslateX)
  }

  onTouchEnd(event: TouchEvent): void {
    if (!this.isDragging) {
      return
    }
    this.isDragging = false
    const min = this.getMinTranslateX()
    const max = this.getMaxTranslateX()
    if (this.translateX < min) {
      this.translateX = min
    } else if (this.translateX > max) {
      this.translateX = max
    }
  }

  // ============================================================
  // Toolbar 事件处理
  // ============================================================

  handleZoomIn(): void {
    this.zoom = Math.min(3.0, this.zoom + 0.25)
    this.translateX = 0
    console.info('[EditorPage] 缩放: ' + (this.zoom * 100).toFixed(0) + '%')
  }

  handleZoomOut(): void {
    this.zoom = Math.max(0.5, this.zoom - 0.25)
    this.translateX = 0
    console.info('[EditorPage] 缩放: ' + (this.zoom * 100).toFixed(0) + '%')
  }

  handleResetZoom(): void {
    this.zoom = 1.0
    this.translateX = 0
    console.info('[EditorPage] 重置缩放')
  }

  handleToggleEdit(): void {
    // 如果当前在标注模式，先退出标注模式
    if (this.selectedAnnotationType) {
      this.selectedAnnotationType = ''
      this.isAnnotationToolbarOpen = false
      this.annotationToolConfig.type = '' as OfdAnnotationType
    }

    // 切换编辑模式
    this.isEditing = !this.isEditing
    this.isEditToolbarOpen = this.isEditing

    promptAction.showToast({
      message: this.isEditing ? '进入编辑模式' : '退出编辑模式'
    })
    console.info('[EditorPage] 编辑模式:', this.isEditing)
  }

  handleCloseEditToolbar(): void {
    this.isEditToolbarOpen = false
  }

  handleEditToolSelect(tool: EditToolItem): void {
    console.info('[EditorPage] 选择编辑工具:', tool.type, tool.label)
    promptAction.showToast({
      message: '选择: ' + tool.label
    })
  }

  handleOpenPagePanel(): void {
    this.isPagePanelOpen = true
    console.info('[EditorPage] 打开页面管理面板')
  }

  handleClosePagePanel(): void {
    this.isPagePanelOpen = false
    console.info('[EditorPage] 关闭页面管理面板')
  }

  handlePagePanelPagesChanged(pages: PageDTO[]): void {
    this.state.setPages(pages)
    this.pages = [...pages]
    this.dataSource.updateData(this.pages)
    this.pageCount = pages.length
    if (this.currentPageIndex >= pages.length) {
      this.currentPageIndex = pages.length - 1
    }
    console.info('[EditorPage] 页面数据已更新，共', pages.length, '页')
  }

  handlePagePanelJumpToPage(pageIndex: number): void {
    this.goToPage(pageIndex)
  }

  handleToggleView(): void {
    this.viewMode = this.viewMode === 'continuous' ? 'single' : 'continuous'
    promptAction.showToast({
      message: this.viewMode === 'continuous' ? '连续阅读模式' : '单页阅读模式'
    })
    // 滚动到当前页
    this.listScroller.scrollToIndex(this.currentPageIndex)
  }

  handleAnnotationSelect(type: string): void {
    // 如果当前在编辑模式，先退出编辑模式
    if (this.isEditing) {
      this.isEditing = false
      this.isEditToolbarOpen = false
    }

    // 切换标注类型
    if (this.selectedAnnotationType === type) {
      this.selectedAnnotationType = ''
      this.isAnnotationToolbarOpen = false
      promptAction.showToast({
        message: '退出标注模式'
      })
    } else {
      this.selectedAnnotationType = type
      this.isAnnotationToolbarOpen = true
      this.annotationToolConfig.type = type as OfdAnnotationType
      promptAction.showToast({
        message: '进入标注模式'
      })
    }
    console.info('[EditorPage] 选择标注类型:', type, '当前选中:', this.selectedAnnotationType)
  }

  handleAnnotationConfigChange(config: AnnotationToolConfig): void {
    this.annotationToolConfig = config
    console.info('[EditorPage] 批注配置更新:', config)
  }

  handleCloseAnnotationToolbar(): void {
    this.isAnnotationToolbarOpen = false
  }

  handleOpenAnnotationPanel(): void {
    this.isAnnotationPanelOpen = true
  }

  handleCloseAnnotationPanel(): void {
    this.isAnnotationPanelOpen = false
    this.selectedAnnotationId = ''
  }

  handleLocateAnnotation(pageIndex: number, annotationId: string): void {
    this.goToPage(pageIndex)
    this.selectedAnnotationId = annotationId
    this.isAnnotationPanelOpen = false
    console.info('[EditorPage] 定位批注:', annotationId, '到第', pageIndex + 1, '页')
  }

  handleSelectAnnotation(annotation: AnnotationDTO): void {
    this.selectedAnnotationId = annotation.id || ''
    console.info('[EditorPage] 选中批注:', annotation.id)
  }

  handleToggleHidden(annotation: AnnotationDTO, hidden: boolean): void {
    if (annotation.id) {
      annotation.hidden = hidden
      this.state.updateAnnotation(annotation)
      this.annotations = this.annotations.map(a =>
        a.id === annotation.id ? annotation : a)
      promptAction.showToast({
        message: hidden ? '已隐藏批注' : '已显示批注'
      })
    }
  }

  handleDeleteAnnotation(annotation: AnnotationDTO): void {
    if (annotation.id) {
      this.state.removeAnnotation(annotation.id, annotation.pageIndex)
      this.annotations = this.annotations.filter(a => a.id !== annotation.id)
      if (this.selectedAnnotationId === annotation.id) {
        this.selectedAnnotationId = ''
      }
      promptAction.showToast({
        message: '已删除批注'
      })
    }
  }

  handleOpenReplies(annotation: AnnotationDTO): void {
    promptAction.showToast({
      message: '回复功能 (待实现)'
    })
    console.info('[EditorPage] 打开回复:', annotation.id)
  }

  handleSave(): void {
    promptAction.showToast({
      message: '保存中...'
    })
    console.info('[EditorPage] 保存文档')
    // TODO: 调用 POST /save
  }

  handleExport(): void {
    promptAction.showActionMenu({
      title: '导出为',
      buttons: [
        { text: 'OFD', color: '#007AFF' },
        { text: 'PDF', color: '#007AFF' }
      ]
    }).then((response: ESObject) => {
      const index = response?.['index'] as number
      if (index === 0) {
        promptAction.showToast({ message: '导出 OFD' })
      } else if (index === 1) {
        promptAction.showToast({ message: '导出 PDF' })
      }
    }).catch(() => {
      console.info('[EditorPage] 导出菜单关闭')
    })
  }

  handleToggleOutline(): void {
    this.isOutlinePanelOpen = !this.isOutlinePanelOpen
    console.info('[EditorPage] 大纲面板:', this.isOutlinePanelOpen ? '打开' : '关闭')
  }

  handleCloseOutlinePanel(): void {
    this.isOutlinePanelOpen = false
  }

  handleToggleThumbnailPanel(): void {
    this.isThumbnailPanelOpen = !this.isThumbnailPanelOpen
    console.info('[EditorPage] 缩略图面板:', this.isThumbnailPanelOpen ? '打开' : '关闭')
  }

  handleCloseThumbnailPanel(): void {
    this.isThumbnailPanelOpen = false
  }

  handleThumbnailJumpToPage(pageIndex: number): void {
    this.goToPage(pageIndex)
  }

  handleThumbnailPagesReordered(pages: PageDTO[]): void {
    this.state.setPages(pages)
    this.pages = [...pages]
    this.dataSource.updateData(this.pages)
    this.pageCount = pages.length
    if (this.currentPageIndex >= pages.length) {
      this.currentPageIndex = pages.length - 1
    }
    promptAction.showToast({
      message: '页面顺序已更新'
    })
    console.info('[EditorPage] 页面顺序已重排，共', pages.length, '页')
  }

  handleSearch(): void {
    promptAction.showToast({
      message: '搜索功能 (待实现)'
    })
  }

  handlePageJump(): void {
    this.pageJumpDialogController = new CustomDialogController({
      builder: PageJumpDialog({
        pageCount: this.pageCount,
        currentPage: this.currentPageIndex,
        onConfirm: (pageIndex: number) => {
          this.goToPage(pageIndex)
          promptAction.showToast({
            message: '跳转到第 ' + (pageIndex + 1) + ' 页'
          })
        },
        onCancel: () => {
          console.info('[EditorPage] 跳转取消')
        }
      }),
      alignment: DialogAlignment.Center,
      autoCancel: true
    })
    this.pageJumpDialogController.open()
  }

  // ============================================================
  // 构建
  // ============================================================

  build() {
    Stack() {
      Column() {
        Toolbar({
          title: this.title,
          zoom: this.zoom,
          currentPage: this.currentPageIndex,
          pageCount: this.pageCount,
          isEditing: this.isEditing,
          viewMode: this.viewMode,
          selectedAnnotationType: this.selectedAnnotationType,

          onBack: () => { this.goBack() },
          onSave: () => { this.handleSave() },
          onExport: () => { this.handleExport() },
          onToggleOutline: () => { this.handleToggleOutline() },
          onToggleThumbnail: () => { this.handleToggleThumbnailPanel() },
          onSearch: () => { this.handleSearch() },

          onZoomIn: () => { this.handleZoomIn() },
          onZoomOut: () => { this.handleZoomOut() },
          onResetZoom: () => { this.handleResetZoom() },

          onPrevPage: () => { this.goToPreviousPage() },
          onNextPage: () => { this.goToNextPage() },
          onPageJump: () => { this.handlePageJump() },

          onToggleEdit: () => { this.handleToggleEdit() },
          onToggleView: () => { this.handleToggleView() },
          onAnnotationSelect: (type: string) => { this.handleAnnotationSelect(type) }
        })

        if (this.viewMode === 'continuous') {
          List({ scroller: this.listScroller }) {
            LazyForEach(this.dataSource, (page: PageDTO, index: number) => {
              ListItem() {
                Column() {
                  PageCanvas({
                    page: page,
                    zoom: this.zoom,
                    pageIndex: index,
                    annotations: this.annotations.filter(a => a.pageIndex === index),
                    selectedAnnotationId: this.selectedAnnotationId,
                    translateX: this.translateX
                  })
                    .width('100%')
                    .height(this.calcPageHeight(page))
                }
                .width('100%')
              }
            }, (page: PageDTO, index: number) => page.uid ?? index.toString())
          }
          .width('100%')
          .layoutWeight(1)
          .padding(0)
          .onScrollIndex((start: number, end: number) => {
            if (start !== this.currentPageIndex) {
              this.currentPageIndex = start
              this.state.goToPage(start)
              this.translateX = 0
              console.info('[EditorPage] 滚动到第 ' + (start + 1) + ' 页')
            }
          })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.onTouchStart(event)
            } else if (event.type === TouchType.Move) {
              this.onTouchMove(event)
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.onTouchEnd(event)
            }
            return this.isDragging
          })
        } else {
          Column() {
            PageCanvas({
              page: this.dataSource.getData(this.currentPageIndex),
              zoom: this.zoom,
              pageIndex: this.currentPageIndex,
              annotations: this.annotations.filter(a => a.pageIndex === this.currentPageIndex),
              selectedAnnotationId: this.selectedAnnotationId,
              translateX: this.translateX
            })
              .width('100%')
              .height(this.calcPageHeight(this.dataSource.getData(this.currentPageIndex)))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.onTouchStart(event)
            } else if (event.type === TouchType.Move) {
              this.onTouchMove(event)
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.onTouchEnd(event)
            }
            return this.isDragging
          })
        }

        if (this.isAnnotationToolbarOpen) {
          AnnotationToolbar({
            initialConfig: this.annotationToolConfig,
            onConfigChange: (config: AnnotationToolConfig) => {
              this.handleAnnotationConfigChange(config)
            },
            onClose: () => { this.handleCloseAnnotationToolbar() }
          })
        }

        if (this.isEditToolbarOpen) {
          EditToolbar({
            onToolSelect: (tool: EditToolItem) => {
              this.handleEditToolSelect(tool)
            },
            onClose: () => { this.handleCloseEditToolbar() },
            onOpenPagePanel: () => { this.handleOpenPagePanel() }
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#FFFFFF')

      if (this.isAnnotationPanelOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000033')
          .onClick(() => { this.handleCloseAnnotationPanel() })

        AnnotationPanel({
          annotations: this.annotations,
          replies: this.replies,
          currentPageIndex: this.currentPageIndex,
          isLoading: this.state.isLoading,
          errorMessage: this.state.errorMessage,

          onClose: () => { this.handleCloseAnnotationPanel() },
          onLocate: (pageIndex: number, annotationId: string) => {
            this.handleLocateAnnotation(pageIndex, annotationId)
          },
          onSelect: (annotation: AnnotationDTO) => {
            this.handleSelectAnnotation(annotation)
          },
          onToggleHidden: (annotation: AnnotationDTO, hidden: boolean) => {
            this.handleToggleHidden(annotation, hidden)
          },
          onDelete: (annotation: AnnotationDTO) => {
            this.handleDeleteAnnotation(annotation)
          },
          onOpenReplies: (annotation: AnnotationDTO) => {
            this.handleOpenReplies(annotation)
          }
        })
        .position({ right: 0, top: 0 })
        .height('100%')
      }

      if (this.isOutlinePanelOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000033')
          .onClick(() => { this.handleCloseOutlinePanel() })

        OutlinePanel({
          outlines: this.outlines,
          currentPageIndex: this.currentPageIndex,
          isLoading: this.state.isLoading,
          errorMessage: this.state.errorMessage,

          onClose: () => { this.handleCloseOutlinePanel() },
          onJumpToPage: (pageIndex: number) => {
            this.goToPage(pageIndex)
            this.handleCloseOutlinePanel()
          }
        })
        .position({ left: 0, top: 0 })
        .height('100%')
      }

      if (this.isThumbnailPanelOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000033')
          .onClick(() => { this.handleCloseThumbnailPanel() })

        ThumbnailPanel({
          pages: this.pages,
          currentPageIndex: this.currentPageIndex,
          isVisible: this.isThumbnailPanelOpen,

          onClose: () => { this.handleCloseThumbnailPanel() },
          onJumpToPage: (pageIndex: number) => {
            this.handleThumbnailJumpToPage(pageIndex)
          },
          onPagesReordered: (pages: PageDTO[]) => {
            this.handleThumbnailPagesReordered(pages)
          }
        })
        .position({ left: 0, top: 0 })
        .height('100%')
      }

      if (this.isPagePanelOpen) {
        PagePanel({
          pages: $pages,
          currentPageIndex: this.currentPageIndex,

          onClose: () => { this.handleClosePagePanel() },
          onPagesChanged: (pages: PageDTO[]) => {
            this.handlePagePanelPagesChanged(pages)
          },
          onJumpToPage: (pageIndex: number) => {
            this.handlePagePanelJumpToPage(pageIndex)
          }
        })
        .position({ left: 0, top: 0 })
        .height('100%')
      }

      if (this.isAnnotationToolbarOpen || this.selectedAnnotationType) {
        Stack() {
          Button() {
            Image($r('app.media.ic_list'))
              .width(24)
              .height(24)
              .fillColor('#FFFFFF')
          }
          .width(56)
          .height(56)
          .borderRadius(28)
          .backgroundColor('#E86F17')
          .shadow({ radius: 8, color: '#33000000', offsetY: 4 })
          .onClick(() => { this.handleOpenAnnotationPanel() })

          if (this.annotations.length > 0) {
            Text(String(this.annotations.length))
              .fontSize(11)
              .fontColor('#FFFFFF')
              .backgroundColor('#D93025')
              .borderRadius(10)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .position({ right: -4, top: -4 })
          }
        }
        .position({ right: 16, bottom: 80 })
      }
    }
    .width('100%')
    .height('100%')
  }
}