// utils/ElementHitTestUtil.ets
import { ElementDTO, Point, ElementType } from '../model/OfdTypes'
import { mmToPx, pxToMm } from './CoordinateUtil'

/** 控制点类型枚举 */
export type HandleType =
  | 'topLeft' | 'topCenter' | 'topRight'
  | 'middleRight' | 'bottomRight' | 'bottomCenter'
  | 'bottomLeft' | 'middleLeft'

/** 控制点光标样式 */
export type CursorStyle =
  | 'nwse-resize' | 'ns-resize' | 'nesw-resize'
  | 'ew-resize' | 'move' | 'default'

/** 控制点信息 */
export interface HandleInfo {
  type: HandleType
  x: number
  y: number
  cursor: CursorStyle
}

/** 命中检测结果 */
export interface HitTestResult {
  hit: boolean
  element: ElementDTO | null
  handle: HandleType | null
  distance: number
}

/** 矩形边界（px 单位） */
export interface RectBounds {
  x: number
  y: number
  width: number
  height: number
  rotation: number
}

/** 默认命中阈值（px） */
const DEFAULT_HIT_THRESHOLD: number = 5

/** 控制点命中半径（px） */
const HANDLE_HIT_RADIUS: number = 10

/** 控制点尺寸（px） */
const HANDLE_SIZE: number = 16

export class ElementHitTestUtil {

  /**
   * 命中检测主入口：从顶层元素开始检测
   */
  static hitTest(
    pointPx: Point,
    elements: ElementDTO[],
    scale: number = 1,
    offsetX: number = 0,
    offsetY: number = 0
  ): HitTestResult {
    for (let i = elements.length - 1; i >= 0; i--) {
      const el = elements[i]
      if (el.isDeleted) {
        continue
      }
      const result = ElementHitTestUtil.hitTestElement(pointPx, el, scale, offsetX, offsetY)
      if (result.hit) {
        return result
      }
    }
    return { hit: false, element: null, handle: null, distance: Infinity } as HitTestResult
  }

  /**
   * 单元素命中检测
   */
  static hitTestElement(
    pointPx: Point,
    element: ElementDTO,
    scale: number,
    offsetX: number,
    offsetY: number
  ): HitTestResult {
    const handle = ElementHitTestUtil.hitTestHandles(pointPx, element, scale, offsetX, offsetY)
    if (handle) {
      return { hit: true, element: element, handle: handle, distance: 0 } as HitTestResult
    }

    const bounds = ElementHitTestUtil.getElementBoundsPx(element, scale, offsetX, offsetY)
    const elementType = ElementHitTestUtil.normalizeType(element.type)

    switch (elementType) {
      case 'rect':
      case 'ellipse':
      case 'circle':
      case 'text':
      case 'line':
      case 'path':
      case 'arc':
      case 'polyline':
      case 'polygon':
        return ElementHitTestUtil.hitTestByType(pointPx, element, bounds, scale)
      default:
        if (ElementHitTestUtil.pointInRotatedRect(pointPx, bounds)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        break
    }

    return { hit: false, element: element, handle: null, distance: Infinity } as HitTestResult
  }

  // ============================================================
  // 1. 点与矩形命中检测（支持旋转）
  // ============================================================

  static pointInRotatedRect(point: Point, rect: RectBounds): boolean {
    const cos = Math.cos(-rect.rotation * Math.PI / 180)
    const sin = Math.sin(-rect.rotation * Math.PI / 180)
    const cx = rect.x + rect.width / 2
    const cy = rect.y + rect.height / 2
    const dx = point.x - cx
    const dy = point.y - cy
    const localX = dx * cos - dy * sin + rect.width / 2
    const localY = dx * sin + dy * cos + rect.height / 2
    return localX >= 0 && localX <= rect.width && localY >= 0 && localY <= rect.height
  }

  // ============================================================
  // 2. 点与椭圆/正圆命中检测
  // ============================================================

  static pointInEllipse(
    point: Point,
    centerX: number,
    centerY: number,
    radiusA: number,
    radiusB: number
  ): boolean {
    if (radiusA <= 0 || radiusB <= 0) {
      return false
    }
    const dx = point.x - centerX
    const dy = point.y - centerY
    return (dx * dx) / (radiusA * radiusA) + (dy * dy) / (radiusB * radiusB) <= 1
  }

  static pointInCircle(
    point: Point,
    centerX: number,
    centerY: number,
    radius: number
  ): boolean {
    const dist = ElementHitTestUtil.distanceToPoint(point.x, point.y, centerX, centerY)
    return dist <= radius
  }

  // ============================================================
  // 3. 点与路径命中检测
  // ============================================================

  static distanceToSegment(
    px: number, py: number,
    x1: number, y1: number,
    x2: number, y2: number
  ): number {
    const dx = x2 - x1
    const dy = y2 - y1
    const lenSq = dx * dx + dy * dy
    if (lenSq === 0) {
      return ElementHitTestUtil.distanceToPoint(px, py, x1, y1)
    }
    let t = ((px - x1) * dx + (py - y1) * dy) / lenSq
    t = Math.max(0, Math.min(1, t))
    const projX = x1 + t * dx
    const projY = y1 + t * dy
    return ElementHitTestUtil.distanceToPoint(px, py, projX, projY)
  }

  static hitTestPath(
    point: Point,
    pointsPx: Point[],
    isClosed: boolean,
    threshold: number = DEFAULT_HIT_THRESHOLD
  ): HitTestResult {
    if (pointsPx.length < 2) {
      return { hit: false, element: null, handle: null, distance: Infinity } as HitTestResult
    }

    let minDist = Infinity
    const segCount = isClosed ? pointsPx.length : pointsPx.length - 1
    for (let i = 0; i < segCount; i++) {
      const p1 = pointsPx[i]
      const p2 = pointsPx[(i + 1) % pointsPx.length]
      const dist = ElementHitTestUtil.distanceToSegment(point.x, point.y, p1.x, p1.y, p2.x, p2.y)
      if (dist < minDist) {
        minDist = dist
      }
    }

    if (isClosed && ElementHitTestUtil.pointInPolygon(point, pointsPx)) {
      return { hit: true, element: null, handle: null, distance: 0 } as HitTestResult
    }

    return { hit: minDist <= threshold, element: null, handle: null, distance: minDist } as HitTestResult
  }

  private static pointInPolygon(point: Point, polygon: Point[]): boolean {
    let inside = false
    const n = polygon.length
    for (let i = 0, j = n - 1; i < n; j = i++) {
      const xi = polygon[i].x
      const yi = polygon[i].y
      const xj = polygon[j].x
      const yj = polygon[j].y
      const intersect = ((yi > point.y) !== (yj > point.y)) &&
        (point.x < (xj - xi) * (point.y - yi) / (yj - yi) + xi)
      if (intersect) {
        inside = !inside
      }
    }
    return inside
  }

  // ============================================================
  // 4. 点与弧线命中检测
  // ============================================================

  static hitTestArc(
    point: Point,
    centerX: number,
    centerY: number,
    radiusX: number,
    radiusY: number,
    startAngle: number,
    sweepAngle: number,
    threshold: number = DEFAULT_HIT_THRESHOLD
  ): boolean {
    const dist = ElementHitTestUtil.distanceToArc(
      point, centerX, centerY, radiusX, radiusY, startAngle, sweepAngle
    )
    return dist <= threshold
  }

  private static distanceToArc(
    point: Point,
    cx: number, cy: number,
    rx: number, ry: number,
    startAngle: number, sweepAngle: number
  ): number {
    const steps = Math.max(8, Math.floor(Math.abs(sweepAngle) * 16 / Math.PI))
    let minDist = Infinity
    for (let i = 0; i <= steps; i++) {
      const t = startAngle + (sweepAngle * i / steps)
      const ax = cx + rx * Math.cos(t)
      const ay = cy + ry * Math.sin(t)
      const dist = ElementHitTestUtil.distanceToPoint(point.x, point.y, ax, ay)
      if (dist < minDist) {
        minDist = dist
      }
    }
    return minDist
  }

  // ============================================================
  // 5. 8 个控制点位置计算
  // ============================================================

  static getHandles(element: ElementDTO, scale: number = 1): HandleInfo[] {
    const bounds = ElementHitTestUtil.getElementBoundsPx(element, scale, 0, 0)
    return ElementHitTestUtil.buildHandles(bounds)
  }

  // ============================================================
  // 6. 控制点命中检测
  // ============================================================

  static hitTestHandles(
    point: Point,
    element: ElementDTO,
    scale: number = 1,
    offsetX: number = 0,
    offsetY: number = 0
  ): HandleType | null {
    const bounds = ElementHitTestUtil.getElementBoundsPx(element, scale, offsetX, offsetY)
    const handles = ElementHitTestUtil.buildHandles(bounds)
    for (const handle of handles) {
      const dist = ElementHitTestUtil.distanceToPoint(point.x, point.y, handle.x, handle.y)
      if (dist <= HANDLE_HIT_RADIUS) {
        return handle.type
      }
    }
    return null
  }

  private static buildHandles(bounds: RectBounds): HandleInfo[] {
    const cx = bounds.x + bounds.width / 2
    const cy = bounds.y + bounds.height / 2
    const x = bounds.x
    const y = bounds.y
    const w = bounds.width
    const h = bounds.height

    return [
      { type: 'topLeft',     x: x, y: y, cursor: 'nwse-resize' },
      { type: 'topCenter',   x: cx, y: y, cursor: 'ns-resize' },
      { type: 'topRight',    x: x + w, y: y, cursor: 'nesw-resize' },
      { type: 'middleRight', x: x + w, y: cy, cursor: 'ew-resize' },
      { type: 'bottomRight', x: x + w, y: y + h, cursor: 'nwse-resize' },
      { type: 'bottomCenter',x: cx, y: y + h, cursor: 'ns-resize' },
      { type: 'bottomLeft',  x: x, y: y + h, cursor: 'nesw-resize' },
      { type: 'middleLeft',  x: x, y: cy, cursor: 'ew-resize' },
    ]
  }

  // ============================================================
  // 7. 坐标转换工具
  // ============================================================

  static mmToPxCoord(xMm: number, yMm: number, scale: number, offsetX: number, offsetY: number): Point {
    return {
      x: mmToPx(xMm) * scale + offsetX,
      y: mmToPx(yMm) * scale + offsetY,
    }
  }

  static pxToMmCoord(px: number, py: number, scale: number, offsetX: number, offsetY: number): Point {
    return {
      x: pxToMm((px - offsetX) / scale),
      y: pxToMm((py - offsetY) / scale),
    }
  }

  // ============================================================
  // 8. 辅助方法
  // ============================================================

  static getElementBoundsPx(
    element: ElementDTO,
    scale: number = 1,
    offsetX: number = 0,
    offsetY: number = 0
  ): RectBounds {
    const x = mmToPx(element.x) * scale + offsetX
    const y = mmToPx(element.y) * scale + offsetY
    const w = mmToPx(element.width) * scale
    const h = mmToPx(element.height) * scale
    const rotation = element.rotation || 0
    return { x: x, y: y, width: w, height: h, rotation: rotation } as RectBounds
  }

  static getCenterPoint(element: ElementDTO, scale: number = 1, offsetX: number = 0, offsetY: number = 0): Point {
    const bounds = ElementHitTestUtil.getElementBoundsPx(element, scale, offsetX, offsetY)
    return {
      x: bounds.x + bounds.width / 2,
      y: bounds.y + bounds.height / 2,
    }
  }

  static distanceToPoint(x1: number, y1: number, x2: number, y2: number): number {
    const dx = x2 - x1
    const dy = y2 - y1
    return Math.sqrt(dx * dx + dy * dy)
  }

  // ============================================================
  // 内部方法
  // ============================================================

  private static normalizeType(type: ElementType): string {
    switch (type) {
      case 'TEXT': return 'text'
      case 'PATH': return 'path'
      case 'IMAGE': return 'image'
      case 'SEAL': return 'seal'
      case 'OTHER': return 'other'
      default: return type
    }
  }

  private static hitTestByType(
    pointPx: Point,
    element: ElementDTO,
    bounds: RectBounds,
    scale: number
  ): HitTestResult {
    const type = ElementHitTestUtil.normalizeType(element.type)

    switch (type) {
      case 'rect': {
        if (ElementHitTestUtil.pointInRotatedRect(pointPx, bounds)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        const dist = ElementHitTestUtil.distanceToRotatedRectBorder(pointPx, bounds)
        if (dist <= DEFAULT_HIT_THRESHOLD) {
          return { hit: true, element: element, handle: null, distance: dist } as HitTestResult
        }
        break
      }

      case 'ellipse': {
        const cx = bounds.x + bounds.width / 2
        const cy = bounds.y + bounds.height / 2
        const rx = bounds.width / 2
        const ry = bounds.height / 2
        if (ElementHitTestUtil.pointInEllipse(pointPx, cx, cy, rx, ry)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        const edgeDist = ElementHitTestUtil.distanceToEllipseEdge(pointPx, cx, cy, rx, ry)
        if (edgeDist <= DEFAULT_HIT_THRESHOLD) {
          return { hit: true, element: element, handle: null, distance: edgeDist } as HitTestResult
        }
        break
      }

      case 'circle': {
        const cx = bounds.x + bounds.width / 2
        const cy = bounds.y + bounds.height / 2
        const r = Math.min(bounds.width, bounds.height) / 2
        if (ElementHitTestUtil.pointInCircle(pointPx, cx, cy, r)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        const edgeDist = ElementHitTestUtil.distanceToEllipseEdge(pointPx, cx, cy, r, r)
        if (edgeDist <= DEFAULT_HIT_THRESHOLD) {
          return { hit: true, element: element, handle: null, distance: edgeDist } as HitTestResult
        }
        break
      }

      case 'line':
      case 'polyline':
      case 'polygon':
      case 'path': {
        if (element.points && element.points.length > 0) {
          const ptsPx: Point[] = []
          for (const p of element.points) {
            ptsPx.push(ElementHitTestUtil.mmToPxCoord(p.x, p.y, scale, 0, 0))
          }
          const origin = ElementHitTestUtil.mmToPxCoord(element.x, element.y, scale, 0, 0)
          const absPts: Point[] = ptsPx.map((p: Point) => ({
            x: p.x - origin.x + bounds.x,
            y: p.y - origin.y + bounds.y,
          } as Point))
          const isClosed = type === 'polygon' || element.isClosed === true
          return ElementHitTestUtil.hitTestPath(pointPx, absPts, isClosed)
        }
        break
      }

      case 'arc': {
        if (element.points && element.points.length >= 2) {
          const cx = bounds.x + bounds.width / 2
          const cy = bounds.y + bounds.height / 2
          const rx = bounds.width / 2
          const ry = bounds.height / 2
          if (ElementHitTestUtil.hitTestArc(pointPx, cx, cy, rx, ry, 0, Math.PI * 2)) {
            return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
          }
        }
        break
      }

      case 'text': {
        if (ElementHitTestUtil.pointInRotatedRect(pointPx, bounds)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        break
      }

      default: {
        if (ElementHitTestUtil.pointInRotatedRect(pointPx, bounds)) {
          return { hit: true, element: element, handle: null, distance: 0 } as HitTestResult
        }
        break
      }
    }

    return { hit: false, element: element, handle: null, distance: Infinity } as HitTestResult
  }

  private static distanceToRotatedRectBorder(point: Point, rect: RectBounds): number {
    const corners = ElementHitTestUtil.getRectCorners(rect)
    let minDist = Infinity
    for (let i = 0; i < 4; i++) {
      const p1 = corners[i]
      const p2 = corners[(i + 1) % 4]
      const dist = ElementHitTestUtil.distanceToSegment(point.x, point.y, p1.x, p1.y, p2.x, p2.y)
      if (dist < minDist) {
        minDist = dist
      }
    }
    return minDist
  }

  private static getRectCorners(rect: RectBounds): Point[] {
    const cx = rect.x + rect.width / 2
    const cy = rect.y + rect.height / 2
    const hw = rect.width / 2
    const hh = rect.height / 2
    const cos = Math.cos(rect.rotation * Math.PI / 180)
    const sin = Math.sin(rect.rotation * Math.PI / 180)
    const localCorners: Point[] = [
      { x: -hw, y: -hh } as Point,
      { x: hw, y: -hh } as Point,
      { x: hw, y: hh } as Point,
      { x: -hw, y: hh } as Point,
    ]
    return localCorners.map((c: Point) => ({
      x: cx + c.x * cos - c.y * sin,
      y: cy + c.x * sin + c.y * cos,
    } as Point))
  }

  private static distanceToEllipseEdge(point: Point, cx: number, cy: number, rx: number, ry: number): number {
    const steps = 128
    let minDist = Infinity
    for (let i = 0; i <= steps; i++) {
      const angle = (i / steps) * Math.PI * 2
      const ex = cx + rx * Math.cos(angle)
      const ey = cy + ry * Math.sin(angle)
      const dist = ElementHitTestUtil.distanceToPoint(point.x, point.y, ex, ey)
      if (dist < minDist) {
        minDist = dist
      }
    }
    return minDist
  }
}

export { HANDLE_HIT_RADIUS, HANDLE_SIZE, DEFAULT_HIT_THRESHOLD }
