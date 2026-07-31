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
    onAsyncRendered?: () => void, isCurrentRender?: () => boolean,
    viewport?: AnnotationRenderViewport): boolean {
    const canvasWidth: number = context.width
    const canvasHeight: number = context.height
    if (canvasWidth <= 0 || canvasHeight <= 0) {
      return false
    }

    const pageWidthMm: number = page.width || 210
    const pageHeightMm: number = page.height || 297
    const finalScale: number = viewport !== undefined ?
      viewport.scale : canvasWidth / mmToPx(pageWidthMm) * zoom
    const renderWidth: number = mmToPx(pageWidthMm) * finalScale
    const renderHeight: number = mmToPx(pageHeightMm) * finalScale
    const offsetX: number = viewport !== undefined ?
      viewport.offsetX : (canvasWidth - renderWidth) / 2
    const offsetY: number = viewport !== undefined ?
      viewport.offsetY : (canvasHeight - renderHeight) / 2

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
      case 'text':
        RenderUtil.renderText(context, element, position.x, position.y, converter.getScale())
        break
      case 'PATH':
      case 'path':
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
        // ===== 形状元素：使用原生 Canvas 绘制 =====
        const t: string = element.type
        const isShape: boolean =
          t === 'rect' || t === 'ellipse' || t === 'circle' ||
          t === 'polygon' || t === 'polyline' ||
          t === 'line' || t === 'arc'
        const hasText: boolean = (element.textContent?.length ?? 0) > 0 ||
          (element.content?.length ?? 0) > 0
        if (isShape) {
          RenderUtil.renderShape(context, element, position.x, position.y,
            width, height, converter.getScale())
        } else if (element.pathData) {
          RenderUtil.renderPath(context, element, position.x, position.y,
            width, height, converter.getScale())
        } else if (hasText) {
          RenderUtil.renderText(context, element, position.x, position.y, converter.getScale())
        } else {
          RenderUtil.drawPlaceholder(context, position.x, position.y, width, height,
            `未知: ${element.type}`, '#FF0000')
        }
        break
    }
  }

  /**
   * 渲染形状元素（rect/ellipse/circle/polygon/polyline/line/arc）
   * 使用原生 Canvas API 绘制，同时应用描边和填充样式，
   * 样式优先级遵循 ElementPropertyUpdates 接口定义。
   */
  private static renderShape(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, width: number, height: number, scale: number): void {
    context.save()
    try {
      // ===== 描边样式 =====
      const strokeColor: string = element.strokeColor || element.color || '#000000'
      const lineWidthMm: number = element.lineWidth || element.strokeWidth || 0.25
      context.strokeStyle = strokeColor
      context.lineWidth = mmToPx(lineWidthMm) * scale

      // strokeStyle 优先（ElementEditToolbar 设置的样式）
      if (element.strokeStyle === 'dashed') {
        context.setLineDash([mmToPx(1.5) * scale, mmToPx(1.0) * scale])
      } else if (element.strokeStyle === 'dotted') {
        context.setLineDash([mmToPx(0.5) * scale, mmToPx(0.8) * scale])
      } else if (element.dashPattern) {
        context.setLineDash(RenderUtil.parseDashPattern(element.dashPattern))
      }
      if (element.lineCap) {
        context.lineCap = element.lineCap
      }
      if (element.lineJoin) {
        context.lineJoin = element.lineJoin
      }

      // ===== 填充样式 =====
      const fillColor: string | undefined = element.fillColor
      const hasFill: boolean = !!fillColor && fillColor.length > 0
      if (hasFill) {
        context.fillStyle = fillColor || ''
      }

      // ===== 按类型绘制 =====
      context.beginPath()
      const t: string = element.type
      if (t === 'rect') {
        // 矩形（支持圆角，默认无圆角）
        const rMm: number = element.rx || element.ry || 0
        const rPx: number = mmToPx(rMm) * scale
        const r: number = Math.min(rPx, Math.min(width, height) / 2)
        if (r > 0) {
          context.moveTo(x + r, y)
          context.lineTo(x + width - r, y)
          context.arcTo(x + width, y, x + width, y + r, r)
          context.lineTo(x + width, y + height - r)
          context.arcTo(x + width, y + height, x + width - r, y + height, r)
          context.lineTo(x + r, y + height)
          context.arcTo(x, y + height, x, y + height - r, r)
          context.lineTo(x, y + r)
          context.arcTo(x, y, x + r, y, r)
          context.closePath()
        } else {
          context.rect(x, y, width, height)
        }
      } else if (t === 'ellipse') {
        context.ellipse(x + width / 2, y + height / 2, width / 2, height / 2, 0, 0, Math.PI * 2)
      } else if (t === 'circle') {
        const r: number = Math.min(width, height) / 2
        context.arc(x + width / 2, y + height / 2, r, 0, Math.PI * 2)
      } else if (t === 'polygon' || t === 'polyline') {
      const pts: number[][] | undefined = element.points?.map(p => [p.x, p.y])
        if (pts && pts.length > 0) {
          const conv: CoordinateConverter = new CoordinateConverter(scale, x, y)
          for (let i: number = 0; i < pts.length; i++) {
            const p = conv.pageToCanvas(pts[i][0] || 0, pts[i][1] || 0)
            if (i === 0) {
              context.moveTo(p.x, p.y)
            } else {
              context.lineTo(p.x, p.y)
            }
          }
          if (t === 'polygon') {
            context.closePath()
          }
        }
      } else if (t === 'line') {
        const x1: number = x + mmToPx(element.x1 || 0) * scale
        const y1: number = y + mmToPx(element.y1 || 0) * scale
        const x2: number = x + mmToPx(element.x2 || (element.width || 0)) * scale
        const y2: number = y + mmToPx(element.y2 || (element.height || 0)) * scale
        context.moveTo(x1, y1)
        context.lineTo(x2, y2)
      } else if (t === 'arc') {
        const cx: number = x + mmToPx(element.cx || ((element.width || 0) / 2)) * scale
        const cy: number = y + mmToPx(element.cy || ((element.height || 0) / 2)) * scale
        const r: number = mmToPx(element.r || (Math.min(element.width || 0, element.height || 0) / 2)) * scale
        const startAngle: number = element.startAngle || 0
        const endAngle: number = element.endAngle || (Math.PI * 2)
        context.arc(cx, cy, r, startAngle, endAngle, !!element.sweepFlag)
      } else {
        context.rect(x, y, width, height)
      }

      if (hasFill) {
        context.fill()
      }
      if (element.pathStrokeEnabled !== false) {
        context.stroke()
      }
    } catch (error) {
      console.warn('[RenderUtil] 渲染形状失败:', error)
      RenderUtil.drawPlaceholder(context, x, y, width, height, 'SHAPE_ERR', '#FF0000')
    }
    context.restore()
  }

  private static renderText(context: CanvasRenderingContext2D, element: ElementDTO,
    x: number, y: number, scale: number): void {
    const content: string = element.textContent ?? element.content ?? ''
    if (content.length === 0) {
      return
    }

    context.save()
    try {
      // ===== 1. 字号解析 =====
      let fontSizePx: number = 0
      if (element.fontSize !== undefined && Number.isFinite(element.fontSize) && element.fontSize > 0) {
        fontSizePx = mmToPx(element.fontSize) * scale
      } else {
        fontSizePx = RenderUtil.resolveFontSizePx(element, scale)
      }
      fontSizePx = Math.max(1, fontSizePx)

      // ===== 2. 字体族 =====
      const fontFamily: string = element.fontFamily || 'SimSun, 宋体, serif'

      // ===== 3. 字重 =====
      let fontWeight: string = 'normal'
      if (element.fontWeight !== undefined) {
        fontWeight = element.fontWeight
      } else if (element.bold === true) {
        fontWeight = 'bold'
      }

      // ===== 4. 字形 =====
      let fontStyle: string = 'normal'
      if (element.fontStyle !== undefined) {
        fontStyle = element.fontStyle
      } else if (element.italic === true) {
        fontStyle = 'italic'
      }

      context.font = `${fontWeight} ${fontSizePx*2.5}px ${fontFamily}`

      // ===== 5. 颜色 =====
      const color: string = element.fontColor || element.color || '#000000'
      context.fillStyle = color

      // ===== 6. 对齐方式 =====
      const textAlign: string = element.textAlign || 'left'
      const alignMode: 'left' | 'center' | 'right' =
        textAlign === 'center' ? 'center' :
        textAlign === 'right' ? 'right' : 'left'
      context.textBaseline = 'top'

      // ===== 7. 字间距和行间距 =====
      const letterSpacingPx: number = mmToPx(element.letterSpacingMm ?? 0) * scale
      const lineSpacingPx: number = mmToPx(element.lineSpacingMm ?? 0) * scale

      // ===== 8. 斜体：用 skew transform 模拟 =====
      const isItalic: boolean = fontStyle === 'italic'
      const italicK: number = 0.2

      // ===== 9. 分行绘制（支持 \n 换行符） =====
      const lines: string[] = content.split('\n')
      const lineHeightPx: number = fontSizePx + lineSpacingPx

      // 预测量宽度（用于 boxWidthPx 为 0 时的 fallback）
      const lineWidths: number[] = new Array(lines.length)
      for (let i: number = 0; i < lines.length; i++) {
        lineWidths[i] = context.measureText(lines[i]).width
      }

      // 元素框宽度（作为对齐基准），若为 0 则使用最大行宽作为 fallback
      const boxWidthPx: number = mmToPx(element.width || 0) * scale
      const effectiveWidthPx: number = boxWidthPx > 0 ? boxWidthPx :
        lineWidths.length > 0 ? Math.max(...lineWidths) : 0

      // 保存基础状态，用于每行独立应用斜体变换
      context.save()

      for (let i: number = 0; i < lines.length; i++) {
        const line: string = lines[i]
        const lineY: number = y + i * lineHeightPx

        // 为每一行单独保存状态并应用带 y 轴补偿的斜体变换
        context.save()
        if (isItalic) {
          context.transform(1, 0, -italicK, 1, italicK * lineY, 0)
        }

        // 使用有效宽度计算对齐基准点
        let lineX: number = x
        if (alignMode === 'center') {
          lineX = x + effectiveWidthPx / 2
        } else if (alignMode === 'right') {
          lineX = x + effectiveWidthPx
        }

        if (letterSpacingPx === 0) {
          // 无字间距：使用 Canvas textAlign 机制
          context.textAlign = alignMode
          context.fillText(line, lineX, lineY)
        } else {
          // 有字间距：手动逐字符绘制，使用左对齐
          const totalWidth: number = RenderUtil.measureTextWithSpacing(
            context, line, letterSpacingPx)

          context.textAlign = 'left'

          // 根据对齐方式确定起始位置（基于有效宽度）
          let startX: number = x
          if (alignMode === 'center') {
            startX = x + (effectiveWidthPx - totalWidth) / 2
          } else if (alignMode === 'right') {
            startX = x + effectiveWidthPx - totalWidth
          }

          let currentX: number = startX
          for (let j: number = 0; j < line.length; j++) {
            const char: string = line.charAt(j)
            context.fillText(char, currentX, lineY)
            currentX += context.measureText(char).width + letterSpacingPx
          }

          // 恢复原对齐方式
          context.textAlign = alignMode
        }

        // 恢复到行保存前的状态（撤销斜体变换）
        context.restore()
      }

      // 恢复到基础状态
      context.restore()
    } catch (error) {
      console.warn('[RenderUtil] 渲染文本失败:', error)
    }
    context.restore()
  }

  /**
   * 计算含字间距的文本总宽度（逐字符累加）
   */
  private static measureTextWithSpacing(
    ctx: CanvasRenderingContext2D, text: string, letterSpacing: number
  ): number {
    if (text.length === 0) {
      return 0
    }
    let total: number = 0
    for (let i: number = 0; i < text.length; i++) {
      total += ctx.measureText(text.charAt(i)).width
    }
    total += Math.max(0, text.length - 1) * letterSpacing
    return total
  }

  /**
   * OFD 的字号与坐标统一按 mm 处理；对缺失或明显偏小的单行字号，
   * 使用文字外接框高度进行温和兜底。多行、竖排和密码格不使用整框高度，
   * 避免把多行文本错误放大。
   */
  private static resolveFontSizePx(element: ElementDTO, scale: number): number {
    const rawFontSizeMm: number = element.fontSize !== undefined &&
      Number.isFinite(element.fontSize) && element.fontSize > 0 ? element.fontSize : 0
    let fontSizePx: number = rawFontSizeMm > 0 ? mmToPx(rawFontSizeMm) * scale : 0
    const boxHeightPx: number = element.height > 0 ? mmToPx(element.height) * scale : 0
    const content: string = element.textContent ?? element.content ?? ''
    const singleHorizontalLine: boolean =
      !element.verticalLayout && !element.passwordGrid &&
      content.indexOf('\n') < 0 && content.indexOf('\r') < 0

    if (fontSizePx <= 0) {
      fontSizePx = boxHeightPx > 0 ? boxHeightPx * 0.86 : mmToPx(3.5) * scale
    } else if (singleHorizontalLine && boxHeightPx > 0 && fontSizePx < boxHeightPx * 0.55) {
      console.info('[RenderUtil] 字号明显偏小，按外接框校正: ' +
        String(fontSizePx) + 'px -> ' + String(boxHeightPx * 0.86) + 'px')
      fontSizePx = boxHeightPx * 0.86
    }

    return Math.max(1, fontSizePx)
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
      context.lineWidth = mmToPx(element.lineWidth || element.strokeWidth || 0.25) * scale

      // ===== strokeStyle 优先（ElementEditToolbar 设置的样式） =====
      if (element.strokeStyle === 'dashed') {
        context.setLineDash([mmToPx(1.5) * scale, mmToPx(1.0) * scale])
      } else if (element.strokeStyle === 'dotted') {
        context.setLineDash([mmToPx(0.5) * scale, mmToPx(0.8) * scale])
      } else if (element.dashPattern) {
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
