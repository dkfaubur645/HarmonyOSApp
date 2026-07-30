import { webview } from '@kit.ArkWeb'
import { AnnotationDTO } from '../model/OfdTypes'
import { AnnotationPoint } from '../model/AnnotationTypes'

class PdfAnnotationBridge {
  private callback: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]) => void
  private pageChangedCallback: (pageIndex: number) => void
  private moveCallback: (annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number) => void

  constructor(callback: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]) => void,
    pageChangedCallback: (pageIndex: number) => void,
    moveCallback: (annotationId: string, pageIndex: number,
      deltaX: number, deltaY: number) => void) {
    this.callback = callback
    this.pageChangedCallback = pageChangedCallback
    this.moveCallback = moveCallback
  }

  onGesture(pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, pointsJson: string): void {
    let points: AnnotationPoint[] = []
    try {
      points = JSON.parse(pointsJson) as AnnotationPoint[]
    } catch (error) {
      console.warn('[PdfViewer] 无法解析手绘轨迹: ' + String(error))
    }
    this.callback(pageIndex, startX, startY, endX, endY, points)
  }

  onPageChanged(pageIndex: number): void {
    this.pageChangedCallback(pageIndex)
  }

  onAnnotationMove(annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number): void {
    this.moveCallback(annotationId, pageIndex, deltaX, deltaY)
  }
}

class PdfAnnotationToolPayload {
  type: string
  color: string
  lineWidth: number
  opacity: number

  constructor(type: string, color: string, lineWidth: number, opacity: number) {
    this.type = type
    this.color = color
    this.lineWidth = lineWidth
    this.opacity = opacity
  }
}

@Component
export struct PdfViewer {
  @Prop pdfBase64: string = ''
  @Prop @Watch('onZoomChanged') zoom: number = 1
  @Prop @Watch('syncCurrentPage') currentPage: number = 0
  @Prop @Watch('onViewModeChanged') viewMode: 'single' | 'continuous' = 'continuous'
  @Prop @Watch('onAnnotationsChanged') annotations: AnnotationDTO[] = []
  @Prop @Watch('onToolChanged') annotationType: string = ''
  @Prop @Watch('onToolChanged') annotationColor: string = '#FFE58F'
  @Prop @Watch('onToolChanged') annotationLineWidth: number = 0.5
  @Prop @Watch('onToolChanged') annotationOpacity: number = 0.45
  onAnnotationGesture: (pageIndex: number, startX: number, startY: number,
    endX: number, endY: number, points: AnnotationPoint[]) => void =
    (_pageIndex: number, _startX: number, _startY: number,
      _endX: number, _endY: number, _points: AnnotationPoint[]) => {}
  onVisiblePageChanged: (pageIndex: number) => void =
    (_pageIndex: number) => {}
  onAnnotationMove: (annotationId: string, pageIndex: number,
    deltaX: number, deltaY: number) => void =
    (_annotationId: string, _pageIndex: number, _deltaX: number, _deltaY: number) => {}

  private controller: webview.WebviewController = new webview.WebviewController()
  private bridge: PdfAnnotationBridge = new PdfAnnotationBridge(
    (pageIndex: number, startX: number, startY: number,
      endX: number, endY: number, points: AnnotationPoint[]) => {
      this.onAnnotationGesture(pageIndex, startX, startY, endX, endY, points)
    },
    (pageIndex: number) => {
      this.onVisiblePageChanged(pageIndex)
    },
    (annotationId: string, pageIndex: number, deltaX: number, deltaY: number) => {
      this.onAnnotationMove(annotationId, pageIndex, deltaX, deltaY)
    })
  private ready: boolean = false

  private run(script: string): void {
    if (!this.ready) {
      return
    }
    this.controller.runJavaScript(script).catch((error: Error) => {
      console.error('[PdfViewer] JavaScript 执行失败: ' + error.message)
    })
  }

  private loadPdf(): void {
    if (!this.ready || this.pdfBase64.length === 0) {
      return
    }
    const script: string = 'window.loadPdfBase64(' + JSON.stringify(this.pdfBase64) + ')'
    this.controller.runJavaScript(script).then((pageCount: string) => {
      console.info('[PdfViewer] PDF.js 加载完成，页数: ' + pageCount)
      this.onViewModeChanged()
      this.onZoomChanged()
      this.syncCurrentPage()
      this.onAnnotationsChanged()
      this.onToolChanged()
    }).catch((error: Error) => {
      console.error('[PdfViewer] PDF.js 加载失败: ' + error.message)
    })
  }

  private onZoomChanged(): void {
    this.run('window.setPdfZoom(' + String(this.zoom) + ')')
  }

  private syncCurrentPage(): void {
    this.run('window.setPdfPage(' + String(this.currentPage) + ')')
  }

  private onViewModeChanged(): void {
    this.run('window.setPdfViewMode(' + JSON.stringify(this.viewMode) + ')')
  }

  private onAnnotationsChanged(): void {
    this.run('window.setPdfAnnotations(' + JSON.stringify(this.annotations) + ')')
  }

  private onToolChanged(): void {
    const tool: PdfAnnotationToolPayload = new PdfAnnotationToolPayload(
      this.annotationType, this.annotationColor, this.annotationLineWidth, this.annotationOpacity)
    this.run('window.setPdfAnnotationTool(' + JSON.stringify(tool) + ')')
  }

  build() {
    Web({
      src: $rawfile('pdfviewer/index.html'),
      controller: this.controller
    })
      .javaScriptAccess(true)
      .fileAccess(true)
      .domStorageAccess(true)
      .onControllerAttached(() => {
        this.controller.registerJavaScriptProxy(
          this.bridge, 'pdfAnnotationBridge',
          ['onGesture', 'onPageChanged', 'onAnnotationMove'])
      })
      .onPageEnd(() => {
        this.ready = true
        this.loadPdf()
      })
      .onErrorReceive((event) => {
        console.error('[PdfViewer] Web 资源加载失败: ' +
          String(event.request.getRequestUrl()) + ' ' + String(event.error.getErrorInfo()))
      })
      .width('100%')
      .height('100%')
  }
}
