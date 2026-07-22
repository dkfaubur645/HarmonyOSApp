import { AnnotationRenderEngine } from '../business/AnnotationRenderEngine'
import { AnnotationCanvasRenderer } from '../components/AnnotationCanvasRenderer'
import { AnnotationDTO } from '../model/OfdTypes'
import { AnnotationRenderCommand, AnnotationRenderViewport } from '../model/AnnotationRenderTypes'

/**
 * 页面渲染统一入口。
 * B 负责正文画布和刷新时机，C 在同一 Canvas 上追加批注绘制。
 */
export class RenderUtil {
  private readonly annotationEngine: AnnotationRenderEngine = new AnnotationRenderEngine()
  private readonly annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()

  /** 在页面正文绘制完成后调用，将当前页批注绘制到同一 Canvas。 */
  renderAnnotations(context: CanvasRenderingContext2D, annotations: AnnotationDTO[], pageIndex: number,
    scale: number = 1, offsetX: number = 0, offsetY: number = 0,
    selectedAnnotationId: string = ''): void {
    this.annotationRenderer.draw(
      context,
      annotations,
      pageIndex,
      new AnnotationRenderViewport(scale, offsetX, offsetY),
      selectedAnnotationId)
  }

  /** 提供无 Canvas 的命令生成入口，方便预览、调试和单元测试。 */
  buildAnnotationCommands(annotations: AnnotationDTO[], pageIndex: number,
    scale: number = 1, offsetX: number = 0, offsetY: number = 0,
    selectedAnnotationId: string = ''): AnnotationRenderCommand[] {
    return this.annotationEngine.buildPageCommands(
      annotations,
      pageIndex,
      new AnnotationRenderViewport(scale, offsetX, offsetY),
      selectedAnnotationId)
  }
}
