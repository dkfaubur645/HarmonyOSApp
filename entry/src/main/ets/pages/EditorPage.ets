import { AppState } from '../store/AppState'
import { router, promptAction } from '@kit.ArkUI'
import { mmToPx } from '../utils/CoordinateUtil'
import {
  PageDTO,
  AnnotationDTO,
  AnnotationReplyDTO,
  AnnotationType as OfdAnnotationType,
  OfdDocumentDTO,
  SignatureVerifyResult,
  ElementDTO,
  OutlineItem,
  SearchResult
} from '../model/OfdTypes'
import { PageCanvas } from '../components/PageCanvas'
import { PdfViewer } from '../components/PdfViewer'
import { Toolbar } from '../components/Toolbar'
import { AnnotationPanel } from '../components/AnnotationPanel'
import { AnnotationToolbar } from '../components/AnnotationToolbar'
import { AnnotationToolConfig } from '../model/AnnotationUiTypes'
import { OfdAnnotationApiAdapter } from '../api/OfdAnnotationApiAdapter'
import { AnnotationManager } from '../business/AnnotationManager'
import { AnnotationFactory } from '../business/AnnotationFactory'
import {
  AnnotationDraftOptions,
  AnnotationLinkType,
  AnnotationPoint,
  AnnotationType
} from '../model/AnnotationTypes'
import { ExportManager } from '../business/ExportManager'
import { OfdApi } from '../api/OfdApi'
import { createTempFilePath, getBaseName, saveArrayBufferToFile } from '../utils/FileUtil'
import picker from '@ohos.file.picker'
import { common } from '@kit.AbilityKit'
import { AnnotationReplyPanel } from '../components/AnnotationReplyPanel'
import { AnnotationInputPanel } from '../components/AnnotationInputPanel'
import { StampPickerPanel } from '../components/StampPickerPanel'
import { StampCatalog, StampTemplate } from '../model/StampTypes'
import { DocumentAction, DocumentActionPanel } from '../components/DocumentActionPanel'
import { DocumentManager } from '../business/DocumentManager'
import {
  ConvertibleDocumentFormat,
  ExportConvertRequest,
  ExportConvertResult
} from '../model/ExportConvertTypes'
import { DocumentBinaryResult, DocumentFileInput } from '../model/DocumentToolTypes'
import {
  OfdWatermarkRequest,
  ProtectedDocumentInput,
  ProtectedDocumentResult,
  SignGmRequest
} from '../model/SignWatermarkTypes'
import { OutlinePanel } from '../components/OutlinePanel'
import { PagePanel } from '../components/PagePanel'
import { EditToolbar } from '../components/EditToolbar'
import { EditToolItem } from '../model/EditToolTypes'

class PendingAnnotationDraft {
  type: OfdAnnotationType = AnnotationType.TEXTBOX
  pageIndex: number = 0
  x: number = 0
  y: number = 0
  width: number = 0
  height: number = 0
  points: AnnotationPoint[] = []
}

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

  updateData(data: PageDTO[]): void {
    this.dataArray = data
    if (this.listener !== null) {
      this.listener.onDataReloaded()
    }
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listener = listener
  }

  unregisterDataChangeListener(): void {
    this.listener = null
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
  @State editHorizontalPosition: number = 0
  @State selectedElementId: string = ''
  @State elementDataVersion: number = 0
  @State viewMode: 'single' | 'continuous' = 'continuous'
  @State selectedAnnotationType: string = ''
  @State annotations: AnnotationDTO[] = []
  @State replies: AnnotationReplyDTO[] = []
  @State selectedAnnotationId: string = ''
  @State isAnnotationPanelOpen: boolean = false
  @State isAnnotationToolbarOpen: boolean = false
  @State isReplyPanelOpen: boolean = false
  @State replyAnnotationId: string = ''
  @State isReplyLoading: boolean = false
  @State isAnnotationInputOpen: boolean = false
  @State isStampPickerOpen: boolean = false
  @State selectedStampId: string = StampCatalog.defaultStamp().id
  @State annotationInputTitle: string = '批注内容'
  @State annotationInputPlaceholder: string = '请输入内容'
  @State isDocumentActionPanelOpen: boolean = false
  @State isWatermarkInputOpen: boolean = false
  @State isDocumentPageInputOpen: boolean = false
  @State isSignaturePlacementMode: boolean = false
  @State isSignatureSubmitting: boolean = false
  @State documentPageInputMode: string = ''
  @State isHighFidelityPreview: boolean = false
  @State isOutlinePanelOpen: boolean = false
  @State isPagePanelOpen: boolean = false
  @State isSearchPanelOpen: boolean = false
  @State searchKeyword: string = ''
  @State searchResults: SearchResult[] = []
  @State currentSearchIndex: number = 0
  @State searchHighlightElementId: string = ''
  @State searchHighlightPageIndex: number = -1
  @State pages: PageDTO[] = []
  @State outlines: OutlineItem[] = []
  @State annotationToolConfig: AnnotationToolConfig = new AnnotationToolConfig()
  private dataSource: PageDataSource = new PageDataSource([])
  private annotationManager: AnnotationManager | undefined = undefined
  private exportManager: ExportManager = new ExportManager(new OfdApi())
  private documentManager: DocumentManager = new DocumentManager()
  private pendingAnnotationCreates: Promise<void>[] = []
  private pendingAnnotationDraft: PendingAnnotationDraft = new PendingAnnotationDraft()
  private movingAnnotationId: string = ''
  private movingAnnotationOriginal: AnnotationDTO | undefined = undefined
  private pendingWatermarkFile: DocumentFileInput = new DocumentFileInput('', '')
  private pendingExtractPdfFile: DocumentFileInput = new DocumentFileInput('', '')
  private pendingSignDocument: DocumentFileInput = new DocumentFileInput('', '')
  private pendingSignSeal: DocumentFileInput = new DocumentFileInput('', '')

  // List 的滚动控制器
  private listScroller: Scroller = new Scroller()

  aboutToAppear(): void {
    this.title = this.state.title
    this.pageCount = this.state.pages.length
    this.currentPageIndex = this.state.currentPageIndex
    this.pages = [...this.state.pages]
    this.outlines = [...this.state.outlines]
    this.dataSource = new PageDataSource(this.state.pages)
    this.isHighFidelityPreview =
      this.state.documentType === 'PDF' || this.state.pdfBase64.length > 0
    this.initAnnotations()
    this.initRemoteAnnotations()
    console.info('[EditorPage] 进入编辑器，文档: ' + this.title + ', 页数: ' + this.pageCount)
  }

  private initRemoteAnnotations(): void {
    if (this.state.fileId.trim().length === 0) {
      this.state.errorMessage = '缺少文档 fileId，无法加载服务器批注'
      console.warn('[EditorPage] ' + this.state.errorMessage)
      return
    }
    this.annotationManager = new AnnotationManager(
      new OfdAnnotationApiAdapter(),
      this.state.fileId,
      this.state)
    this.loadRemoteAnnotations()
  }

  private async loadRemoteAnnotations(): Promise<void> {
    if (this.annotationManager === undefined) {
      return
    }

    this.state.isLoading = true
    this.state.errorMessage = ''
    try {
      this.annotations = await this.annotationManager.loadAllAnnotations()
      this.replies = await this.annotationManager.loadAllReplies()
      console.info('[EditorPage] 服务器批注加载完成，批注数: ' +
        String(this.annotations.length) + '，回复数: ' + String(this.replies.length))
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      this.state.errorMessage = '加载服务器批注失败: ' + message
      console.error('[EditorPage] ' + this.state.errorMessage)
    } finally {
      this.state.isLoading = false
    }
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
  // Toolbar 事件处理
  // ============================================================

  handleZoomIn(): void {
    this.zoom = Math.min(3.0, this.zoom + 0.25)
    console.info('[EditorPage] 缩放: ' + (this.zoom * 100).toFixed(0) + '%')
  }

  handleZoomOut(): void {
    this.zoom = Math.max(0.5, this.zoom - 0.25)
    if (this.zoom <= 1.0) {
      this.editHorizontalPosition = 0
    }
    console.info('[EditorPage] 缩放: ' + (this.zoom * 100).toFixed(0) + '%')
  }

  handleResetZoom(): void {
    this.zoom = 1.0
    this.editHorizontalPosition = 0
    console.info('[EditorPage] 重置缩放')
  }

  private async handleToggleEdit(): Promise<void> {
    if (this.state.documentType === 'PDF') {
      promptAction.showToast({ message: 'PDF 当前仅支持阅读和批注' })
      return
    }

    if (!this.isEditing) {
      this.isEditing = true
      this.editHorizontalPosition = 0
      this.selectedElementId = ''
      this.isHighFidelityPreview = false
      promptAction.showToast({ message: '已进入正文结构编辑模式' })
      return
    }

    this.isEditing = false
    this.editHorizontalPosition = 0
    this.selectedElementId = ''
    this.state.setSelectedElement(undefined)
    try {
      await this.documentManager.prepareHighFidelityPreview()
      this.isHighFidelityPreview = true
      promptAction.showToast({ message: '已返回高保真阅读与批注模式' })
    } catch (error) {
      this.isHighFidelityPreview = false
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '高保真预览失败，继续使用 Canvas: ' + message })
    }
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
    if (this.selectedAnnotationType === type) {
      this.selectedAnnotationType = ''
      this.isAnnotationToolbarOpen = false
    } else {
      const restoredType: OfdAnnotationType =
        this.selectedAnnotationType === '' ? this.annotationToolConfig.type : type as OfdAnnotationType
      this.selectedAnnotationType = restoredType
      this.isAnnotationToolbarOpen = true
      this.annotationToolConfig.type = restoredType
    }
    console.info('[EditorPage] 选择标注类型:', type, '当前选中:', this.selectedAnnotationType)
  }

  handleAnnotationConfigChange(config: AnnotationToolConfig): void {
    this.annotationToolConfig = config
    this.selectedAnnotationType = config.type
    console.info('[EditorPage] 批注配置更新:', config)
  }

  handleOpenStampPicker(): void {
    this.isStampPickerOpen = true
  }

  handleStampSelected(stamp: StampTemplate): void {
    this.selectedStampId = stamp.id
    this.annotationToolConfig = new AnnotationToolConfig(
      AnnotationType.STAMP, stamp.color, this.annotationToolConfig.lineWidth,
      this.annotationToolConfig.opacity)
    this.selectedAnnotationType = AnnotationType.STAMP
    this.isAnnotationToolbarOpen = true
    this.isStampPickerOpen = false
  }

  handleAnnotationGesture(pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]): void {
    console.info('[EditorPage] 批注手势坐标，页码: ' + String(pageIndex) +
      '，起点(mm): (' + startX.toFixed(2) + ', ' + startY.toFixed(2) +
      ')，终点(mm): (' + endX.toFixed(2) + ', ' + endY.toFixed(2) + ')')
    const x: number = Math.min(startX, endX)
    const y: number = Math.min(startY, endY)
    const width: number = Math.abs(endX - startX)
    const height: number = Math.abs(endY - startY)
    if (this.annotationToolConfig.type === AnnotationType.STAMP) {
      this.createStampAnnotation(pageIndex, startX, startY, x, y, width, height)
      return
    }
    if (width < 0.5 || height < 0.5) {
      console.warn('[EditorPage] 矩形批注尺寸过小，已忽略')
      return
    }

    if (this.needsAnnotationInput(this.annotationToolConfig.type)) {
      this.openAnnotationInput(
        this.annotationToolConfig.type, pageIndex, x, y, width, height, points)
      return
    }
    this.createDragAnnotation(pageIndex, x, y, width, height, points)
  }

  private createStampAnnotation(pageIndex: number, startX: number, startY: number,
    dragX: number, dragY: number, dragWidth: number, dragHeight: number): void {
    const stamp: StampTemplate = StampCatalog.findById(this.selectedStampId)
    const isClick: boolean = dragWidth < 0.5 || dragHeight < 0.5
    const width: number = isClick ? 38 : dragWidth
    const height: number = isClick ? 12 : dragHeight
    const x: number = isClick ? Math.max(0, startX - width / 2) : dragX
    const y: number = isClick ? Math.max(0, startY - height / 2) : dragY
    const options: AnnotationDraftOptions = this.currentAnnotationOptions()
    options.color = stamp.color
    options.strokeColor = stamp.color
    options.opacity = this.annotationToolConfig.opacity
    options.stampBase64 = stamp.imageBase64
    this.createAnnotationWithOptions(
      AnnotationType.STAMP, pageIndex, x, y, width, height, options)
  }

  private needsAnnotationInput(type: OfdAnnotationType): boolean {
    return type === AnnotationType.REPLACE ||
      type === AnnotationType.TEXTBOX ||
      type === AnnotationType.STICKYNOTE ||
      type === AnnotationType.LINK
  }

  private currentAnnotationOptions(): AnnotationDraftOptions {
    return {
      color: this.annotationToolConfig.color,
      strokeColor: this.annotationToolConfig.color,
      lineWidth: this.annotationToolConfig.lineWidth,
      opacity: this.annotationToolConfig.opacity
    }
  }

  private createDragAnnotation(pageIndex: number, x: number, y: number, width: number,
    height: number, points: AnnotationPoint[]): void {
    const options: AnnotationDraftOptions = this.currentAnnotationOptions()
    if (this.annotationToolConfig.type === AnnotationType.FREEHAND) {
      options.points = points
    } else if (this.annotationToolConfig.type === AnnotationType.ARROW && points.length >= 2) {
      options.points = [points[0], points[points.length - 1]]
    }
    this.createAnnotationWithOptions(
      this.annotationToolConfig.type, pageIndex, x, y, width, height, options)
  }

  private createAnnotationWithOptions(type: OfdAnnotationType, pageIndex: number, x: number,
    y: number, width: number, height: number, options: AnnotationDraftOptions): void {
    try {
      const request: AnnotationDTO = AnnotationFactory.create(
        type, pageIndex, x, y, width, height, options)
      const preview: AnnotationDTO = AnnotationFactory.create(
        type, pageIndex, x, y, width, height, options)
      preview.id = 'local-annotation-' + String(Date.now())
      this.annotations = [...this.annotations, preview]
      this.selectedAnnotationId = preview.id
      const pendingCreate: Promise<void> = this.submitCreatedAnnotation(preview.id, request)
      this.pendingAnnotationCreates.push(pendingCreate)
    } catch (error) {
      this.handleAnnotationCreateError('', error)
    }
  }

  private openAnnotationInput(type: OfdAnnotationType, pageIndex: number, x: number, y: number,
    width: number, height: number, points: AnnotationPoint[]): void {
    this.pendingAnnotationDraft.type = type
    this.pendingAnnotationDraft.pageIndex = pageIndex
    this.pendingAnnotationDraft.x = x
    this.pendingAnnotationDraft.y = y
    this.pendingAnnotationDraft.width = width
    this.pendingAnnotationDraft.height = height
    this.pendingAnnotationDraft.points = points.slice()
    if (type === AnnotationType.LINK) {
      this.annotationInputTitle = '创建链接批注'
      this.annotationInputPlaceholder = '请输入完整网址，例如 https://example.com'
    } else if (type === AnnotationType.REPLACE) {
      this.annotationInputTitle = '替换内容'
      this.annotationInputPlaceholder = '请输入替换后的文字'
    } else if (type === AnnotationType.STICKYNOTE) {
      this.annotationInputTitle = '便签内容'
      this.annotationInputPlaceholder = '请输入便签内容'
    } else {
      this.annotationInputTitle = '文本框内容'
      this.annotationInputPlaceholder = '请输入文字'
    }
    this.isAnnotationInputOpen = true
  }

  private closeAnnotationInput(): void {
    this.isAnnotationInputOpen = false
  }

  private submitAnnotationInput(value: string): void {
    const draft: PendingAnnotationDraft = this.pendingAnnotationDraft
    const options: AnnotationDraftOptions = this.currentAnnotationOptions()
    if (draft.type === AnnotationType.LINK) {
      options.actionType = AnnotationLinkType.URI
      options.uri = value
    } else {
      options.content = value
    }
    this.isAnnotationInputOpen = false
    this.createAnnotationWithOptions(
      draft.type, draft.pageIndex, draft.x, draft.y, draft.width, draft.height, options)
  }

  private async submitCreatedAnnotation(previewId: string, request: AnnotationDTO): Promise<void> {
    if (this.annotationManager === undefined) {
      this.handleAnnotationCreateError(previewId, new Error('批注管理器尚未初始化'))
      return
    }
    try {
      const created: AnnotationDTO = await this.annotationManager.createAnnotation(request)
      this.annotations = this.annotations.map((item: AnnotationDTO) =>
        item.id === previewId ? created : item)
      this.selectedAnnotationId = created.id || ''
      this.state.errorMessage = ''
      console.info('[EditorPage] 服务器批注创建成功: ' + this.selectedAnnotationId)
    } catch (error) {
      this.handleAnnotationCreateError(previewId, error)
    }
  }

  private handleAnnotationCreateError(previewId: string, error: Object): void {
    if (previewId !== '') {
      this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== previewId)
    }
    if (this.selectedAnnotationId === previewId) {
      this.selectedAnnotationId = ''
    }
    const message: string = error instanceof Error ? error.message : String(error)
    this.state.errorMessage = '创建批注失败: ' + message
    console.error('[EditorPage] ' + this.state.errorMessage)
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

  handleAnnotationMove(annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number, finished: boolean): void {
    if (this.movingAnnotationId !== annotationId || this.movingAnnotationOriginal === undefined) {
      const current: AnnotationDTO | undefined =
        this.annotations.find((item: AnnotationDTO) => item.id === annotationId)
      if (current === undefined) {
        return
      }
      this.movingAnnotationId = annotationId
      this.movingAnnotationOriginal =
        JSON.parse(JSON.stringify(current)) as AnnotationDTO
    }
    const original: AnnotationDTO = this.movingAnnotationOriginal
    const moved: AnnotationDTO =
      this.translateAnnotation(original, pageIndex, deltaX, deltaY)
    this.annotations = this.annotations.map((item: AnnotationDTO) =>
      item.id === annotationId ? moved : item)
    this.selectedAnnotationId = annotationId
    if (!finished) {
      return
    }
    this.movingAnnotationId = ''
    this.movingAnnotationOriginal = undefined
    if (Math.abs(moved.x - original.x) < 0.01 &&
      Math.abs(moved.y - original.y) < 0.01) {
      return
    }
    this.persistMovedAnnotation(original, moved)
  }

  private translateAnnotation(annotation: AnnotationDTO, pageIndex: number,
    deltaX: number, deltaY: number): AnnotationDTO {
    const moved: AnnotationDTO =
      JSON.parse(JSON.stringify(annotation)) as AnnotationDTO
    const page: PageDTO | undefined = this.state.pages[pageIndex]
    const pageWidth: number = page === undefined ? 210 : page.width
    const pageHeight: number = page === undefined ? 297 : page.height
    const maxX: number = Math.max(0, pageWidth - Math.abs(annotation.width))
    const maxY: number = Math.max(0, pageHeight - Math.abs(annotation.height))
    moved.x = Math.max(0, Math.min(maxX, annotation.x + deltaX))
    moved.y = Math.max(0, Math.min(maxY, annotation.y + deltaY))
    const appliedDeltaX: number = moved.x - annotation.x
    const appliedDeltaY: number = moved.y - annotation.y
    moved.pathPoints = this.translateAnnotationPath(
      annotation.pathPoints, appliedDeltaX, appliedDeltaY)
    return moved
  }

  private translateAnnotationPath(pathPoints: string | undefined,
    deltaX: number, deltaY: number): string | undefined {
    // 服务端可能为没有路径数据的批注返回 null；运行时先判断实际类型，
    // 避免矩形、图章等批注拖动时读取 null.length 导致应用崩溃。
    if (typeof pathPoints !== 'string' || pathPoints.length === 0) {
      return undefined
    }
    try {
      const points: number[][] = JSON.parse(pathPoints) as number[][]
      const translated: number[][] = []
      points.forEach((point: number[]) => {
        if (point.length >= 2) {
          translated.push([point[0] + deltaX, point[1] + deltaY])
        }
      })
      return JSON.stringify(translated)
    } catch (error) {
      return pathPoints
    }
  }

  private async persistMovedAnnotation(original: AnnotationDTO,
    moved: AnnotationDTO): Promise<void> {
    if (moved.id === undefined || moved.id.startsWith('local-annotation-') ||
      this.annotationManager === undefined) {
      this.annotations = this.annotations.map((item: AnnotationDTO) =>
        item.id === moved.id ? original : item)
      promptAction.showToast({ message: '批注正在保存，请稍后再移动' })
      return
    }
    try {
      const updated: AnnotationDTO =
        await this.annotationManager.updateAnnotation(moved.id, moved)
      this.annotations = this.annotations.map((item: AnnotationDTO) =>
        item.id === updated.id ? updated : item)
      promptAction.showToast({ message: '批注位置已更新' })
    } catch (error) {
      this.annotations = this.annotations.map((item: AnnotationDTO) =>
        item.id === moved.id ? original : item)
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '移动批注失败: ' + message })
      console.error('[EditorPage] 移动批注失败: ' + message)
    }
  }

  handleToggleHidden(annotation: AnnotationDTO, hidden: boolean): void {
    this.updateAnnotationHidden(annotation, hidden)
  }

  handleDeleteAnnotation(annotation: AnnotationDTO): void {
    this.deleteAnnotationFromServer(annotation)
  }

  private async updateAnnotationHidden(annotation: AnnotationDTO, hidden: boolean): Promise<void> {
    if (annotation.id === undefined || this.annotationManager === undefined) {
      promptAction.showToast({ message: '批注尚未同步到服务器，无法修改' })
      return
    }
    try {
      const request: AnnotationDTO = JSON.parse(JSON.stringify(annotation)) as AnnotationDTO
      request.hidden = hidden
      const updated: AnnotationDTO =
        await this.annotationManager.updateAnnotation(annotation.id, request)
      this.annotations = this.annotations.map((item: AnnotationDTO) =>
        item.id === updated.id ? updated : item)
      promptAction.showToast({ message: hidden ? '已隐藏批注' : '已显示批注' })
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '修改批注失败: ' + message })
      console.error('[EditorPage] 修改批注显示状态失败: ' + message)
    }
  }

  private async deleteAnnotationFromServer(annotation: AnnotationDTO): Promise<void> {
    if (annotation.id === undefined || this.annotationManager === undefined) {
      promptAction.showToast({ message: '批注尚未同步到服务器，无法删除' })
      return
    }
    const annotationId: string = annotation.id
    try {
      await this.annotationManager.deleteAnnotation(annotationId)
      this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotationId)
      this.replies = this.replies.filter((reply: AnnotationReplyDTO) =>
        reply.annotationId !== annotationId)
      if (this.selectedAnnotationId === annotationId) {
        this.selectedAnnotationId = ''
      }
      promptAction.showToast({ message: '已删除批注' })
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '删除批注失败: ' + message })
      console.error('[EditorPage] 删除批注失败: ' + message)
    }
  }

  handleOpenReplies(annotation: AnnotationDTO): void {
    if (annotation.id === undefined || this.annotationManager === undefined) {
      promptAction.showToast({ message: '批注尚未同步到服务器，无法回复' })
      return
    }
    this.replyAnnotationId = annotation.id
    this.isAnnotationPanelOpen = false
    this.isReplyPanelOpen = true
    this.loadAnnotationReplies(annotation.id)
  }

  private async loadAnnotationReplies(annotationId: string): Promise<void> {
    if (this.annotationManager === undefined) {
      return
    }
    this.isReplyLoading = true
    try {
      await this.annotationManager.loadReplies(annotationId)
      this.replies = this.annotationManager.getReplies()
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '加载回复失败: ' + message })
      console.error('[EditorPage] 加载回复失败: ' + message)
    } finally {
      this.isReplyLoading = false
    }
  }

  private handleCloseReplyPanel(): void {
    this.isReplyPanelOpen = false
    this.replyAnnotationId = ''
  }

  private handleSubmitReply(replyId: string, content: string): void {
    this.submitReply(replyId, content)
  }

  private async submitReply(replyId: string, content: string): Promise<void> {
    if (this.annotationManager === undefined || this.replyAnnotationId.length === 0) {
      return
    }
    try {
      if (replyId.length === 0) {
        await this.annotationManager.createReply(
          this.replyAnnotationId, { content: content, author: '用户' })
        promptAction.showToast({ message: '回复已发送' })
      } else {
        const existing: AnnotationReplyDTO | undefined =
          this.replies.find((reply: AnnotationReplyDTO) => reply.id === replyId)
        await this.annotationManager.updateReply(
          this.replyAnnotationId, replyId,
          { content: content, author: existing?.author || '用户' })
        promptAction.showToast({ message: '回复已修改' })
      }
      this.replies = this.annotationManager.getReplies()
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '回复操作失败: ' + message })
      console.error('[EditorPage] 回复操作失败: ' + message)
    }
  }

  private handleDeleteReply(reply: AnnotationReplyDTO): void {
    this.deleteReplyFromServer(reply)
  }

  private async deleteReplyFromServer(reply: AnnotationReplyDTO): Promise<void> {
    if (this.annotationManager === undefined || reply.id === undefined ||
      this.replyAnnotationId.length === 0) {
      return
    }
    try {
      await this.annotationManager.deleteReply(this.replyAnnotationId, reply.id)
      this.replies = this.annotationManager.getReplies()
      promptAction.showToast({ message: '回复已删除' })
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '删除回复失败: ' + message })
      console.error('[EditorPage] 删除回复失败: ' + message)
    }
  }

  handleSave(): void {
    this.saveDocumentWithAnnotations()
  }

  private async saveDocumentWithAnnotations(): Promise<void> {
    if (this.state.fileId.trim().length === 0) {
      promptAction.showToast({ message: '当前文档尚未解析，无法保存' })
      return
    }
    promptAction.showToast({ message: '正在生成带批注的 OFD...' })
    try {
      await this.waitForAnnotationCreates()
      await this.verifyServerAnnotationsBeforeExport()
      const data: ArrayBuffer = await this.exportManager.exportWithAnnotations(this.state.fileId)
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions()
      saveOptions.newFileNames = [this.savedOfdFileName()]
      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker()
      const uris: string[] = await documentPicker.save(saveOptions)
      if (uris.length === 0) {
        promptAction.showToast({ message: '已取消保存' })
        return
      }
      await saveArrayBufferToFile(uris[0], data)
      promptAction.showToast({ message: '带批注的 OFD 已保存' })
      console.info('[EditorPage] 带批注文档保存成功: ' + uris[0])
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '保存失败: ' + message })
      console.error('[EditorPage] 保存失败: ' + message)
    }
  }

  private async waitForAnnotationCreates(): Promise<void> {
    if (this.pendingAnnotationCreates.length === 0) {
      return
    }
    const pending: Promise<void>[] = this.pendingAnnotationCreates.slice()
    await Promise.all(pending)
    this.pendingAnnotationCreates = []
  }

  private async verifyServerAnnotationsBeforeExport(): Promise<void> {
    if (this.annotationManager === undefined) {
      throw new Error('批注管理器尚未初始化')
    }
    const expectedIds: string[] = this.annotations
      .filter((item: AnnotationDTO) => item.id !== undefined && !item.id.startsWith('local-'))
      .map((item: AnnotationDTO) => item.id || '')
    const confirmed: AnnotationDTO[] = await this.annotationManager.loadAllAnnotations()
    const confirmedIds: string[] = confirmed.map((item: AnnotationDTO) => item.id || '')
    const missingIds: string[] = expectedIds.filter((id: string) => confirmedIds.indexOf(id) < 0)
    if (missingIds.length > 0) {
      throw new Error('服务器尚未保存当前批注，请稍后重试')
    }
    this.annotations = confirmed
    console.info('[EditorPage] 导出前服务器批注确认完成，数量: ' + String(confirmed.length))
  }

  private savedOfdFileName(): string {
    let fileName: string = this.title.trim().length > 0 ? this.title.trim() : 'document'
    fileName = fileName.replace(/[\\/:*?"<>|]/g, '_')
    if (!fileName.toLowerCase().endsWith('.ofd')) {
      fileName += '_annotated.ofd'
    }
    return fileName
  }

  handleExport(): void {
    this.isDocumentActionPanelOpen = true
  }

  private closeDocumentActionPanel(): void {
    this.isDocumentActionPanelOpen = false
  }

  private handleDocumentAction(action: string): void {
    this.executeDocumentAction(action)
  }

  private async executeDocumentAction(action: string): Promise<void> {
    try {
      switch (action) {
        case DocumentAction.TO_PDF:
          await this.convertSelectedFile('PDF')
          break
        case DocumentAction.TO_WORD:
          await this.convertCurrentOfdOrSelect('WORD')
          break
        case DocumentAction.TO_PPT:
          await this.convertCurrentOfdOrSelect('PPT')
          break
        case DocumentAction.TO_HTML:
          await this.convertSelectedFile('HTML')
          break
        case DocumentAction.TO_TEXT:
          await this.convertSelectedFile('TEXT')
          break
        case DocumentAction.MERGE_OFD:
          await this.mergeSelectedFiles(true)
          break
        case DocumentAction.MERGE_PDF:
          await this.mergeSelectedFiles(false)
          break
        case DocumentAction.SPLIT_OFD:
          this.prepareSplitCurrentOfd()
          break
        case DocumentAction.PAGE_COUNT:
          promptAction.showToast({ message: '当前 OFD 共 ' + String(this.pageCount) + ' 页' })
          break
        case DocumentAction.EXTRACT_PDF:
          await this.prepareExtractPdfPages()
          break
        case DocumentAction.VERIFY:
          await this.verifySelectedOfd()
          break
        case DocumentAction.SIGN:
          await this.signSelectedOfd()
          break
        case DocumentAction.WATERMARK:
          await this.prepareWatermark()
          break
        default:
          break
      }
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '操作失败: ' + message })
      console.error('[EditorPage] 文档工具操作失败: ' + message)
    }
  }

  private async selectDocumentFiles(maxCount: number): Promise<DocumentFileInput[]> {
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions()
    options.maxSelectNumber = maxCount
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker()
    const uris: string[] = await documentPicker.select(options)
    const files: DocumentFileInput[] = []
    uris.forEach((uri: string) => files.push(new DocumentFileInput(uri, this.fileNameFromUri(uri))))
    return files
  }

  private fileNameFromUri(uri: string): string {
    const cleanUri: string = uri.split('?')[0]
    const index: number = cleanUri.lastIndexOf('/')
    const fileName: string = index >= 0 ? cleanUri.substring(index + 1) : cleanUri
    return fileName || 'selected-file'
  }

  private sourceFormat(fileName: string): ConvertibleDocumentFormat {
    return fileName.toLowerCase().endsWith('.pdf') ? 'PDF' : 'OFD'
  }

  private async convertSelectedFile(target: ConvertibleDocumentFormat): Promise<void> {
    const files: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (files.length === 0) {
      return
    }
    const file: DocumentFileInput = files[0]
    const source: ConvertibleDocumentFormat = this.sourceFormat(file.fileName)
    promptAction.showToast({ message: '正在将 ' + source + ' 转换为 ' + target + '，请稍候' })
    console.info('[EditorPage] 开始格式转换: ' + source + ' -> ' + target + '，文件: ' + file.fileName)
    const result: ExportConvertResult = await this.exportManager.convert(
      new ExportConvertRequest(file.fileUri, file.fileName, source, target))
    console.info('[EditorPage] 格式转换完成，大小: ' + String(result.data.byteLength))
    await this.saveGeneratedFile(result.fileName, result.data)
  }

  /**
   * 与 Web 端保持一致：当前已打开 OFD 时，先导出包含最新批注的 OFD，
   * 再把该临时文件交给 Word/PPT 转换接口；没有当前 OFD 时才让用户选文件。
   */
  private async convertCurrentOfdOrSelect(target: 'WORD' | 'PPT'): Promise<void> {
    if (this.state.documentType !== 'OFD' || this.state.fileId.trim().length === 0) {
      await this.convertSelectedFile(target)
      return
    }

    promptAction.showToast({
      message: target === 'WORD' ?
        '正在准备当前OFD并转换为Word，请稍候' :
        '正在准备当前OFD并转换为PPT，请稍候'
    })
    await this.waitForAnnotationCreates()
    await this.verifyServerAnnotationsBeforeExport()

    const latestOfd: ArrayBuffer =
      await this.exportManager.exportWithAnnotations(this.state.fileId)
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
    const ofdFileName: string = this.savedOfdFileName()
    const temporaryUri: string =
      createTempFilePath(getBaseName(ofdFileName), 'ofd', context.cacheDir)
    await saveArrayBufferToFile(temporaryUri, latestOfd)

    const result: ExportConvertResult = await this.exportManager.convert(
      new ExportConvertRequest(temporaryUri, ofdFileName, 'OFD', target))
    console.info('[EditorPage] 当前OFD转换完成: OFD -> ' + target +
      '，大小: ' + String(result.data.byteLength))
    await this.saveGeneratedFile(result.fileName, result.data)
  }

  private async selectTwoMergeFiles(ofd: boolean): Promise<DocumentFileInput[]> {
    const fileType: string = ofd ? 'OFD' : 'PDF'
    promptAction.showToast({ message: '请选择第一个 ' + fileType + ' 文件' })
    const first: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (first.length === 0) {
      return []
    }
    promptAction.showToast({ message: '请选择第二个 ' + fileType + ' 文件' })
    const second: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (second.length === 0) {
      return []
    }
    const extension: string = ofd ? '.ofd' : '.pdf'
    if (!first[0].fileName || first[0].fileName === 'selected-file') {
      first[0].fileName = 'doc1' + extension
    }
    if (!second[0].fileName || second[0].fileName === 'selected-file') {
      second[0].fileName = 'doc2' + extension
    }
    return [first[0], second[0]]
  }

  private async mergeSelectedFiles(ofd: boolean): Promise<void> {
    const files: DocumentFileInput[] = await this.selectTwoMergeFiles(ofd)
    if (files.length === 0) {
      return
    }
    if (files.length < 2) {
      throw new Error('请至少选择两个文件')
    }
    promptAction.showToast({ message: '正在合并两个 ' + (ofd ? 'OFD' : 'PDF') + ' 文件，请稍候' })
    console.info('[EditorPage] 开始合并文件: ' + files[0].fileName + ' + ' + files[1].fileName)
    if (ofd) {
      const document: OfdDocumentDTO = await this.exportManager.mergeOfd(files)
      const data: ArrayBuffer = await this.exportManager.exportWithAnnotations(document.fileId)
      await this.saveGeneratedFile('merged.ofd', data)
      promptAction.showToast({ message: 'OFD 合并成功，共 ' + String(document.pageCount) + ' 页' })
    } else {
      const result: DocumentBinaryResult = await this.exportManager.mergePdf(files)
      await this.saveGeneratedFile(result.fileName, result.data)
    }
    console.info('[EditorPage] 文件合并完成')
  }

  private prepareSplitCurrentOfd(): void {
    if (this.pageCount < 2) {
      throw new Error('当前文档不足两页，无法拆分')
    }
    if (this.state.documentType !== 'OFD' || this.state.fileId.trim().length === 0) {
      throw new Error('请先打开需要拆分的 OFD 文档')
    }
    this.documentPageInputMode = 'SPLIT_OFD'
    this.isDocumentPageInputOpen = true
  }

  private async splitCurrentOfd(value: string): Promise<void> {
    const splitAfterPage: number = this.parseSinglePage(value, this.pageCount - 1, '拆分页码')
    const result: DocumentBinaryResult = await this.exportManager.splitOfd(
      this.state.fileId, splitAfterPage, this.pageCount, this.title)
    await this.saveGeneratedFile(result.fileName, result.data)
  }

  private async prepareExtractPdfPages(): Promise<void> {
    const files: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (files.length === 0) {
      return
    }
    if (!files[0].fileName.toLowerCase().endsWith('.pdf')) {
      throw new Error('请选择 PDF 文件')
    }
    this.pendingExtractPdfFile = files[0]
    this.documentPageInputMode = 'EXTRACT_PDF'
    this.isDocumentPageInputOpen = true
  }

  private async extractPdfPages(value: string): Promise<void> {
    const pages: number[] = this.parsePageSelection(value)
    const result: DocumentBinaryResult =
      await this.exportManager.extractPdf(this.pendingExtractPdfFile, pages)
    await this.saveGeneratedFile(result.fileName, result.data)
  }

  private parseSinglePage(value: string, maxPage: number, label: string): number {
    const normalized: string = value.trim()
    if (!/^\d+$/.test(normalized)) {
      throw new Error(label + '必须是整数')
    }
    const page: number = Number(normalized)
    if (page < 1 || page > maxPage) {
      throw new Error(label + '必须在 1～' + String(maxPage) + ' 之间')
    }
    return page
  }

  private parsePageSelection(value: string): number[] {
    const normalized: string = value.replace(/\s/g, '')
    if (normalized.length === 0) {
      throw new Error('请输入需要提取的页码')
    }
    const pages: number[] = []
    const sections: string[] = normalized.split(',')
    sections.forEach((section: string) => {
      if (/^\d+$/.test(section)) {
        this.appendUniquePage(pages, Number(section))
        return
      }
      const range: string[] = section.split('-')
      if (range.length !== 2 || !/^\d+$/.test(range[0]) || !/^\d+$/.test(range[1])) {
        throw new Error('页码格式不正确，请输入 1,3,5 或 2-4')
      }
      const start: number = Number(range[0])
      const end: number = Number(range[1])
      if (start < 1 || end < start) {
        throw new Error('页码范围不正确')
      }
      for (let page: number = start; page <= end; page++) {
        this.appendUniquePage(pages, page)
      }
    })
    pages.sort((left: number, right: number) => left - right)
    return pages
  }

  private appendUniquePage(pages: number[], page: number): void {
    if (!Number.isInteger(page) || page < 1) {
      throw new Error('页码必须是从 1 开始的整数')
    }
    if (pages.indexOf(page) < 0) {
      pages.push(page)
    }
  }

  private submitDocumentPageInput(value: string): void {
    this.isDocumentPageInputOpen = false
    const operation: Promise<void> = this.documentPageInputMode === 'SPLIT_OFD' ?
      this.splitCurrentOfd(value) : this.extractPdfPages(value)
    operation.catch((error: Error) => {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '操作失败: ' + message })
      console.error('[EditorPage] 页码操作失败: ' + message)
    })
  }

  private async verifySelectedOfd(): Promise<void> {
    const files: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (files.length === 0) {
      return
    }
    const result: SignatureVerifyResult = await this.exportManager.verifySignature(
      new ProtectedDocumentInput(files[0].fileUri, files[0].fileName))
    promptAction.showToast({ message: '验签完成，发现 ' + String(result.count) + ' 个签名' })
  }

  private async signSelectedOfd(): Promise<void> {
    if (this.state.documentType !== 'OFD' || this.state.fileId.trim().length === 0) {
      throw new Error('请先打开需要签章的 OFD 文件')
    }
    await this.waitForAnnotationCreates()
    await this.verifyServerAnnotationsBeforeExport()
    const latestOfd: ArrayBuffer =
      await this.exportManager.exportWithAnnotations(this.state.fileId)
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
    const documentFileName: string = this.savedOfdFileName()
    const temporaryUri: string =
      createTempFilePath(getBaseName(documentFileName), 'ofd', context.cacheDir)
    await saveArrayBufferToFile(temporaryUri, latestOfd)
    const document: DocumentFileInput =
      new DocumentFileInput(temporaryUri, documentFileName)
    promptAction.showToast({ message: '请选择签章图片' })
    const seals: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (seals.length === 0) {
      return
    }
    const sealName: string = seals[0].fileName.toLowerCase()
    if (!sealName.endsWith('.png') && !sealName.endsWith('.jpg') &&
      !sealName.endsWith('.jpeg')) {
      throw new Error('签章文件必须是 PNG 或 JPG 图片')
    }
    this.pendingSignDocument = document
    this.pendingSignSeal = seals[0]
    this.selectedAnnotationType = ''
    this.isAnnotationToolbarOpen = false
    this.isEditing = false
    this.closeDocumentActionPanel()
    this.isSignaturePlacementMode = true
    promptAction.showToast({ message: '请在目标页面拖动，确定签章位置和大小' })
  }

  private handleSignaturePlacement(pageIndex: number, startX: number, startY: number,
    endX: number, endY: number): void {
    if (!this.isSignaturePlacementMode || this.isSignatureSubmitting) {
      return
    }
    const page: PageDTO = this.pages[pageIndex]
    if (page === undefined) {
      return
    }
    const draggedWidth: number = Math.abs(endX - startX)
    const draggedHeight: number = Math.abs(endY - startY)
    const isClick: boolean = draggedWidth < 1 || draggedHeight < 1
    const requestedWidth: number = isClick ? 38 : draggedWidth
    const requestedHeight: number = isClick ? 12 : draggedHeight
    const rawX: number = isClick ? startX - requestedWidth / 2 : Math.min(startX, endX)
    const rawY: number = isClick ? startY - requestedHeight / 2 : Math.min(startY, endY)
    const x: number = Math.max(0, Math.min(rawX, Math.max(0, page.width - 1)))
    const y: number = Math.max(0, Math.min(rawY, Math.max(0, page.height - 1)))
    const width: number = Math.max(1, Math.min(requestedWidth, page.width - x))
    const height: number = Math.max(1, Math.min(requestedHeight, page.height - y))

    this.isSignaturePlacementMode = false
    this.isSignatureSubmitting = true
    this.submitPlacedSignature(pageIndex, x, y, width, height)
      .catch((error: Error) => {
        const message: string = error instanceof Error ? error.message : String(error)
        promptAction.showToast({ message: '签章失败: ' + message })
        console.error('[EditorPage] 签章失败: ' + message)
      })
      .finally(() => {
        this.isSignatureSubmitting = false
      })
  }

  private async submitPlacedSignature(pageIndex: number, x: number, y: number,
    width: number, height: number): Promise<void> {
    const request: SignGmRequest = new SignGmRequest(
      this.pendingSignDocument.fileUri,
      this.pendingSignDocument.fileName,
      this.pendingSignSeal.fileUri)
    request.page = pageIndex + 1
    request.x = x
    request.y = y
    request.width = width
    request.height = height
    promptAction.showToast({
      message: '正在为第 ' + String(request.page) + ' 页添加签章，请稍候'
    })
    console.info('[EditorPage] 提交签章区域，页码: ' + String(request.page) +
      '，位置(mm): (' + x.toFixed(2) + ', ' + y.toFixed(2) +
      ')，大小(mm): ' + width.toFixed(2) + 'x' + height.toFixed(2))
    const result: ProtectedDocumentResult = await this.exportManager.sign(request)
    await this.saveGeneratedFile(result.fileName, result.data)
  }

  private cancelSignaturePlacement(): void {
    this.isSignaturePlacementMode = false
    this.pendingSignDocument = new DocumentFileInput('', '')
    this.pendingSignSeal = new DocumentFileInput('', '')
    promptAction.showToast({ message: '已取消签章放置' })
  }

  private async prepareWatermark(): Promise<void> {
    const files: DocumentFileInput[] = await this.selectDocumentFiles(1)
    if (files.length === 0) {
      return
    }
    this.pendingWatermarkFile = files[0]
    this.isWatermarkInputOpen = true
  }

  private async submitWatermark(text: string): Promise<void> {
    this.isWatermarkInputOpen = false
    try {
      const request: OfdWatermarkRequest = new OfdWatermarkRequest(
        this.pendingWatermarkFile.fileUri, this.pendingWatermarkFile.fileName, text)
      const result: ProtectedDocumentResult = await this.exportManager.addWatermark(request)
      await this.saveGeneratedFile(result.fileName, result.data)
    } catch (error) {
      const message: string = error instanceof Error ? error.message : String(error)
      promptAction.showToast({ message: '添加水印失败: ' + message })
    }
  }

  private async saveGeneratedFile(fileName: string, data: ArrayBuffer): Promise<void> {
    const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions()
    saveOptions.newFileNames = [fileName]
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker()
    const uris: string[] = await documentPicker.save(saveOptions)
    if (uris.length === 0) {
      return
    }
    await saveArrayBufferToFile(uris[0], data)
    promptAction.showToast({ message: fileName + ' 已保存' })
  }

  handleToggleOutline(): void {
    this.isOutlinePanelOpen = !this.isOutlinePanelOpen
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
    this.searchHighlightPageIndex = -1
  }

  handleSearchKeywordChange(keyword: string): void {
    this.searchKeyword = keyword
    const normalized: string = keyword.trim().toLowerCase()
    if (normalized.length === 0) {
      this.searchResults = []
      this.currentSearchIndex = 0
      this.searchHighlightElementId = ''
      this.searchHighlightPageIndex = -1
      return
    }
    const results: SearchResult[] = []
    for (let pageIndex: number = 0; pageIndex < this.pages.length; pageIndex++) {
      const elements: ElementDTO[] = this.pages[pageIndex].elements || []
      for (const element of elements) {
        const text: string = this.getElementSearchText(element)
        const lowerText: string = text.toLowerCase()
        let matchStart: number = lowerText.indexOf(normalized)
        while (matchStart >= 0) {
          results.push({
            pageIndex: pageIndex,
            elementId: element.id,
            text: text,
            matchStart: matchStart,
            matchEnd: matchStart + normalized.length
          })
          matchStart = lowerText.indexOf(normalized, matchStart + normalized.length)
        }
      }
    }
    this.searchResults = results
    this.currentSearchIndex = 0
    if (results.length > 0) {
      this.selectSearchResult(0)
    } else {
      this.searchHighlightElementId = ''
      this.searchHighlightPageIndex = -1
    }
  }

  private getElementSearchText(element: ElementDTO): string {
    return element.textContent || element.content || ''
  }

  private goToPreviousSearchResult(): void {
    if (this.searchResults.length === 0) {
      return
    }
    this.currentSearchIndex =
      (this.currentSearchIndex - 1 + this.searchResults.length) % this.searchResults.length
    this.selectSearchResult(this.currentSearchIndex)
  }

  private goToNextSearchResult(): void {
    if (this.searchResults.length === 0) {
      return
    }
    this.currentSearchIndex = (this.currentSearchIndex + 1) % this.searchResults.length
    this.selectSearchResult(this.currentSearchIndex)
  }

  private selectSearchResult(index: number): void {
    if (index < 0 || index >= this.searchResults.length) {
      return
    }
    const result: SearchResult = this.searchResults[index]
    this.currentSearchIndex = index
    this.searchHighlightElementId = result.elementId
    this.searchHighlightPageIndex = result.pageIndex
    this.goToPage(result.pageIndex)
  }

  private handleOpenPagePanel(): void {
    this.isPagePanelOpen = true
  }

  private handlePagePanelPagesChanged(pages: PageDTO[]): void {
    this.pages = [...pages]
    this.state.setPages(this.pages)
    this.pageCount = this.pages.length
    this.dataSource.updateData(this.pages)
    if (this.currentPageIndex >= this.pageCount) {
      this.currentPageIndex = Math.max(0, this.pageCount - 1)
      this.state.goToPage(this.currentPageIndex)
    }
  }

  private handleEditToolSelect(tool: EditToolItem): void {
    promptAction.showToast({ message: tool.label + '工具已选择' })
  }

  private handleElementSelect(elementId: string): void {
    this.selectedElementId = elementId
    this.state.setSelectedElement(elementId.length > 0 ? elementId : undefined)
  }

  private handleElementMove(elementId: string, x: number, y: number,
    finished: boolean): void {
    const page: PageDTO | undefined = this.state.getCurrentPage()
    if (page === undefined) {
      return
    }
    const maxX: number = Math.max(0, page.width)
    const maxY: number = Math.max(0, page.height)
    const boundedX: number = Math.max(0, Math.min(maxX, x))
    const boundedY: number = Math.max(0, Math.min(maxY, y))
    this.state.updateElement(elementId, { x: boundedX, y: boundedY })
    this.pages = [...this.state.pages]
    this.elementDataVersion += 1
    if (finished) {
      console.info('[EditorPage] 正文元素移动完成: ' + elementId +
        ' -> (' + boundedX.toFixed(2) + ', ' + boundedY.toFixed(2) + ')')
    }
  }

  handlePageJump(): void {
    promptAction.showDialog({
      title: '跳转到',
      message: '请输入页码 (1-' + this.pageCount + ')',
      buttons: [
        { text: '取消', color: '#999999' },
        { text: '跳转', color: '#007AFF' }
      ]
    }).then((response: ESObject) => {
      const index = response?.['index'] as number
      if (index === 1) {
        // 临时跳转到第一页（后续可加输入框）
        this.goToPage(0)
        promptAction.showToast({ message: '跳转到第 1 页' })
      }
    }).catch(() => {
      console.info('[EditorPage] 跳转取消')
    })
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

        if ((this.state.documentType === 'PDF' || this.isHighFidelityPreview) &&
          !this.isSignaturePlacementMode) {
          PdfViewer({
            pdfBase64: this.state.pdfBase64,
            zoom: this.zoom,
            currentPage: this.currentPageIndex,
            viewMode: this.viewMode,
            annotations: this.annotations,
            annotationType: this.selectedAnnotationType,
            annotationColor: this.annotationToolConfig.color,
            annotationLineWidth: this.annotationToolConfig.lineWidth,
            annotationOpacity: this.annotationToolConfig.opacity,
            onAnnotationGesture: (pageIndex: number, startX: number, startY: number,
              endX: number, endY: number, points: AnnotationPoint[]) => {
              this.handleAnnotationGesture(pageIndex, startX, startY, endX, endY, points)
            },
            onAnnotationMove: (annotationId: string, pageIndex: number,
              deltaX: number, deltaY: number) => {
              this.handleAnnotationMove(annotationId, pageIndex, deltaX, deltaY, true)
            },
            onVisiblePageChanged: (pageIndex: number) => {
              if (pageIndex >= 0 && pageIndex < this.pageCount &&
                pageIndex !== this.currentPageIndex) {
                this.currentPageIndex = pageIndex
                this.state.goToPage(pageIndex)
              }
            }
          })
            .width('100%')
            .layoutWeight(1)
        } else if (this.viewMode === 'continuous') {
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
                    horizontalPanRatio: this.isEditing ? this.editHorizontalPosition : 0,
                    isEditing: this.isEditing,
                    selectedElementId: this.selectedElementId,
                    elementDataVersion: this.elementDataVersion,
                    searchHighlightElementId:
                      this.searchHighlightPageIndex === index ? this.searchHighlightElementId : '',
                    annotationEnabled: this.selectedAnnotationType !== '',
                    signaturePlacementEnabled: this.isSignaturePlacementMode,
                    signatureImageUri: this.pendingSignSeal.fileUri,
                    onAnnotationGesture: (pageIndex: number, startX: number, startY: number,
                      endX: number, endY: number, points: AnnotationPoint[]) => {
                      this.handleAnnotationGesture(pageIndex, startX, startY, endX, endY, points)
                    },
                    onSignaturePlacement: (pageIndex: number, startX: number, startY: number,
                      endX: number, endY: number) => {
                      this.handleSignaturePlacement(pageIndex, startX, startY, endX, endY)
                    },
                    onAnnotationMove: (annotationId: string, pageIndex: number,
                      deltaX: number, deltaY: number, finished: boolean) => {
                      this.handleAnnotationMove(
                        annotationId, pageIndex, deltaX, deltaY, finished)
                    },
                    onElementSelect: (elementId: string) => {
                      if (index === this.currentPageIndex) {
                        this.handleElementSelect(elementId)
                      }
                    },
                    onElementMove: (elementId: string, x: number, y: number,
                      finished: boolean) => {
                      if (index === this.currentPageIndex) {
                        this.handleElementMove(elementId, x, y, finished)
                      }
                    }
                  })
                    .width('100%')
                    .height(this.calcPageHeight(page))
                }
                .width('100%')
              }
            }, (page: PageDTO, index: number) => index.toString())
          }
          .width('100%')
          .layoutWeight(1)
          .padding(0)
          .onScrollIndex((start: number, end: number) => {
            if (start !== this.currentPageIndex) {
              this.currentPageIndex = start
              this.state.goToPage(start)
              console.info('[EditorPage] 滚动到第 ' + (start + 1) + ' 页')
            }
          })
        } else {
          Column() {
            PageCanvas({
              page: this.dataSource.getData(this.currentPageIndex),
              zoom: this.zoom,
              pageIndex: this.currentPageIndex,
              annotations: this.annotations.filter(a => a.pageIndex === this.currentPageIndex),
              selectedAnnotationId: this.selectedAnnotationId,
              horizontalPanRatio: this.isEditing ? this.editHorizontalPosition : 0,
              isEditing: this.isEditing,
              selectedElementId: this.selectedElementId,
              elementDataVersion: this.elementDataVersion,
              searchHighlightElementId:
                this.searchHighlightPageIndex === this.currentPageIndex ?
                  this.searchHighlightElementId : '',
              annotationEnabled: this.selectedAnnotationType !== '',
              signaturePlacementEnabled: this.isSignaturePlacementMode,
              signatureImageUri: this.pendingSignSeal.fileUri,
              onAnnotationGesture: (pageIndex: number, startX: number, startY: number,
                endX: number, endY: number, points: AnnotationPoint[]) => {
                this.handleAnnotationGesture(pageIndex, startX, startY, endX, endY, points)
              },
              onSignaturePlacement: (pageIndex: number, startX: number, startY: number,
                endX: number, endY: number) => {
                this.handleSignaturePlacement(pageIndex, startX, startY, endX, endY)
              },
              onAnnotationMove: (annotationId: string, pageIndex: number,
                deltaX: number, deltaY: number, finished: boolean) => {
                this.handleAnnotationMove(annotationId, pageIndex, deltaX, deltaY, finished)
              },
              onElementSelect: (elementId: string) => {
                this.handleElementSelect(elementId)
              },
              onElementMove: (elementId: string, x: number, y: number,
                finished: boolean) => {
                this.handleElementMove(elementId, x, y, finished)
              }
            })
              .width('100%')
              .height(this.calcPageHeight(this.dataSource.getData(this.currentPageIndex)))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        }

        if (this.isAnnotationToolbarOpen) {
          AnnotationToolbar({
            initialConfig: this.annotationToolConfig,
            onConfigChange: (config: AnnotationToolConfig) => {
              this.handleAnnotationConfigChange(config)
            },
            onStampRequest: () => { this.handleOpenStampPicker() },
            onClose: () => { this.handleCloseAnnotationToolbar() }
          })
        }

        if (this.isEditing) {
          if (this.zoom > 1.0) {
            Row() {
              Text('左')
                .fontSize(12)
                .fontColor('#666666')

              Slider({
                value: this.editHorizontalPosition * 100,
                min: -100,
                max: 100,
                step: 1,
                style: SliderStyle.OutSet
              })
                .layoutWeight(1)
                .selectedColor('#E86F17')
                .trackColor('#E5E6EB')
                .onChange((value: number) => {
                  this.editHorizontalPosition = value / 100
                })

              Text('右')
                .fontSize(12)
                .fontColor('#666666')
            }
              .width('100%')
              .height(38)
              .padding({ left: 14, right: 14 })
              .backgroundColor('#FFFFFF')
          }

          EditToolbar({
            onToolSelect: (tool: EditToolItem) => {
              this.handleEditToolSelect(tool)
            },
            onOpenPagePanel: () => {
              this.handleOpenPagePanel()
            },
            onClose: () => {
              this.handleToggleEdit()
            }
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
          .onClick(() => { this.isOutlinePanelOpen = false })

        OutlinePanel({
          outlines: this.outlines,
          currentPageIndex: this.currentPageIndex,
          isLoading: this.state.isLoading,
          errorMessage: this.state.errorMessage,
          onClose: () => { this.isOutlinePanelOpen = false },
          onJumpToPage: (pageIndex: number) => {
            this.goToPage(pageIndex)
            this.isOutlinePanelOpen = false
          }
        })
          .position({ left: 0, top: 0 })
          .height('100%')
      }

      if (this.isSignaturePlacementMode) {
        Row() {
          Text('在页面上拖动确定签章位置和大小')
            .layoutWeight(1)
            .fontSize(14)
            .fontColor('#FFFFFF')

          Button('取消')
            .height(32)
            .fontSize(13)
            .fontColor('#FF7A00')
            .backgroundColor('#FFFFFF')
            .onClick(() => { this.cancelSignaturePlacement() })
        }
          .width('92%')
          .padding({ left: 14, right: 8, top: 8, bottom: 8 })
          .backgroundColor('#E86F00')
          .borderRadius(10)
          .shadow({ radius: 6, color: '#33000000', offsetY: 2 })
          .position({ x: '4%', y: 116 })
      }

      if (this.isPagePanelOpen) {
        PagePanel({
          pages: this.pages,
          currentPageIndex: this.currentPageIndex,
          onClose: () => { this.isPagePanelOpen = false },
          onPagesChanged: (pages: PageDTO[]) => {
            this.handlePagePanelPagesChanged(pages)
          },
          onJumpToPage: (pageIndex: number) => {
            this.goToPage(pageIndex)
          }
        })
          .position({ left: 0, top: 0 })
          .height('100%')
      }

      if (this.isSearchPanelOpen) {
        Row() {
          TextInput({ text: this.searchKeyword, placeholder: '搜索文档文字' })
            .layoutWeight(1)
            .height(38)
            .backgroundColor('#F2F3F5')
            .borderRadius(19)
            .onChange((value: string) => {
              this.handleSearchKeywordChange(value)
            })

          Text(this.searchResults.length === 0
            ? (this.searchKeyword.trim().length === 0 ? '0/0' : '无结果')
            : String(this.currentSearchIndex + 1) + '/' + String(this.searchResults.length))
            .fontSize(13)
            .fontColor('#4E5969')
            .width(52)
            .textAlign(TextAlign.Center)

          Button('‹')
            .width(34)
            .height(34)
            .enabled(this.searchResults.length > 0)
            .onClick(() => { this.goToPreviousSearchResult() })

          Button('›')
            .width(34)
            .height(34)
            .enabled(this.searchResults.length > 0)
            .onClick(() => { this.goToNextSearchResult() })

          Button('关闭')
            .height(34)
            .onClick(() => { this.handleCloseSearchPanel() })
        }
          .width('94%')
          .padding(8)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .shadow({ radius: 8, color: '#33000000', offsetY: 3 })
          .position({ x: '3%', y: 56 })
      }

      if (this.isReplyPanelOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000033')
          .onClick(() => { this.handleCloseReplyPanel() })

        AnnotationReplyPanel({
          annotationId: this.replyAnnotationId,
          replies: this.replies,
          isLoading: this.isReplyLoading,
          onClose: () => { this.handleCloseReplyPanel() },
          onSubmit: (replyId: string, content: string) => {
            this.handleSubmitReply(replyId, content)
          },
          onDelete: (reply: AnnotationReplyDTO) => {
            this.handleDeleteReply(reply)
          }
        })
        .position({ right: 0, top: 0 })
        .height('100%')
      }

      if (this.isAnnotationInputOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000055')
          .onClick(() => { this.closeAnnotationInput() })

        AnnotationInputPanel({
          title: this.annotationInputTitle,
          placeholder: this.annotationInputPlaceholder,
          onCancel: () => { this.closeAnnotationInput() },
          onSubmit: (value: string) => { this.submitAnnotationInput(value) }
        })
        .align(Alignment.Center)
      }

      if (this.isStampPickerOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000066')
          .onClick(() => { this.isStampPickerOpen = false })

        StampPickerPanel({
          selectedStampId: this.selectedStampId,
          onSelect: (stamp: StampTemplate) => { this.handleStampSelected(stamp) },
          onCancel: () => { this.isStampPickerOpen = false }
        })
        .align(Alignment.Center)
      }

      if (this.isDocumentActionPanelOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000033')
          .onClick(() => { this.closeDocumentActionPanel() })

        DocumentActionPanel({
          onClose: () => { this.closeDocumentActionPanel() },
          onAction: (action: string) => { this.handleDocumentAction(action) }
        })
        .position({ right: 0, top: 0 })
        .height('100%')
      }

      if (this.isWatermarkInputOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000055')
          .onClick(() => { this.isWatermarkInputOpen = false })

        AnnotationInputPanel({
          title: '添加文字水印',
          placeholder: '请输入水印文字',
          onCancel: () => { this.isWatermarkInputOpen = false },
          onSubmit: (value: string) => { this.submitWatermark(value) }
        })
        .align(Alignment.Center)
      }

      if (this.isDocumentPageInputOpen) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#00000055')
          .onClick(() => { this.isDocumentPageInputOpen = false })

        AnnotationInputPanel({
          title: this.documentPageInputMode === 'SPLIT_OFD' ? '选择拆分页' : '选择提取页面',
          placeholder: this.documentPageInputMode === 'SPLIT_OFD' ?
            '请输入 1～' + String(this.pageCount - 1) :
            '例如：1,3,5 或 2-4',
          submitLabel: this.documentPageInputMode === 'SPLIT_OFD' ? '开始拆分' : '开始提取',
          onCancel: () => { this.isDocumentPageInputOpen = false },
          onSubmit: (value: string) => { this.submitDocumentPageInput(value) }
        })
        .align(Alignment.Center)
      }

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
    .width('100%')
    .height('100%')
  }
}
