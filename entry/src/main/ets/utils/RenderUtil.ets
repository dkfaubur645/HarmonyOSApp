import { AnnotationRenderEngine } from '../business/AnnotationRenderEngine'
import { AnnotationCanvasRenderer } from '../components/AnnotationCanvasRenderer'
import { AnnotationDTO, ElementDTO, PageDTO } from '../model/OfdTypes'
import { AnnotationRenderCommand, AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { CoordinateConverter, mmToPx } from './CoordinateUtil'
import { PathParser } from './PathParser'
import image from '@ohos.multimedia.image'
import util from '@ohos.util'

/**
 * 页面渲染统一入口。
 * B 负责正文画布和刷新时机，C 在同一 Canvas 上追加批注绘制。
 */
export class RenderUtil {
  private readonly annotationEngine: AnnotationRenderEngine = new AnnotationRenderEngine()
  private readonly annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()

  /** 绘制 OFD 正文。批注应在该方法完成后绘制，以保证位于正文上层。 */
  static renderPage(context: CanvasRenderingContext2D, page: PageDTO, zoom: number = 1,
    onAsyncRendered?: () => void, isCurrentRender?: () => boolean): boolean {
    const canvasWidth: number = context.width
    const canvasHeight: number = context.height
    if (canvasWidth <= 0 || canvasHeight <= 0) {
      return false
    }

    const pageWidthMm: number = page.width || 210
    const pageHeightMm: number = page.height || 297
    const finalScale: number = canvasWidth / mmToPx(pageWidthMm) * zoom
    const renderWidth: number = mmToPx(pageWidthMm) * finalScale
    const renderHeight: number = mmToPx(pageHeightMm) * finalScale
    const offsetX: number = (canvasWidth - renderWidth) / 2
    const offsetY: number = (canvasHeight - renderHeight) / 2

    context.clearRect(0, 0, canvasWidth, canvasHeight)
    context.fillStyle = '#E8E8E8'
    context.fillRect(0, 0, canvasWidth, canvasHeight)
    context.fillStyle = '#FFFFFF'
    context.fillRect(offsetX, offsetY, renderWidth, renderHeight)
    context.strokeStyle = '#CCCCCC'
    context.lineWidth = 1
    context.strokeRect(offsetX, offsetY, renderWidth, renderHeight)

    const converter: CoordinateConverter = new CoordinateConverter(finalScale, offsetX, offsetY)
    if (page.pageBackgroundBase64) {
      RenderUtil.renderPageBackground(
        context, page, converter, offsetX, offsetY, renderWidth, renderHeight,
        onAsyncRendered, isCurrentRender)
      return true
    }
    RenderUtil.renderElements(context, page, converter, onAsyncRendered, isCurrentRender)
    RenderUtil.renderPageNumber(context, page, offsetX, offsetY, renderWidth, renderHeight)
    return false
  }

  private static renderElements(context: CanvasRenderingContext2D, page: PageDTO,
    converter: CoordinateConverter, onAsyncRendered?: () => void,
    isCurrentRender?: () => boolean): void {
    for (const element of page.elements) {
      if (!element.isDeleted) {
        RenderUtil.renderElement(context, element, converter, onAsyncRendered, isCurrentRender)
      }
    }
  }

  private static renderPageNumber(context: CanvasRenderingContext2D, page: PageDTO,
    offsetX: number, offsetY: number, renderWidth: number, renderHeight: number): void {
    context.fillStyle = '#CCCCCC'
    context.font = '12px sans-serif'
    context.textAlign = 'end'
    context.textBaseline = 'bottom'
    context.fillText(`${page.pageIndex + 1}`, offsetX + renderWidth - 16, offsetY + renderHeight - 16)
    context.textAlign = 'start'
    context.textBaseline = 'alphabetic'
  }

  private static renderPageBackground(context: CanvasRenderingContext2D, page: PageDTO,
    converter: CoordinateConverter, offsetX: number, offsetY: number,
    renderWidth: number, renderHeight: number, onAsyncRendered?: () => void,
    isCurrentRender?: () => boolean): void {
    try {
      const data: ArrayBuffer = RenderUtil.decodeBase64Image(page.pageBackgroundBase64 || '')
      const source: image.ImageSource = image.createImageSource(data)
      source.createPixelMap().then((pixelMap: image.PixelMap) => {
        if (isCurrentRender !== undefined && !isCurrentRender()) {
          return
        }
        context.drawImage(pixelMap, offsetX, offsetY, renderWidth, renderHeight)
        RenderUtil.renderElements(context, page, converter, onAsyncRendered, isCurrentRender)
        RenderUtil.renderPageNumber(context, page, offsetX, offsetY, renderWidth, renderHeight)
        if (onAsyncRendered !== undefined) {
          onAsyncRendered()
        }
      }).catch((error: Error) => {
        if (isCurrentRender !== undefined && !isCurrentRender()) {
          return
        }
        console.warn('[RenderUtil] PDF 页面背景解码失败:', error)
        RenderUtil.renderElements(context, page, converter, onAsyncRendered, isCurrentRender)
        RenderUtil.renderPageNumber(context, page, offsetX, offsetY, renderWidth, renderHeight)
        if (onAsyncRendered !== undefined) {
          onAsyncRendered()
        }
      })
    } catch (error) {
      console.warn('[RenderUtil] PDF 页面背景渲染失败:', error)
      RenderUtil.renderElements(context, page, converter)
      RenderUtil.renderPageNumber(context, page, offsetX, offsetY, renderWidth, renderHeight)
      if (onAsyncRendered !== undefined) {
        onAsyncRendered()
      }
    }
  }

  private static decodeBase64Image(value: string): ArrayBuffer {
    const markerIndex: number = value.indexOf('base64,')
    const base64: string = markerIndex >= 0 ? value.substring(markerIndex + 7) : value
    const helper: util.Base64Helper = new util.Base64Helper()
    const bytes: Uint8Array = helper.decodeSync(base64)
    return bytes.buffer as ArrayBuffer
  }

  /** 绘制单个正文元素。 */
  static renderElement(context: CanvasRenderingContext2D, element: ElementDTO,
    converter: CoordinateConverter, onAsyncRendered?: () => void,
    isCurrentRender?: () => boolean): void {
    const position = converter.pageToCanvas(element.x, element.y)
    const width: number = converter.mmToPx(element.width)
    const height: number = converter.mmToPx(element.height)

    switch (element.type) {
      case 'TEXT':
        RenderUtil.renderText(context, element, position.x, position.y, converter.getScale())
        break
      case 'PATH':
        RenderUtil.renderPath(context, element, position.x, position.y, width, height, converter.getScale())
        break
      case 'IMAGE':
        RenderUtil.renderImage(context, element, position.x, position.y, width, height,
          converter.getScale(), onAsyncRendered, isCurrentRender)
        break
      case 'SEAL':
        RenderUtil.renderSeal(context, element, position.x, position.y, width, height,
          converter.getScale(), onAsyncRendered, isCurrentRender)
        break
      default:
        RenderUtil.drawPlaceholder(context, position.x, position.y, width, height,
          `未知: ${element.type}`, '#FF0000')
        break
    }
  }

  private static renderText(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, scale: number): void {
    const content: string = element.content || ''
    if (content === '') {
      return
    }

    context.save()
    try {
      const fontSize: number = mmToPx(element.fontSize || 12) * scale
      const fontFamily: string = element.fontFamily || 'sans-serif'
      const fontWeight: string = element.bold ? 'bold' : 'normal'
      const fontStyle: string = element.italic ? 'italic' : 'normal'
      context.font = `${fontStyle} ${fontWeight} ${fontSize}px ${fontFamily}`
      context.fillStyle = element.color || '#000000'
      context.textAlign = element.textAlign || 'left'
      context.textBaseline = 'top'
      context.fillText(content, x, y)
    } catch (error) {
      console.warn('[RenderUtil] 渲染文本失败:', error)
    }
    context.restore()
  }

  private static renderPath(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, width: number, height: number, scale: number): void {
    if (!element.pathData) {
      RenderUtil.drawPlaceholder(context, x, y, width, height, 'PATH', '#007AFF')
      return
    }

    context.save()
    try {
      context.strokeStyle = element.strokeColor || '#000000'
      context.lineWidth = mmToPx(element.lineWidth || 0.25) * scale
      if (element.dashPattern) {
        context.setLineDash(RenderUtil.parseDashPattern(element.dashPattern))
      }
      if (element.lineCap) {
        context.lineCap = element.lineCap
      }
      if (element.lineJoin) {
        context.lineJoin = element.lineJoin
      }

      context.beginPath()
      const converter: CoordinateConverter = new CoordinateConverter(scale)
      const pageOffset = converter.getOffset()
      const pathOffsetX: number = element.pathLocalCoords === false ? pageOffset.x : x
      const pathOffsetY: number = element.pathLocalCoords === false ? pageOffset.y : y
      PathParser.draw(context, element.pathData, scale, pathOffsetX, pathOffsetY)
      if (element.pathFillEnabled && element.fillColor) {
        context.fillStyle = element.fillColor
        context.fill()
      }
      if (element.pathStrokeEnabled !== false) {
        context.stroke()
      }
    } catch (error) {
      console.warn('[RenderUtil] 渲染路径失败:', error)
      RenderUtil.drawPlaceholder(context, x, y, width, height, 'PATH', '#FF0000')
    }
    context.restore()
  }

  private static renderImage(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, width: number, height: number, scale: number,
    onAsyncRendered?: () => void, isCurrentRender?: () => boolean): void {
    if (!element.imageBase64) {
      RenderUtil.drawPlaceholder(context, x, y, width, height, 'IMAGE', '#007AFF')
      return
    }

    try {
      const source: image.ImageSource = image.createImageSource(
        RenderUtil.decodeBase64Image(element.imageBase64))
      source.createPixelMap().then((pixelMap: image.PixelMap) => {
        if (isCurrentRender !== undefined && !isCurrentRender()) {
          return
        }
        pixelMap.getImageInfo().then((info: image.ImageInfo) => {
          if (isCurrentRender !== undefined && !isCurrentRender()) {
            return
          }
          let drawWidth: number = width
          let drawHeight: number = height
          const sourceRatio: number = info.size.height > 0 ? info.size.width / info.size.height : 0
          const targetRatio: number = height > 0 ? width / height : 0
          const ratioDifference: number = sourceRatio > 0 && targetRatio > 0 ?
            Math.max(sourceRatio / targetRatio, targetRatio / sourceRatio) : 1
          if (ratioDifference > 1.35) {
            drawWidth = Math.min(width, info.size.width * scale)
            drawHeight = Math.min(height, info.size.height * scale)
            console.info('[RenderUtil] 修正异常图片尺寸: ' +
              String(width) + 'x' + String(height) + ' -> ' +
              String(drawWidth) + 'x' + String(drawHeight))
          }
          context.drawImage(pixelMap, x, y, drawWidth, drawHeight)
          if (onAsyncRendered !== undefined) {
            onAsyncRendered()
          }
        }).catch((error: Error) => {
          console.warn('[RenderUtil] 图片尺寸读取失败:', error)
          if (isCurrentRender !== undefined && !isCurrentRender()) {
            return
          }
          context.drawImage(pixelMap, x, y, width, height)
          if (onAsyncRendered !== undefined) {
            onAsyncRendered()
          }
        })
      }).catch((error: Error) => {
        console.warn('[RenderUtil] 图片解码失败:', error)
        RenderUtil.drawPlaceholder(context, x, y, width, height, 'IMAGE', '#FF0000')
      })
    } catch (error) {
      console.warn('[RenderUtil] 渲染图片失败:', error)
      RenderUtil.drawPlaceholder(context, x, y, width, height, 'IMAGE', '#FF0000')
    }
  }

  private static renderSeal(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, width: number, height: number, scale: number,
    onAsyncRendered?: () => void, isCurrentRender?: () => boolean): void {
    if (element.imageBase64) {
      RenderUtil.renderImage(context, element, x, y, width, height, scale,
        onAsyncRendered, isCurrentRender)
      return
    }
    RenderUtil.drawPlaceholder(context, x, y, width, height, 'SEAL', '#CC0000')
  }

  private static drawPlaceholder(context: CanvasRenderingContext2D, x: number, y: number,
    width: number, height: number, label: string, color: string): void {
    context.save()
    context.strokeStyle = color
    context.lineWidth = 1
    context.setLineDash([3, 3])
    context.strokeRect(x, y, width, height)
    context.fillStyle = color
    context.font = '12px sans-serif'
    context.textAlign = 'left'
    context.textBaseline = 'top'
    context.fillText(label, x + 8, y + 8)
    context.restore()
  }

  private static parseDashPattern(dashPattern: string): number[] {
    const result: number[] = []
    const normalized: string = dashPattern.replace('[', '').replace(']', '')
    const parts: string[] = normalized.split(',')
    for (const part of parts) {
      const value: number = parseFloat(part.trim())
      if (!isNaN(value)) {
        result.push(value)
      }
    }
    return result
  }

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
