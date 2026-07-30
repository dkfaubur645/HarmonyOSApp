// utils/RenderUtil.ets

import { PageDTO, ElementDTO } from '../model/OfdTypes'
import { mmToPx, CoordinateConverter } from './CoordinateUtil'
import { PathParser } from './PathParser'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import image from '@ohos.multimedia.image'

/**
 * 页面渲染引擎
 * 负责将 OFD 页面数据渲染到 Canvas 上
 */
export class RenderUtil {
  /**
   * 渲染一页 OFD 内容到 Canvas
   * 宽度填满 Canvas，高度等比缩放
   *
   * @param ctx Canvas 2D 上下文
   * @param page 页面数据
   * @param zoom 用户缩放倍数（默认 1.0）
   * @param translateX 水平平移偏移
   * @param translateY 垂直平移偏移
   * @param onComplete 渲染完成回调（可选）
   * @param isCurrentRender 判断是否为当前渲染版本的守卫函数（可选）
   * @param viewport 渲染视口（可选）
   * @returns 是否有后台渲染正在等待完成
   */

  static renderPage(
    ctx: CanvasRenderingContext2D,
    page: PageDTO,
    zoom: number = 1.0,
    translateX: number = 0,
    translateY: number = 0,
    onComplete?: () => void,
    isCurrentRender?: () => boolean,
    viewport?: AnnotationRenderViewport
  ): boolean {
    const canvasWidth = ctx.width ?? 0
    const canvasHeight = ctx.height ?? 0

    if (canvasWidth <= 0 || canvasHeight <= 0) {
      return false
    }

    const pageWidthMm = page.width || 210
    const pageHeightMm = page.height || 297

    const pagePxWidth = mmToPx(pageWidthMm)
    const pagePxHeight = mmToPx(pageHeightMm)
    const baseScale = canvasWidth / pagePxWidth
    const finalScale = baseScale * zoom

    const renderWidth = pagePxWidth * finalScale
    const renderHeight = pagePxHeight * finalScale

    const centerOffsetX = (canvasWidth - renderWidth) / 2
    const centerOffsetY = (canvasHeight - renderHeight) / 2

    const finalOffsetX = centerOffsetX + translateX
    const finalOffsetY = centerOffsetY + translateY

    ctx.clearRect(0, 0, canvasWidth, canvasHeight)

    ctx.fillStyle = '#E8E8E8'
    ctx.fillRect(0, 0, canvasWidth, canvasHeight)

    ctx.fillStyle = '#FFFFFF'
    ctx.fillRect(finalOffsetX, finalOffsetY, renderWidth, renderHeight)

    ctx.strokeStyle = '#CCCCCC'
    ctx.lineWidth = 1
    ctx.strokeRect(finalOffsetX, finalOffsetY, renderWidth, renderHeight)

    const converter = new CoordinateConverter(finalScale, finalOffsetX, finalOffsetY)

    if (page.elements) {
      for (const element of page.elements) {
        const elementX = converter.mmToPx(element.x ?? 0) + finalOffsetX
        const elementY = converter.mmToPx(element.y ?? 0) + finalOffsetY
        const elementW = converter.mmToPx(element.width ?? 0)
        const elementH = converter.mmToPx(element.height ?? 0)

        if (elementX + elementW >= 0 &&
            elementX <= canvasWidth &&
            elementY + elementH >= 0 &&
            elementY <= canvasHeight) {
          RenderUtil.renderElement(ctx, element, converter)
        }
      }
    }

    ctx.fillStyle = '#CCCCCC'
    ctx.font = '12px sans-serif'
    ctx.textAlign = 'end'
    ctx.textBaseline = 'bottom'
    ctx.fillText(
      `${page.pageIndex + 1}`,
      finalOffsetX + renderWidth - 16,
      finalOffsetY + renderHeight - 16
    )
    ctx.textAlign = 'start'
    ctx.textBaseline = 'alphabetic'

    if (onComplete && (!isCurrentRender || isCurrentRender())) {
      onComplete()
    }

    return false
  }

  /**
   * 渲染单个元素
   */
  static renderElement(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    converter: CoordinateConverter
  ): void {
    const pos = converter.pageToCanvas(element.x ?? 0, element.y ?? 0)
    const w = converter.mmToPx(element.width ?? 0)
    const h = converter.mmToPx(element.height ?? 0)
    // ✅ 调试：画红色边框（显示元素位置）
    ctx.save()
    // ctx.strokeStyle = '#FF0000'
    // ctx.lineWidth = 1
    // ctx.setLineDash([2, 2])
    // ctx.strokeRect(pos.x, pos.y, w, h)
    // ctx.restore()
    switch (element.type) {
      case 'TEXT':
        RenderUtil.renderText(ctx, element, pos.x, pos.y, converter.getScale())
        break
      case 'PATH':
        RenderUtil.renderPath(ctx, element, pos.x, pos.y, w, h, converter.getScale())
        break
      case 'IMAGE':
        RenderUtil.renderImage(ctx, element, pos.x, pos.y, w, h)
        break
      case 'SEAL':
        RenderUtil.renderSeal(ctx, element, pos.x, pos.y, w, h)
        break
      default:
        RenderUtil.renderUnknown(ctx, element, pos.x, pos.y, w, h)
        break
    }
  }

  // ============================================================
  // 私有渲染方法
  // ============================================================

  /**
   * 渲染文本元素
   */
  private static renderText(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    x: number,
    y: number,
    scale: number
  ): void {
    ctx.save()
    try {
      const content = element.content ?? ''
      if (content === '') {
        ctx.restore()
        return
      }

      // ===== 1. 字体样式 =====
      const fontSize = mmToPx(element.fontSize ?? 12) * scale
      const fontFamily = element.fontFamily ?? 'sans-serif'
      const fontWeight = element.bold ? 'bold' : 'normal'
      const fontStyle = element.italic ? 'italic' : 'normal'
      ctx.font = `${fontStyle} ${fontWeight} ${fontSize*2.5}px ${fontFamily}`

      // ===== 2. 颜色 =====
      ctx.fillStyle = element.color ?? '#000000'

      // ===== 3. 对齐方式 =====
      ctx.textAlign = 'left'
      ctx.textBaseline = 'top'

      // ===== 4. 字间距和行距 =====
      const letterSpacingPx = mmToPx(element.letterSpacingMm ?? 0) * scale
      const lineSpacingPx = mmToPx(element.lineSpacingMm ?? 0) * scale

      // ===== 5. 分行绘制 =====
      const lines = content.split('\n')
      const lineHeight = fontSize + lineSpacingPx

      for (let i = 0; i < lines.length; i++) {
        const line = lines[i]
        let lineY = y + i * lineHeight
        if(i==0){
          lineY = y
        }

        // 如果没有字间距，直接绘制整行
        if (letterSpacingPx === 0) {
          ctx.fillText(line, x, lineY)
        } else {
          // 有字间距，逐字符绘制
          let currentX = x
          for (let j = 0; j < line.length; j++) {
            const char = line.charAt(j)
            ctx.fillText(char, currentX, lineY)
            currentX += ctx.measureText(char).width + letterSpacingPx
          }
        }
      }

    } catch (e) {
      console.warn('[RenderUtil] 渲染文本失败:', e)
    }
    ctx.restore()
  }

  /**
   * 渲染路径元素
   */
  private static renderPath(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    x: number,
    y: number,
    w: number,
    h: number,
    scale: number
  ): void {
    ctx.save()
    try {
      if (element.pathData) {
        // 设置描边样式
        ctx.strokeStyle = element.strokeColor ?? '#000000'
        ctx.lineWidth = (element.lineWidth ?? 1) * scale

        // 虚线样式
        if (element.dashPattern) {
          const dashArray = RenderUtil.parseDashPattern(element.dashPattern)
          if (dashArray.length > 0) {
            ctx.setLineDash(dashArray)
          }
        }

        // 线帽和连接
        if (element.lineCap) {
          ctx.lineCap = element.lineCap as CanvasLineCap
        }
        if (element.lineJoin) {
          ctx.lineJoin = element.lineJoin as CanvasLineJoin
        }

        // 使用 PathParser 绘制路径
        const pathCommands = PathParser.parse(element.pathData)
        if (pathCommands.length > 0) {
          ctx.beginPath()
          // 先描边，传入元素位置偏移
          PathParser.draw(ctx, element.pathData, scale, x, y)
          ctx.stroke()

          // 如果有填充
          if (element.fillColor) {
            ctx.beginPath()
            ctx.fillStyle = element.fillColor
            // 重新绘制路径用于填充，传入元素位置偏移
            PathParser.draw(ctx, element.pathData, scale, x, y)
            ctx.fill()
          }
        } else {
          RenderUtil.drawPlaceholder(ctx, x, y, w, h, 'PATH', '#007AFF')
        }
      } else {
        RenderUtil.drawPlaceholder(ctx, x, y, w, h, 'PATH', '#007AFF')
      }
    } catch (e) {
      console.warn('[RenderUtil] 渲染路径失败:', e)
      RenderUtil.drawPlaceholder(ctx, x, y, w, h, 'PATH', '#FF0000')
    }
    ctx.restore()
  }

  /**
   * 渲染图片元素
   */
  private static renderImage(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    x: number,
    y: number,
    w: number,
    h: number
  ): void {
    ctx.save()
    try {
      if (element.imageBase64) {
        const img: image.ImageSource = image.createImageSource(element.imageBase64)
        img.createPixelMap().then((pixelMap: image.PixelMap) => {
          ctx.drawImage(pixelMap, x, y, w, h)
        }).catch((err: Error) => {
          console.error('[RenderUtil] 创建 PixelMap 失败:', err)
        })
      } else {
        ctx.fillStyle = '#E8F0FE'
        ctx.fillRect(x, y, w, h)
        ctx.strokeStyle = '#007AFF'
        ctx.lineWidth = 1
        ctx.strokeRect(x, y, w, h)
        ctx.fillStyle = '#007AFF88'
        ctx.font = '20px sans-serif'
        ctx.textAlign = 'center'
        ctx.textBaseline = 'middle'
        ctx.fillText('🖼️', x + w / 2, y + h / 2)
      }
    } catch (e) {
      console.warn('[RenderUtil] 渲染图片失败:', e)
      ctx.fillStyle = '#E8F0FE'
      ctx.fillRect(x, y, w, h)
      ctx.strokeStyle = '#FF0000'
      ctx.lineWidth = 1
      ctx.strokeRect(x, y, w, h)
    }
    ctx.restore()
  }

  /**
   * 渲染印章元素
   */
  private static renderSeal(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    x: number,
    y: number,
    w: number,
    h: number
  ): void {
    ctx.save()
    try {
      // ===== 1. 如果有图片数据，直接绘制图片 =====
      if (element.imageBase64) {
        // 方法1：使用 ImageBitmap
        const img = new ImageBitmap(element.imageBase64)
        ctx.drawImage(img, x, y, w, h)
        ctx.restore()
        return
      }

      // ===== 2. 否则绘制标准红色圆形印章 =====
      // 背景（半透明红）
      ctx.fillStyle = 'rgba(255, 0, 0, 0.15)'
      ctx.fillRect(x, y, w, h)

      // 红色边框（粗线）
      ctx.strokeStyle = '#CC0000'
      ctx.lineWidth = 2
      ctx.strokeRect(x, y, w, h)

      // 印章文字
      ctx.fillStyle = '#CC0000'
      ctx.font = `bold ${Math.min(w, h) * 0.3}px sans-serif`
      ctx.textAlign = 'center'
      ctx.textBaseline = 'middle'

    } catch (e) {
      console.warn('[RenderUtil] 渲染印章失败:', e)
      // 绘制错误占位
      ctx.fillStyle = '#FFE0E0'
      ctx.fillRect(x, y, w, h)
      ctx.strokeStyle = '#FF0000'
      ctx.lineWidth = 1
      ctx.strokeRect(x, y, w, h)
      ctx.fillStyle = '#FF0000'
      ctx.font = '12px sans-serif'
      ctx.textAlign = 'center'
      ctx.textBaseline = 'middle'
      ctx.fillText('❌', x + w / 2, y + h / 2)
    }
    ctx.restore()
  }

  /**
   * 渲染未知类型元素
   */
  private static renderUnknown(
    ctx: CanvasRenderingContext2D,
    element: ElementDTO,
    x: number,
    y: number,
    w: number,
    h: number
  ): void {
    ctx.save()
    try {
      ctx.strokeStyle = '#FF0000'
      ctx.lineWidth = 1
      ctx.setLineDash([4, 4])
      ctx.strokeRect(x, y, w, h)
      ctx.fillStyle = '#FF000088'
      ctx.font = '12px sans-serif'
      ctx.textAlign = 'left'
      ctx.textBaseline = 'top'
      ctx.fillText('未知: ' + element.type, x + 4, y + 16)
    } catch (e) {
      console.warn('[RenderUtil] 渲染未知类型失败:', e)
    }
    ctx.restore()
  }

  /**
   * 绘制占位框
   */
  private static drawPlaceholder(
    ctx: CanvasRenderingContext2D,
    x: number,
    y: number,
    w: number,
    h: number,
    label: string,
    color: string
  ): void {
    ctx.save()
    ctx.strokeStyle = color
    ctx.lineWidth = 1
    ctx.setLineDash([3, 3])
    ctx.strokeRect(x, y, w, h)
    ctx.fillStyle = color + '22'
    ctx.font = '12px sans-serif'
    ctx.textAlign = 'left'
    ctx.textBaseline = 'top'
    ctx.fillText(label, x + 8, y + 8)
    ctx.restore()
  }

  /**
   * 解析 dashPattern（string → number[]）
   */
  private static parseDashPattern(dashPattern: string): number[] {
    try {
      // 尝试解析为 JSON 数组
      const parsed: number[] = JSON.parse(dashPattern)
      if (Array.isArray(parsed)) {
        return parsed.filter((n: number) => !isNaN(n)).map((n: number) => Number(n))
      }
    } catch {
      // 如果不是 JSON，尝试按逗号分割
      const parts: string[] = dashPattern.split(',').map((s: string) => s.trim())
      const result: number[] = []
      for (const part of parts) {
        const num: number = parseFloat(part)
        if (!isNaN(num)) {
          result.push(num)
        }
      }
      return result
    }
    return []
  }
}