import { PageDTO, AnnotationDTO } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AnnotationCanvasRenderer } from './AnnotationCanvasRenderer'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'

@Component
export struct PageCanvas {
  @Prop page: PageDTO
  @Prop zoom: number = 1.0
  @Prop pageIndex: number = 0
  @Prop annotations: AnnotationDTO[] = []
  @Prop selectedAnnotationId: string = ''
  @Prop translateX: number = 0
  @Prop translateY: number = 0

  @State canvasWidth: number = 0
  @State canvasHeight: number = 0

  private settings: RenderingContextSettings = new RenderingContextSettings(true)
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings)
  private annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()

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
        const width = newValue.width
        const height = newValue.height
        this.canvasWidth = width as number
        this.canvasHeight = height as number
        this.render()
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
    RenderUtil.renderPage(this.context, this.page, this.zoom, this.translateX, this.translateY)
    this.renderAnnotations()
  }

  private renderAnnotations(): void {
    if (this.annotations.length === 0) {
      return
    }
    const viewport: AnnotationRenderViewport = new AnnotationRenderViewport(this.zoom, this.translateX, this.translateY)
    this.annotationRenderer.draw(
      this.context, this.annotations, this.pageIndex, viewport, this.selectedAnnotationId)
  }
}
