import { PageDTO, AnnotationDTO } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AnnotationCanvasRenderer } from './AnnotationCanvasRenderer'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { CoordinateConverter, mmToPx } from '../utils/CoordinateUtil'
import { AnnotationPoint } from '../model/AnnotationTypes'

@Component
export struct PageCanvas {
  @Prop page: PageDTO
  @Prop zoom: number = 1.0
  @Prop pageIndex: number = 0
  @Prop @Watch('onAnnotationRenderInputChanged') annotations: AnnotationDTO[] = []
  @Prop @Watch('onAnnotationRenderInputChanged') selectedAnnotationId: string = ''
  @Prop annotationEnabled: boolean = false
  onAnnotationGesture?: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]) => void
  onAnnotationMove?: (annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number, finished: boolean) => void

  @State canvasWidth: number = 0
  @State canvasHeight: number = 0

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
  private lastLoggedSize: string = ''
  private renderVersion: number = 0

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

  build() {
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
      .onTouch((event: TouchEvent) => {
        this.handleAnnotationTouch(event)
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
          this.renderAnnotations()
        }
      },
      isCurrentRender,
      viewport)
    if (!backgroundPending) {
      this.renderAnnotations()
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
    const offsetX: number = (this.canvasWidth - renderWidth) / 2
    const offsetY: number = (this.canvasHeight - renderHeight) / 2
    return new AnnotationRenderViewport(finalScale, offsetX, offsetY)
  }
}
