import { PageDTO, AnnotationDTO, ElementDTO, Point } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AnnotationCanvasRenderer } from './AnnotationCanvasRenderer'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { CoordinateConverter, mmToPx } from '../utils/CoordinateUtil'
import { AnnotationPoint } from '../model/AnnotationTypes'
import { ElementHitTestUtil, HitTestResult, RectBounds } from '../utils/ElementHitTestUtil'

@Component
export struct PageCanvas {
  @Prop page: PageDTO
  @Prop zoom: number = 1.0
  @Prop pageIndex: number = 0
  @Prop @Watch('onAnnotationRenderInputChanged') annotations: AnnotationDTO[] = []
  @Prop @Watch('onAnnotationRenderInputChanged') selectedAnnotationId: string = ''
  @Prop @Watch('onAnnotationRenderInputChanged') searchHighlightElementId: string = ''
  @Prop @Watch('onAnnotationRenderInputChanged') horizontalPanRatio: number = 0
  @Prop @Watch('onAnnotationRenderInputChanged') selectedElementId: string = ''
  @Prop @Watch('onAnnotationRenderInputChanged') elementDataVersion: number = 0
  @Prop annotationEnabled: boolean = false
  @Prop @Watch('onSignaturePlacementInputChanged') signaturePlacementEnabled: boolean = false
  @Prop @Watch('onSignaturePlacementInputChanged') signatureImageUri: string = ''
  @Prop isEditing: boolean = false
  onAnnotationGesture?: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]) => void
  onAnnotationMove?: (annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number, finished: boolean) => void
  onElementSelect?: (elementId: string) => void
  onElementMove?: (elementId: string, x: number, y: number, finished: boolean) => void
  onSignaturePlacement?: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number) => void

  @State canvasWidth: number = 0
  @State canvasHeight: number = 0
  @State signaturePreviewStartX: number = 0
  @State signaturePreviewStartY: number = 0
  @State signaturePreviewEndX: number = 0
  @State signaturePreviewEndY: number = 0
  @State isSignaturePreviewVisible: boolean = false

  private settings: RenderingContextSettings = new RenderingContextSettings(true)
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings)
  private annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()
  private touchStartX: number = 0
  private touchStartY: number = 0
  private touchPath: AnnotationPoint[] = []
  private movingAnnotationId: string = ''
  private movingStartX: number = 0
  private movingStartY: number = 0
  private movingDeltaX: number = 0
  private movingDeltaY: number = 0
  private movingElementId: string = ''
  private movingElementStartPageX: number = 0
  private movingElementStartPageY: number = 0
  private movingElementOriginalX: number = 0
  private movingElementOriginalY: number = 0
  private lastLoggedSize: string = ''
  private renderVersion: number = 0

  aboutToAppear(): void {
    this.onSignaturePlacementInputChanged()
  }

  aboutToRender(): void {
    if (this.canvasWidth > 0 && this.canvasHeight > 0) {
      this.render()
    }
  }

  private onAnnotationRenderInputChanged(): void {
    if (this.canvasWidth > 0 && this.canvasHeight > 0) {
      this.render()
    }
  }

  private onSignaturePlacementInputChanged(): void {
    if (this.signaturePlacementEnabled && this.signatureImageUri.length > 0) {
      if (!this.isSignaturePreviewVisible) {
        const width: number = Math.min(38, Math.max(1, this.page.width))
        const height: number = Math.min(12, Math.max(1, this.page.height))
        this.signaturePreviewStartX = Math.max(0, (this.page.width - width) / 2)
        this.signaturePreviewStartY = Math.max(0, (this.page.height - height) / 2)
        this.signaturePreviewEndX = this.signaturePreviewStartX + width
        this.signaturePreviewEndY = this.signaturePreviewStartY + height
        this.isSignaturePreviewVisible = true
      }
    } else {
      this.isSignaturePreviewVisible = false
    }
    if (this.canvasWidth > 0 && this.canvasHeight > 0) {
      this.render()
    }
  }

  build() {
    Stack() {
      Canvas(this.context)
        .width('100%')
        .height('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(8)
        .onReady(() => {
          this.render()
        })
        .onAreaChange((oldValue: Area, newValue: Area) => {
          const width: number = this.areaLengthToNumber(newValue.width)
          const height: number = this.areaLengthToNumber(newValue.height)
          if (width > 0 && height > 0) {
            this.canvasWidth = width
            this.canvasHeight = height
            this.render()
          }
        })

      if (this.signaturePlacementEnabled && this.isSignaturePreviewVisible &&
        this.signatureImageUri.length > 0) {
        Image(this.signatureImageUri)
          .width(this.signaturePreviewWidthPx())
          .height(this.signaturePreviewHeightPx())
          .objectFit(ImageFit.Contain)
          .opacity(0.82)
          .border({ width: 2, color: '#FF7A00', style: BorderStyle.Dashed })
          .position({
            x: this.signaturePreviewLeftPx(),
            y: this.signaturePreviewTopPx()
          })
          .hitTestBehavior(HitTestMode.None)
      }
    }
      .width('100%')
      .height('100%')
      .onTouch((event: TouchEvent) => {
        if (this.signaturePlacementEnabled) {
          this.handleSignaturePlacementTouch(event)
        } else if (this.isEditing && !this.annotationEnabled) {
          this.handleElementTouch(event)
        } else {
          this.handleAnnotationTouch(event)
        }
      })
  }

  render(): void {
    if (!this.page) {
      console.warn('[PageCanvas] page 数据为空')
      return
    }
    if (this.canvasWidth <= 0 || this.canvasHeight <= 0) {
      console.warn('[PageCanvas] Canvas 尺寸无效')
      return
    }
    const sizeLog: string = String(this.pageIndex) + ':' +
      String(this.canvasWidth) + 'x' + String(this.canvasHeight)
    if (this.lastLoggedSize !== sizeLog) {
      this.lastLoggedSize = sizeLog
      console.info('[PageCanvas] 开始渲染，页码: ' + String(this.pageIndex) +
        '，尺寸: ' + String(this.canvasWidth) + 'x' + String(this.canvasHeight) +
        '，元素数: ' + String(this.page.elements.length) +
        '，背景长度: ' + String((this.page.pageBackgroundBase64 || '').length))
    }
    this.renderVersion += 1
    const currentVersion: number = this.renderVersion
    const isCurrentRender = (): boolean => currentVersion === this.renderVersion
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const backgroundPending: boolean = RenderUtil.renderPage(
      this.context, this.page, this.zoom,
      () => {
        if (isCurrentRender()) {
          this.renderOverlays()
        }
      },
      isCurrentRender,
      viewport)
    if (!backgroundPending) {
      this.renderOverlays()
    }
  }

  private areaLengthToNumber(value: Length): number {
    if (typeof value === 'number') {
      return Number.isFinite(value) ? value : 0
    }
    if (typeof value !== 'string') {
      return 0
    }
    const parsed: number = parseFloat(value)
    return Number.isFinite(parsed) ? parsed : 0
  }

  private renderAnnotations(): void {
    if (this.annotations.length === 0) {
      return
    }
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    this.annotationRenderer.draw(
      this.context, this.annotations, this.pageIndex, viewport, this.selectedAnnotationId)
  }

  private renderOverlays(): void {
    this.renderAnnotations()
    this.renderSearchHighlight()
    this.renderSelectedElement()
    this.renderSignaturePreview()
  }

  private renderSignaturePreview(): void {
    if (!this.isSignaturePreviewVisible) {
      return
    }
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    const start = converter.pageToCanvas(
      this.signaturePreviewStartX, this.signaturePreviewStartY)
    const end = converter.pageToCanvas(
      this.signaturePreviewEndX, this.signaturePreviewEndY)
    const x: number = Math.min(start.x, end.x)
    const y: number = Math.min(start.y, end.y)
    const width: number = Math.abs(end.x - start.x)
    const height: number = Math.abs(end.y - start.y)

    this.context.save()
    this.context.fillStyle = 'rgba(255, 122, 0, 0.18)'
    this.context.strokeStyle = '#FF7A00'
    this.context.lineWidth = 3
    this.context.setLineDash([8, 5])
    this.context.fillRect(x, y, width, height)
    this.context.strokeRect(x, y, width, height)
    this.context.restore()
  }

  private signaturePreviewLeftPx(): number {
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    return converter.pageToCanvas(
      Math.min(this.signaturePreviewStartX, this.signaturePreviewEndX), 0).x
  }

  private signaturePreviewTopPx(): number {
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    return converter.pageToCanvas(
      0, Math.min(this.signaturePreviewStartY, this.signaturePreviewEndY)).y
  }

  private signaturePreviewWidthPx(): number {
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    return mmToPx(Math.abs(
      this.signaturePreviewEndX - this.signaturePreviewStartX)) * viewport.scale
  }

  private signaturePreviewHeightPx(): number {
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    return mmToPx(Math.abs(
      this.signaturePreviewEndY - this.signaturePreviewStartY)) * viewport.scale
  }

  private renderSearchHighlight(): void {
    if (this.searchHighlightElementId.length === 0 || !this.page ||
      !this.page.elements) {
      return
    }
    const element = this.page.elements.find(item => item.id === this.searchHighlightElementId)
    if (element === undefined || element.isDeleted === true) {
      return
    }
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    const position = converter.pageToCanvas(element.x, element.y)
    const content: string = element.textContent || element.content || ''
    const fontSizePx: number = mmToPx(
      element.fontSize !== undefined && element.fontSize > 0 ? element.fontSize : 3.5
    ) * viewport.scale
    const estimatedTextWidth: number =
      Math.max(24, content.length * Math.max(5, fontSizePx * 0.72))
    const width: number = Math.max(
      estimatedTextWidth,
      mmToPx(Math.abs(element.width)) * viewport.scale
    )
    const height: number = Math.max(
      18,
      fontSizePx * 1.35,
      mmToPx(Math.abs(element.height)) * viewport.scale
    )
    const padding: number = 4

    this.context.save()
    this.context.fillStyle = 'rgba(255, 193, 7, 0.28)'
    this.context.strokeStyle = 'rgba(255, 122, 0, 1)'
    this.context.lineWidth = 3
    this.context.fillRect(
      position.x - padding, position.y - padding,
      width + padding * 2, height + padding * 2)
    this.context.strokeRect(
      position.x - padding, position.y - padding,
      width + padding * 2, height + padding * 2)
    this.context.restore()
  }

  private renderSelectedElement(): void {
    if (!this.isEditing || this.selectedElementId.length === 0 ||
      !this.page || !this.page.elements) {
      return
    }
    const element: ElementDTO | undefined =
      this.page.elements.find((item: ElementDTO) => item.id === this.selectedElementId)
    if (element === undefined || element.isDeleted === true) {
      return
    }
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const bounds: RectBounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY)
    const padding: number = 4
    this.context.save()
    this.context.strokeStyle = '#1677FF'
    this.context.lineWidth = 3
    this.context.strokeRect(
      bounds.x - padding,
      bounds.y - padding,
      Math.max(12, bounds.width) + padding * 2,
      Math.max(12, bounds.height) + padding * 2)
    this.context.restore()
  }

  private handleElementTouch(event: TouchEvent): void {
    if (event.touches.length === 0) {
      return
    }
    const x: number = event.touches[0].x
    const y: number = event.touches[0].y
    const pagePoint: AnnotationPoint = this.canvasPointToPage(x, y)

    if (event.type === TouchType.Down) {
      const viewport: AnnotationRenderViewport = this.calculatePageViewport()
      const canvasPoint: Point = { x: x, y: y }
      const result: HitTestResult = ElementHitTestUtil.hitTest(
        canvasPoint,
        this.page.elements || [],
        viewport.scale,
        viewport.offsetX,
        viewport.offsetY)
      if (!result.hit || result.element === null) {
        this.movingElementId = ''
        if (this.onElementSelect !== undefined) {
          this.onElementSelect('')
        }
        return
      }
      event.stopPropagation()
      this.movingElementId = result.element.id
      this.movingElementStartPageX = pagePoint.x
      this.movingElementStartPageY = pagePoint.y
      this.movingElementOriginalX = result.element.x
      this.movingElementOriginalY = result.element.y
      if (this.onElementSelect !== undefined) {
        this.onElementSelect(result.element.id)
      }
      return
    }

    if (this.movingElementId.length === 0) {
      return
    }
    event.stopPropagation()
    const newX: number = this.movingElementOriginalX +
      pagePoint.x - this.movingElementStartPageX
    const newY: number = this.movingElementOriginalY +
      pagePoint.y - this.movingElementStartPageY
    if (event.type === TouchType.Move && this.onElementMove !== undefined) {
      this.onElementMove(this.movingElementId, newX, newY, false)
      return
    }
    if (event.type === TouchType.Up) {
      if (this.onElementMove !== undefined) {
        this.onElementMove(this.movingElementId, newX, newY, true)
      }
      this.movingElementId = ''
    }
  }

  private handleAnnotationTouch(event: TouchEvent): void {
    if (event.touches.length === 0) {
      return
    }

    const x: number = event.touches[0].x
    const y: number = event.touches[0].y
    if (!this.annotationEnabled) {
      this.handleAnnotationMoveTouch(event, x, y)
      return
    }

    event.stopPropagation()
    if (event.type === TouchType.Down) {
      this.touchStartX = x
      this.touchStartY = y
      const start: AnnotationPoint = this.canvasPointToPage(x, y)
      this.touchPath = [start]
      return
    }
    if (event.type === TouchType.Move) {
      this.touchPath.push(this.canvasPointToPage(x, y))
      return
    }
    if (event.type !== TouchType.Up || this.onAnnotationGesture === undefined) {
      return
    }

    const start: AnnotationPoint = this.canvasPointToPage(this.touchStartX, this.touchStartY)
    const end: AnnotationPoint = this.canvasPointToPage(x, y)
    this.touchPath.push(end)
    this.onAnnotationGesture(this.pageIndex, start.x, start.y, end.x, end.y, this.touchPath.slice())
    this.touchPath = []
  }

  private handleSignaturePlacementTouch(event: TouchEvent): void {
    if (event.touches.length === 0) {
      return
    }
    event.stopPropagation()
    const point: AnnotationPoint =
      this.canvasPointToPage(event.touches[0].x, event.touches[0].y)
    if (event.type === TouchType.Down) {
      this.signaturePreviewStartX = point.x
      this.signaturePreviewStartY = point.y
      this.signaturePreviewEndX = point.x
      this.signaturePreviewEndY = point.y
      this.isSignaturePreviewVisible = true
      this.render()
      return
    }
    if (!this.isSignaturePreviewVisible) {
      return
    }
    this.signaturePreviewEndX = point.x
    this.signaturePreviewEndY = point.y
    if (event.type === TouchType.Move) {
      this.render()
      return
    }
    if (event.type === TouchType.Up) {
      if (this.onSignaturePlacement !== undefined) {
        this.onSignaturePlacement(
          this.pageIndex,
          this.signaturePreviewStartX,
          this.signaturePreviewStartY,
          this.signaturePreviewEndX,
          this.signaturePreviewEndY)
      }
      this.isSignaturePreviewVisible = false
      this.render()
    }
  }

  private handleAnnotationMoveTouch(event: TouchEvent, x: number, y: number): void {
    const point: AnnotationPoint = this.canvasPointToPage(x, y)
    if (event.type === TouchType.Down) {
      const matched: AnnotationDTO | undefined = this.hitTestAnnotation(point)
      if (matched === undefined || matched.id === undefined) {
        return
      }
      event.stopPropagation()
      this.movingAnnotationId = matched.id
      this.movingStartX = point.x
      this.movingStartY = point.y
      this.movingDeltaX = 0
      this.movingDeltaY = 0
      if (this.onAnnotationMove !== undefined) {
        this.onAnnotationMove(matched.id, this.pageIndex, 0, 0, false)
      }
      return
    }
    if (this.movingAnnotationId.length === 0) {
      return
    }
    event.stopPropagation()
    this.movingDeltaX = point.x - this.movingStartX
    this.movingDeltaY = point.y - this.movingStartY
    if (event.type === TouchType.Move) {
      if (this.onAnnotationMove !== undefined) {
        this.onAnnotationMove(
          this.movingAnnotationId, this.pageIndex,
          this.movingDeltaX, this.movingDeltaY, false)
      }
      return
    }
    if (event.type === TouchType.Up) {
      if (this.onAnnotationMove !== undefined) {
        this.onAnnotationMove(
          this.movingAnnotationId, this.pageIndex,
          this.movingDeltaX, this.movingDeltaY, true)
      }
      this.movingAnnotationId = ''
    }
  }

  private hitTestAnnotation(point: AnnotationPoint): AnnotationDTO | undefined {
    const tolerance: number = 3
    for (let index: number = this.annotations.length - 1; index >= 0; index--) {
      const annotation: AnnotationDTO = this.annotations[index]
      if (annotation.pageIndex !== this.pageIndex || annotation.hidden === true) {
        continue
      }
      const left: number = annotation.x - tolerance
      const top: number = annotation.y - tolerance
      const right: number = annotation.x + Math.abs(annotation.width) + tolerance
      const bottom: number = annotation.y + Math.abs(annotation.height) + tolerance
      if (point.x >= left && point.x <= right && point.y >= top && point.y <= bottom) {
        return annotation
      }
    }
    return undefined
  }

  private canvasPointToPage(x: number, y: number): AnnotationPoint {
    const viewport: AnnotationRenderViewport = this.calculatePageViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    return converter.canvasToPage(x, y)
  }

  /**
   * 正文、触摸和批注必须共用同一个页面视口。
   * scale 已包含“适应画布宽度”的基础比例和工具栏 zoom。
   */
  private calculatePageViewport(): AnnotationRenderViewport {
    const pageWidthMm: number = this.page.width || 210
    const pageHeightMm: number = this.page.height || 297
    const finalScale: number = this.canvasWidth / mmToPx(pageWidthMm) * this.zoom
    const renderWidth: number = mmToPx(pageWidthMm) * finalScale
    const renderHeight: number = mmToPx(pageHeightMm) * finalScale
    const maxHorizontalOffset: number = Math.max(0, (renderWidth - this.canvasWidth) / 2)
    const clampedPanRatio: number =
      Math.max(-1, Math.min(1, this.horizontalPanRatio))
    const offsetX: number =
      (this.canvasWidth - renderWidth) / 2 - clampedPanRatio * maxHorizontalOffset
    const offsetY: number = (this.canvasHeight - renderHeight) / 2
    return new AnnotationRenderViewport(finalScale, offsetX, offsetY)
  }
}
