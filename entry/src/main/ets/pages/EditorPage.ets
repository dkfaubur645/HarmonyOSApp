import { AppState } from '../store/AppState'
import { router, promptAction } from '@kit.ArkUI'
import { mmToPx } from '../utils/CoordinateUtil'
import { PageDTO, AnnotationDTO, AnnotationReplyDTO, AnnotationType as OfdAnnotationType, ElementDTO, SearchResult } from '../model/OfdTypes'
import { PageCanvas } from '../components/PageCanvas'
import { Toolbar } from '../components/Toolbar'
import { AnnotationPanel } from '../components/AnnotationPanel'
import { AnnotationToolbar } from '../components/AnnotationToolbar'
import { AnnotationToolConfig } from '../model/AnnotationUiTypes'
import { OutlinePanel } from '../components/OutlinePanel'
import { OutlineItem } from '../model/OfdTypes'
import { PageJumpDialog } from '../components/PageJumpDialog'
import { PagePanel } from '../components/PagePanel'
import { ElementEditToolbar } from '../components/ElementEditToolbar'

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
  @State translateY: number = 0
  @State isOutlinePanelOpen: boolean = false
  @State outlines: OutlineItem[] = []
  @State isDragging: boolean = false
  @State isPagePanelOpen: boolean = false
  @State pages: PageDTO[] = []
  @State dataSource: PageDataSource = new PageDataSource([])
  @State selectedElementId: string = ''
  @State isElementToolbarOpen: boolean = false
  @State isElementToolbarCollapsed: boolean = false
  @State elementPropVersion: number = 0
  @State pageDataVersion: number = 0
  @State isSearchPanelOpen: boolean = false
  @State searchKeyword: string = ''
  @State searchResults: SearchResult[] = []
  @State currentSearchIndex: number = 0
  @State searchHighlightElementId: string = ''
  @State searchMatchStart: number = 0
  @State searchMatchEnd: number = 0
  private startX: number = 0
  private startTranslateX: number = 0

  private listScroller: Scroller = new Scroller()
  private previousViewMode: 'single' | 'continuous' = 'continuous'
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
  // 元素编辑：辅助方法
  // ============================================================

  private getCurrentPageForEditor(): PageDTO | undefined {
    if (this.pages.length === 0) {
      return undefined
    }
    const idx = Math.max(0, Math.min(this.currentPageIndex, this.pages.length - 1))
    return this.pages[idx]
  }

  private getSelectedElement(): ElementDTO | null {
    if (!this.selectedElementId) {
      return null
    }
    const page = this.getCurrentPageForEditor()
    if (!page || !page.elements) {
      return null
    }
    for (const el of page.elements) {
      if (el.id === this.selectedElementId) {
        return el
      }
    }
    return null
  }

  // ============================================================
  // 元素编辑：操作处理
  // ============================================================

  handleElementClick(elementId: string | null): void {
    if (!this.isEditing) {
      return
    }
    if (!elementId) {
      this.selectedElementId = ''
      this.isElementToolbarOpen = false
      this.state.setSelectedElement(undefined)
      console.info('[EditorPage] 取消选中元素')
    } else {
      this.selectedElementId = elementId
      this.isElementToolbarOpen = true
      this.state.setSelectedElement(elementId)
      console.info('[EditorPage] 选中元素:', elementId)
    }
  }

  handleElementMove(elementId: string, newXmm: number, newYmm: number): void {
    this.state.updateElement(elementId, { x: newXmm, y: newYmm })
    console.info('[EditorPage] 元素移动:', elementId, '→', newXmm, ',', newYmm)
  }

  handleElementResize(elementId: string, newWidthMm: number, newHeightMm: number): void {
    const el = this.getSelectedElement()
    if (el) {
      this.state.updateElement(elementId, { width: newWidthMm, height: newHeightMm })
      console.info('[EditorPage] 元素缩放:', elementId, '→', newWidthMm, 'x', newHeightMm)
    }
  }

  handleElementPropertyChange(elementId: string): void {
    const el = this.getSelectedElement()
    if (!el) {
      return
    }
    // 同步更新到 AppState，确保数据一致性
    this.state.updateElement(elementId, {
      x: el.x,
      y: el.y,
      width: el.width,
      height: el.height,
      strokeColor: el.strokeColor,
      strokeWidth: el.strokeWidth,
      fillColor: el.fillColor,
      strokeStyle: el.strokeStyle,
      textContent: el.textContent,
      fontColor: el.fontColor,
      fontFamily: el.fontFamily,
      fontSize: el.fontSize,
      fontWeight: el.fontWeight,
      fontStyle: el.fontStyle,
      textAlign: el.textAlign,
      letterSpacingMm: el.letterSpacingMm,
      lineSpacingMm: el.lineSpacingMm
    })
    // 触发当前页重新赋值，确保 PageCanvas 获取最新数据
    const currentIdx = this.currentPageIndex
    const currentPage = this.pages[currentIdx]
    // 创建新的 pages 数组引用（只替换当前页的位置）
    const newPages = [...this.pages]
    newPages[currentIdx] = currentPage
    this.pages = newPages
    this.dataSource.updateData(this.pages)
    // 强制触发 UI 重新渲染
    this.elementPropVersion++
    this.pageDataVersion++
    console.info('[EditorPage] 元素属性变更已同步:', elementId, '版本:', this.elementPropVersion)
  }

  handleElementClearSelection(): void {
    this.selectedElementId = ''
    this.isElementToolbarOpen = false
    this.state.setSelectedElement(undefined)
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

    if (this.isEditing) {
      // 进入编辑模式：保存当前视图模式并强制切换为单页模式
      this.previousViewMode = this.viewMode
      this.viewMode = 'single'
      this.isElementToolbarCollapsed = false
      console.info('[EditorPage] 进入编辑模式，强制切换为单页模式')
    } else {
      // 退出编辑模式：恢复之前的视图模式
      this.viewMode = this.previousViewMode
      this.selectedElementId = ''
      this.isElementToolbarOpen = false
      this.isElementToolbarCollapsed = false
      this.state.setSelectedElement(undefined)
      console.info('[EditorPage] 退出编辑模式，恢复视图模式:', this.viewMode)
    }

    promptAction.showToast({
      message: this.isEditing ? '进入编辑模式（单页）' : '退出编辑模式'
    })
    console.info('[EditorPage] 编辑模式:', this.isEditing)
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
    // 编辑模式下禁止切换视图模式
    if (this.isEditing) {
      promptAction.showToast({ message: '编辑模式下仅支持单页模式' })
      console.info('[EditorPage] 编辑模式下禁止切换视图模式')
      return
    }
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
      this.selectedElementId = ''
      this.isElementToolbarOpen = false
      this.state.setSelectedElement(undefined)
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

  handleSearch(): void {
    this.isSearchPanelOpen = true
  }

  handleCloseSearchPanel(): void {
    this.isSearchPanelOpen = false
    this.searchKeyword = ''
    this.searchResults = []
    this.currentSearchIndex = 0
    this.searchHighlightElementId = ''
    this.searchMatchStart = 0
    this.searchMatchEnd = 0
  }

  handleSearchKeywordChange(keyword: string): void {
    this.searchKeyword = keyword
    this.performSearch(keyword)
  }

  performSearch(keyword: string): void {
    const trimmedKeyword = keyword.trim()
    if (trimmedKeyword === '') {
      this.searchResults = []
      this.currentSearchIndex = 0
      this.searchHighlightElementId = ''
      this.searchMatchStart = 0
      this.searchMatchEnd = 0
      return
    }

    const lowerKeyword = trimmedKeyword.toLowerCase()
    const results: SearchResult[] = []

    for (let pageIdx = 0; pageIdx < this.pages.length; pageIdx++) {
      const page = this.pages[pageIdx]
      if (!page.elements) {
        continue
      }
      for (const element of page.elements) {
        const searchText = this.getElementSearchText(element)
        if (searchText === '') {
          continue
        }
        const lowerText = searchText.toLowerCase()
        let searchFrom = 0
        while (true) {
          const foundIdx = lowerText.indexOf(lowerKeyword, searchFrom)
          if (foundIdx === -1) {
            break
          }
          const result: SearchResult = {
            pageIndex: pageIdx,
            elementId: element.id,
            text: searchText,
            matchStart: foundIdx,
            matchEnd: foundIdx + trimmedKeyword.length
          }
          results.push(result)
          searchFrom = foundIdx + trimmedKeyword.length
        }
      }
    }

    this.searchResults = results
    this.currentSearchIndex = results.length > 0 ? 0 : 0
    if (results.length > 0) {
      this.jumpToSearchResult(0)
    } else {
      this.searchHighlightElementId = ''
    }
    console.info('[EditorPage] 搜索完成, 关键词:', trimmedKeyword, '匹配数:', results.length)
  }

  private getElementSearchText(element: ElementDTO): string {
    if (element.textContent && element.textContent !== '') {
      return element.textContent
    }
    if (element.content && element.content !== '') {
      return element.content
    }
    return ''
  }

  goToPrevResult(): void {
    if (this.searchResults.length === 0) {
      return
    }
    let newIndex = this.currentSearchIndex - 1
    if (newIndex < 0) {
      newIndex = this.searchResults.length - 1
    }
    this.currentSearchIndex = newIndex
    this.jumpToSearchResult(newIndex)
  }

  goToNextResult(): void {
    if (this.searchResults.length === 0) {
      return
    }
    let newIndex = this.currentSearchIndex + 1
    if (newIndex >= this.searchResults.length) {
      newIndex = 0
    }
    this.currentSearchIndex = newIndex
    this.jumpToSearchResult(newIndex)
  }

  private jumpToSearchResult(index: number): void {
    if (index < 0 || index >= this.searchResults.length) {
      return
    }
    const result = this.searchResults[index]
    this.searchHighlightElementId = result.elementId
    this.searchMatchStart = result.matchStart
    this.searchMatchEnd = result.matchEnd
    this.goToPage(result.pageIndex)
    console.info('[EditorPage] 跳转到搜索结果', index + 1, '/', this.searchResults.length,
      '页码:', result.pageIndex + 1, '元素:', result.elementId)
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
          onTogglePagePanel: () => { this.handleOpenPagePanel() },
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
                  Stack() {
                    PageCanvas({
                      page: page,
                      zoom: this.zoom,
                      pageIndex: index,
                      annotations: this.annotations.filter(a => a.pageIndex === index),
                      selectedAnnotationId: this.selectedAnnotationId,
                      selectedElementId: this.currentPageIndex === index ? this.selectedElementId : '',
                      translateX: this.translateX,
                      translateY: this.translateY,
                      annotationEnabled: !!this.selectedAnnotationType,
                      isEditing: this.isEditing && this.currentPageIndex === index,
                      forceRerenderVersion: this.elementPropVersion,
                      dataVersion: this.pageDataVersion,
                      searchHighlightElementId: this.searchHighlightElementId,
                      searchMatchStart: this.searchMatchStart,
                      searchMatchEnd: this.searchMatchEnd,
                      onElementClick: (elementId: string | null) => {
                        if (this.currentPageIndex === index) {
                          this.handleElementClick(elementId)
                        }
                      },
                      onElementMove: (id: string, x: number, y: number) => {
                        if (this.currentPageIndex === index) {
                          this.handleElementMove(id, x, y)
                        }
                      },
                      onElementResize: (id: string, w: number, h: number) => {
                        if (this.currentPageIndex === index) {
                          this.handleElementResize(id, w, h)
                        }
                      }
                    })
                      .width('100%')
                      .height(this.calcPageHeight(page))
                  }
                  .width('100%')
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
              this.selectedElementId = ''
              this.isElementToolbarOpen = false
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
            Stack() {
              PageCanvas({
                page: this.dataSource.getData(this.currentPageIndex),
                zoom: this.zoom,
                pageIndex: this.currentPageIndex,
                annotations: this.annotations.filter(a => a.pageIndex === this.currentPageIndex),
                selectedAnnotationId: this.selectedAnnotationId,
                selectedElementId: this.selectedElementId,
                translateX: this.translateX,
                translateY: this.translateY,
                annotationEnabled: !!this.selectedAnnotationType,
                isEditing: this.isEditing,
                forceRerenderVersion: this.elementPropVersion,
                dataVersion: this.pageDataVersion,
                searchHighlightElementId: this.searchHighlightElementId,
                searchMatchStart: this.searchMatchStart,
                searchMatchEnd: this.searchMatchEnd,
                onElementClick: (elementId: string | null) => {
                  this.handleElementClick(elementId)
                },
                onElementMove: (id: string, x: number, y: number) => {
                  this.handleElementMove(id, x, y)
                },
                onElementResize: (id: string, w: number, h: number) => {
                  this.handleElementResize(id, w, h)
                }
              })
                .width('100%')
                .height(this.calcPageHeight(this.dataSource.getData(this.currentPageIndex)))
            }
            .width('100%')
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
      }
      .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')

      // 搜索浮窗
      if (this.isSearchPanelOpen) {
        this.SearchPanel()
      }

      // 悬浮式编辑菜单栏（不占布局空间）
      if (this.isEditing && this.isElementToolbarOpen && this.selectedElementId) {
        Column() {
          // 收起/展开控制条
          Row() {
            Text(this.isElementToolbarCollapsed ? '▲ 展开' : '▼ 收起')
              .fontSize(12)
              .fontColor('#86909C')
              .width(60)
              .textAlign(TextAlign.Center)

            Text('元素编辑')
              .fontSize(13)
              .fontColor('#4E5969')
              .layoutWeight(1)

            Button() {
              Text(this.isElementToolbarCollapsed ? '▲' : '▼')
                .fontSize(12)
                .fontColor('#4E5969')
            }
            .type(ButtonType.Normal)
            .backgroundColor(Color.Transparent)
            .width(32)
            .height(24)
            .padding(0)
            .onClick(() => {
              this.isElementToolbarCollapsed = !this.isElementToolbarCollapsed
            })
          }
          .width('100%')
          .height(32)
          .padding({ left: 12, right: 8 })
          .justifyContent(FlexAlign.Center)

          // 展开时显示工具栏内容
          if (!this.isElementToolbarCollapsed) {
            if (this.getSelectedElement()) {
              ElementEditToolbar({
                element: this.getSelectedElement() as ElementDTO,
                onElementPropertyChange: (elementId: string) => {
                  this.handleElementPropertyChange(elementId)
                }
              })
                .width('100%')
                .layoutWeight(1)
            }
          }
        }
        .width('100%')
        .height(this.isElementToolbarCollapsed ? 32 : '35%')
        .backgroundColor('#FFFFFF')
        .borderRadius({ topLeft: 16, topRight: 16 })
        .shadow({ radius: 12, color: '#33000000', offsetY: -4 })
        .position({ x: 0, y: '100%' })
        .translate({ x: 0, y: this.isElementToolbarCollapsed ? '-100%' : '-100%' })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))
      }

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

      if (this.isPagePanelOpen) {
        PagePanel({
          pages: this.pages,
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

  @Builder
  SearchPanel() {
    Row() {
      Row() {
        Image($r('app.media.ic_search'))
          .width(18)
          .height(18)
          .fillColor('#86909C')
          .margin({ right: 8 })

        TextInput({ placeholder: '搜索文字内容', text: this.searchKeyword })
          .layoutWeight(1)
          .fontSize(14)
          .fontColor('#1F2329')
          .placeholderColor('#C9CDD4')
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .onChange((value: string) => {
            this.handleSearchKeywordChange(value)
          })
          .onSubmit(() => {
            console.info('[EditorPage] 搜索提交')
          })

        if (this.searchKeyword.length > 0) {
          Button() {
            Text('✕')
              .fontSize(12)
              .fontColor('#86909C')
          }
          .width(20)
          .height(20)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .margin({ left: 4 })
          .onClick(() => {
            this.handleSearchKeywordChange('')
          })
        }
      }
      .layoutWeight(1)
      .height(32)
      .padding({ left: 10, right: 10 })
      .backgroundColor('#F2F3F5')
      .borderRadius(16)
      .alignItems(VerticalAlign.Center)

      if (this.searchResults.length > 0) {
        Text((this.currentSearchIndex + 1) + '/' + this.searchResults.length)
          .fontSize(13)
          .fontColor('#4E5969')
          .margin({ left: 12, right: 8 })
          .width(50)
          .textAlign(TextAlign.Center)

        Button() {
          Text('▲')
            .fontSize(10)
            .fontColor('#4E5969')
        }
        .width(28)
        .height(28)
        .backgroundColor(Color.Transparent)
        .borderRadius(14)
        .padding(0)
        .enabled(this.searchResults.length > 0)
        .margin({ right: 4 })
        .onClick(() => {
          this.goToPrevResult()
        })

        Button() {
          Text('▼')
            .fontSize(10)
            .fontColor('#4E5969')
        }
        .width(28)
        .height(28)
        .backgroundColor(Color.Transparent)
        .borderRadius(14)
        .padding(0)
        .enabled(this.searchResults.length > 0)
        .margin({ right: 8 })
        .onClick(() => {
          this.goToNextResult()
        })
      } else if (this.searchKeyword.trim().length > 0) {
        Text('无结果')
          .fontSize(13)
          .fontColor('#86909C')
          .margin({ left: 12, right: 12 })
      }

      Button() {
        Text('✕')
          .fontSize(14)
          .fontColor('#4E5969')
      }
      .width(32)
      .height(32)
      .backgroundColor(Color.Transparent)
      .borderRadius(16)
      .padding(0)
      .onClick(() => {
        this.handleCloseSearchPanel()
      })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .backgroundColor('#FFFFFF')
    .shadow({ radius: 8, color: '#1A000000', offsetY: 2 })
    .position({ x: 0, top: 48 })
    .alignItems(VerticalAlign.Center)
  }
}