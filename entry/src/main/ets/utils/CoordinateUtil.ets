// utils/CoordinateUtil.ets
/**
 * 坐标转换工具
 * 核心功能：毫米 ↔ 像素 双向换算，以及视口缩放计算
 * 换算基准：1mm = 3.78px（96 DPI，即 1 英寸 = 96px，1 英寸 = 25.4mm）
 */

export interface Point {
  x: number
  y: number
}

// ============================================================
// 1. 基础换算（固定比例）
// ============================================================
/** 毫米转像素的比例常数（96 DPI） */
const MM_TO_PX = 3.78

/**
 * 毫米 → 像素
 * @param mm 毫米值
 * @returns 像素值
 */
export function mmToPx(mm: number): number {
  return mm * MM_TO_PX
}

/**
 * 像素 → 毫米
 * @param px 像素值
 * @returns 毫米值
 */
export function pxToMm(px: number): number {
  return px / MM_TO_PX
}

// ============================================================
// 2. 视口缩放计算
// ============================================================
/**
 * 计算“适应宽度”的缩放比例
 * 使页面宽度完全适配 Canvas 宽度
 * @param canvasWidth Canvas 宽度（px）
 * @param pageWidthMm 页面宽度（mm）
 * @returns 缩放比例
 */
export function calcFitWidthScale(canvasWidth: number, pageWidthMm: number): number {
  if (pageWidthMm <= 0) return 1
  // 增强健壮性：画布宽度为非正数时返回 1（避免除零或无穷）
  if (canvasWidth <= 0) return 1
  return canvasWidth / mmToPx(pageWidthMm)
}

/**
 * 计算“适应页面”的缩放比例
 * 使页面完全显示在 Canvas 内（取宽高缩放中较小的值）
 *
 * @param canvasWidth Canvas 宽度（px）
 * @param canvasHeight Canvas 高度（px）
 * @param pageWidthMm 页面宽度（mm）
 * @param pageHeightMm 页面高度（mm）
 * @param maxScale 最大缩放限制（默认 1，即不放大）
 * @returns 缩放比例
 */
export function calcFitPageScale(
  canvasWidth: number,
  canvasHeight: number,
  pageWidthMm: number,
  pageHeightMm: number,
  maxScale: number = 1
): number {
  if (pageWidthMm <= 0 || pageHeightMm <= 0) return 1
  // 增强健壮性：画布尺寸为非正数时返回 1
  if (canvasWidth <= 0 || canvasHeight <= 0) return 1
  const scaleX = canvasWidth / mmToPx(pageWidthMm)
  const scaleY = canvasHeight / mmToPx(pageHeightMm)
  return Math.min(scaleX, scaleY, maxScale)
}

/**
 * 计算“指定缩放比例”下的实际尺寸
 *
 * @param sizeMm 原始尺寸（mm）
 * @param scale 缩放比例
 * @returns 缩放后的像素值
 */
export function calcScaledSize(sizeMm: number, scale: number): number {
  return mmToPx(sizeMm) * scale
}

// ============================================================
// 3. 页面坐标 → 画布坐标（含缩放）
// ============================================================

/**
 * 坐标转换器类
 * 用于将页面坐标（mm）转换为 Canvas 绘制坐标（px）
 *
 * 使用场景：
 *   const converter = new CoordinateConverter(0.8)
 *   const { x, y } = converter.pageToCanvas(10, 20)
 *   ctx.fillRect(x, y, converter.mmToPx(30), converter.mmToPx(30))
 */
export class CoordinateConverter {
  private scale: number
  private offsetX: number = 0
  private offsetY: number = 0

  /**
   * @param scale 当前缩放比例（1 = 100%）
   * @param offsetX 水平偏移（用于平移/滚动）
   * @param offsetY 垂直偏移（用于平移/滚动）
   */
  constructor(scale: number = 1, offsetX: number = 0, offsetY: number = 0) {
    this.scale = scale
    this.offsetX = offsetX
    this.offsetY = offsetY
  }

  /** 毫米 → 像素（当前缩放下） */
  mmToPx(mm: number): number {
    return mm * MM_TO_PX * this.scale
  }

  /** 像素 → 毫米（当前缩放下） */
  pxToMm(px: number): number {
    // 增强健壮性：避免除以零（当 scale === 0 时）
    const factor = MM_TO_PX * this.scale
    if (factor === 0) return 0
    return px / factor
  }

  /**
   * 页面坐标（mm）→ Canvas 坐标（px）
   * @param xMm 页面 x 坐标（mm）
   * @param yMm 页面 y 坐标（mm）
   * @returns Canvas 坐标（px）
   */
  pageToCanvas(xMm: number, yMm: number): Point {
    const result: Point = {
      x: this.mmToPx(xMm) + this.offsetX,
      y: this.mmToPx(yMm) + this.offsetY,
    }
    return result
  }

  /**
   * Canvas 坐标（px）→ 页面坐标（mm）
   * 用于鼠标/触摸事件位置转换
   */
  canvasToPage(px: number, py: number): Point {
    const result: Point = {
      x: this.pxToMm(px - this.offsetX),
      y: this.pxToMm(py - this.offsetY),
    }
    return result
  }

  /** 更新缩放和偏移 */
  update(scale: number, offsetX: number, offsetY: number): void {
    this.scale = scale
    this.offsetX = offsetX
    this.offsetY = offsetY
  }

  /** 获取当前缩放 */
  getScale(): number {
    return this.scale
  }

  /** 获取当前偏移 */
  getOffset(): Point {
    const result: Point = { x: this.offsetX, y: this.offsetY }
    return result
  }
}

// ============================================================
// 4. 工具函数
// ============================================================

/**
 * 将毫米坐标数组转换为像素坐标数组
 * @param points 毫米坐标数组，如 [[10, 20], [30, 40]]
 * @param scale 缩放比例
 * @returns 像素坐标数组
 */
export function mmPointsToPx(points: number[][], scale: number = 1): number[][] {
  return points.map((point: number[]) => [mmToPx(point[0]) * scale, mmToPx(point[1]) * scale])
}

/**
 * 将毫米坐标字符串（JSON）转换为像素坐标数组
 * @param pathPointsJson JSON 字符串，如 "[[10,20],[30,40]]"
 * @param scale 缩放比例
 * @returns 像素坐标数组
 */
export function parsePathPoints(pathPointsJson: string, scale: number = 1): number[][] {
  try {
    const points = JSON.parse(pathPointsJson) as number[][]
    return mmPointsToPx(points, scale)
  } catch {
    return []
  }
}

/**
 * 限制数值范围
 */
export function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value))
}
/**使用参考
 * import { CoordinateConverter, calcFitWidthScale } from '../utils/CoordinateUtil'
import { PageDTO } from '../model/OfdTypes'

// 1. 计算适应宽度缩放
const scale = calcFitWidthScale(canvasWidth, page.width)

// 2. 创建坐标转换器
const converter = new CoordinateConverter(scale, 0, 0)

// 3. 绘制元素
function drawElement(ctx: CanvasRenderingContext2D, el: ElementDTO) {
const { x, y } = converter.pageToCanvas(el.x, el.y)
const w = converter.mmToPx(el.width)
const h = converter.mmToPx(el.height)

ctx.fillRect(x, y, w, h)
}

// 4. 交互：触摸位置转页面坐标
function onTouch(touchX: number, touchY: number) {
const { x, y } = converter.canvasToPage(touchX, touchY)
console.log(`用户在页面位置: ${x}mm, ${y}mm`)
}

// 5. 翻页时更新转换器
function goToPage(page: PageDTO) {
// 滚动偏移量更新
converter.update(scale, 0, -pageIndex * canvasHeight)
}*/
