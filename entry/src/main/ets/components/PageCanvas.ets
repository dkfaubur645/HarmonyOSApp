// components/PageCanvas.ets

import { PageDTO, AnnotationDTO, ElementDTO, Point } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AnnotationCanvasRenderer } from './AnnotationCanvasRenderer'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { CoordinateConverter, mmToPx, pxToMm } from '../utils/CoordinateUtil'
import { AnnotationPoint } from '../model/AnnotationTypes'
import { ElementHitTestUtil, HitTestResult, HandleType, RectBounds } from '../utils/ElementHitTestUtil'

const HANDLE_SIZE_PX: number = 10
const HANDLE_HIT_RADIUS_PX: number = 15
// 删除按钮距选中框右上角的外偏移（px）
const DELETE_BUTTON_OFFSET_PX: number = 14

@Component
export struct PageCanvas {
  @Prop @Watch('onPagePropChange') page: PageDTO
  @Prop zoom: number = 1.0
  @Prop pageIndex: number = 0
  @Prop translateX: number = 0
  @Prop translateY: number = 0
  @Prop isEditing: boolean = false

  @Prop annotations: AnnotationDTO[] = []
  @Prop selectedAnnotationId: string = ''
  @Prop annotationEnabled: boolean = false

  @Prop @Watch('onSelectedElementChange') selectedElementId: string = ''
  @Prop @Watch('onForceRerender') forceRerenderVersion: number = 0
  @Prop @Watch('onDataVersionChange') dataVersion: number = 0

  @Prop @Watch('onForceRerender') searchHighlightElementId: string = ''
  @Prop @Watch('onForceRerender') searchHighlightPageIndex: number = -1

  onAnnotationGesture?: (
    pageIndex: number,
    startX: number,
    startY: number,
    endX: number,
    endY: number,
    points: AnnotationPoint[]
  ) => void

  onElementClick?: (elementId: string | null) => void
  onElementMove?: (elementId: string, newXmm: number, newYmm: number) => void
  onElementResize?: (elementId: string, newWidthMm: number, newHeightMm: number) => void
  onElementDelete?: (elementId: string) => void

  @State canvasWidth: number = 0
  @State canvasHeight: number = 0

  private settings: RenderingContextSettings = new RenderingContextSettings(true)
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings)
  private annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()

  private touchStartX: number = 0
  private touchStartY: number = 0
  private touchPath: AnnotationPoint[] = []

  private elementTouchStartX: number = 0
  private elementTouchStartY: number = 0
  private elementTouchMoved: boolean = false
  private readonly CLICK_MOVE_THRESHOLD: number = 10

  private isDragging: boolean = false
  private dragStartX: number = 0
  private dragStartY: number = 0
  private dragElementStartX: number = 0
  private dragElementStartY: number = 0

  private isResizing: boolean = false
  private resizeHandle: HandleType | null = null
  private resizeStartX: number = 0
  private resizeStartY: number = 0
  private resizeStartBounds: RectBounds | null = null

  private isDeletePressed: boolean = false

  private renderVersion: number = 0
  private lastLoggedSize: string = ''
  private lastRenderTime: number = 0
  private pendingRender: boolean = false
  private readonly RENDER_THROTTLE_MS: number = 16

  aboutToAppear(): void {
    this.scheduleRender(0)
  }

  private onSelectedElementChange(): void {
    this.scheduleRender()
  }

  private onForceRerender(): void {
    this.scheduleRender()
  }

  private onDataVersionChange(): void {
    this.scheduleRender()
  }

  private onPagePropChange(): void {
    this.scheduleRender()
  }

  private scheduleRender(forceDelay: number = this.RENDER_THROTTLE_MS): void {
    const now: number = Date.now()
    const elapsed: number = now - this.lastRenderTime
    if (elapsed >= forceDelay || this.lastRenderTime === 0) {
      this.doRender()
      this.lastRenderTime = now
    } else {
      if (!this.pendingRender) {
        this.pendingRender = true
        const delay: number = forceDelay - elapsed
        setTimeout(() => {
          if (this.pendingRender) {
            this.pendingRender = false
            this.doRender()
            this.lastRenderTime = Date.now()
          }
        }, delay)
      }
    }
  }

  private doRender(): void {
    this.render()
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
        const width = newValue.width
        const height = newValue.height
        this.canvasWidth = width as number
        this.canvasHeight = height as number
        this.render()
      })
      .onTouch((event: TouchEvent) => {
        if (event.touches.length === 0) {
          return
        }
        const touchX: number = event.touches[0].x
        const touchY: number = event.touches[0].y
        if (this.annotationEnabled) {
          this.handleAnnotationTouch(event)
          return
        }
        this.handleElementTouch(event, touchX, touchY)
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
      console.info('[PageCanvas] 渲染页码: ' + String(this.pageIndex) +
        '，尺寸: ' + String(this.canvasWidth) + 'x' + String(this.canvasHeight) +
        '，元素数: ' + String(this.page.elements?.length || 0))
    }

    this.renderVersion += 1
    const currentVersion: number = this.renderVersion
    const isCurrentRender = (): boolean => currentVersion === this.renderVersion

    const viewport: AnnotationRenderViewport = this.calculateViewport()

    const backgroundPending: boolean = RenderUtil.renderPage(
      this.context,
      this.page,
      this.zoom,
      () => {
        if (isCurrentRender()) {
          this.renderAnnotations(viewport)
          if (this.isEditing) {
            this.drawSelectedElementBorder(viewport)
            this.drawSelectedElementHandles(viewport)
            this.drawDeleteButton(viewport)
          }
          this.drawSearchHighlight(viewport)
        }
      },
      isCurrentRender,
      viewport
    )

    if (!backgroundPending) {
      this.renderAnnotations(viewport)
      if (this.isEditing) {
        this.drawSelectedElementBorder(viewport)
        this.drawSelectedElementHandles(viewport)
        this.drawDeleteButton(viewport)
      }
      this.drawSearchHighlight(viewport)
    }
  }

  private renderAnnotations(viewport: AnnotationRenderViewport): void {
    if (this.annotations.length === 0) {
      return
    }
    this.annotationRenderer.draw(
      this.context,
      this.annotations,
      this.pageIndex,
      viewport,
      this.selectedAnnotationId
    )
  }

  private calculateViewport(): AnnotationRenderViewport {
    const pageWidthMm: number = this.page.width || 210
    const pageHeightMm: number = this.page.height || 297
    const finalScale: number = this.canvasWidth / mmToPx(pageWidthMm) * this.zoom
    const renderWidth: number = mmToPx(pageWidthMm) * finalScale
    const renderHeight: number = mmToPx(pageHeightMm) * finalScale
    const offsetX: number = (this.canvasWidth - renderWidth) / 2 + this.translateX
    const offsetY: number = (this.canvasHeight - renderHeight) / 2 + this.translateY
    return new AnnotationRenderViewport(finalScale, offsetX, offsetY)
  }

  private handleAnnotationTouch(event: TouchEvent): void {
    if (event.touches.length === 0) return
    event.stopPropagation()
    const x: number = event.touches[0].x
    const y: number = event.touches[0].y

    switch (event.type) {
      case TouchType.Down:
        this.touchStartX = x
        this.touchStartY = y
        const start: AnnotationPoint = this.canvasPointToPage(x, y)
        this.touchPath = [start]
        break
      case TouchType.Move:
        const movePoint: AnnotationPoint = this.canvasPointToPage(x, y)
        this.touchPath.push(movePoint)
        break
      case TouchType.Up:
        if (this.onAnnotationGesture === undefined) {
          this.touchPath = []
          return
        }
        const startPoint: AnnotationPoint = this.canvasPointToPage(
          this.touchStartX, this.touchStartY
        )
        const endPoint: AnnotationPoint = this.canvasPointToPage(x, y)
        this.touchPath.push(endPoint)
        this.onAnnotationGesture(
          this.pageIndex,
          startPoint.x,
          startPoint.y,
          endPoint.x,
          endPoint.y,
          this.touchPath.slice()
        )
        this.touchPath = []
        break
      default:
        break
    }
  }

  private canvasPointToPage(x: number, y: number): AnnotationPoint {
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY
    )
    return converter.canvasToPage(x, y)
  }

  private handleElementTouch(event: TouchEvent, touchX: number, touchY: number): void {
    // 删除按钮优先命中（位于选中框外，需在选中区判定之前处理）
    if (this.isEditing && this.selectedElementId && this.isTouchOnDeleteButton(touchX, touchY)) {
      this.handleDeleteButtonTouch(event)
      return
    }
    // 非删除区按下：清除可能残留的删除按下态
    if (event.type === TouchType.Down) {
      this.isDeletePressed = false
    }

    if (this.isEditing && this.selectedElementId) {
      const isOnSelectedElement: boolean = this.isTouchOnSelectedElement(touchX, touchY)
      if (isOnSelectedElement) {
        this.handleEditingTouch(event, touchX, touchY)
        return
      }
      if (event.type === TouchType.Down) {
        this.elementTouchStartX = touchX
        this.elementTouchStartY = touchY
        this.elementTouchMoved = false
        this.isDragging = false
        this.isResizing = false
        this.resizeHandle = null
        this.resizeStartBounds = null
      } else if (event.type === TouchType.Move) {
        if (!this.elementTouchMoved) {
          const dx: number = touchX - this.elementTouchStartX
          const dy: number = touchY - this.elementTouchStartY
          if (Math.sqrt(dx * dx + dy * dy) > this.CLICK_MOVE_THRESHOLD) {
            this.elementTouchMoved = true
          }
        }
      } else if (event.type === TouchType.Up) {
        if (!this.elementTouchMoved) {
          this.handleElementClick(touchX, touchY)
        }
      }
      return
    }

    switch (event.type) {
      case TouchType.Down:
        this.elementTouchStartX = touchX
        this.elementTouchStartY = touchY
        this.elementTouchMoved = false
        break
      case TouchType.Move:
        if (!this.elementTouchMoved) {
          const dx: number = touchX - this.elementTouchStartX
          const dy: number = touchY - this.elementTouchStartY
          if (Math.sqrt(dx * dx + dy * dy) > this.CLICK_MOVE_THRESHOLD) {
            this.elementTouchMoved = true
          }
        }
        break
      case TouchType.Up:
        if (!this.elementTouchMoved) {
          this.handleElementClick(touchX, touchY)
        }
        break
      default:
        break
    }
  }

  private isTouchOnSelectedElement(touchX: number, touchY: number): boolean {
    if (!this.selectedElementId || !this.page || !this.page.elements) {
      return false
    }
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return false
    }
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const bounds: RectBounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const padding: number = HANDLE_HIT_RADIUS_PX
    return this.isPointInBounds(
      touchX, touchY,
      {
        x: bounds.x - padding,
        y: bounds.y - padding,
        width: bounds.width + padding * 2,
        height: bounds.height + padding * 2,
        rotation: bounds.rotation
      }
    )
  }

  private handleEditingTouch(event: TouchEvent, touchX: number, touchY: number): void {
    switch (event.type) {
      case TouchType.Down:
        this.handleEditingTouchDown(touchX, touchY)
        break
      case TouchType.Move:
        this.handleEditingTouchMove(touchX, touchY)
        break
      case TouchType.Up:
        this.handleEditingTouchUp()
        break
      default:
        break
    }
  }

  private handleEditingTouchDown(touchX: number, touchY: number): void {
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    const bounds: RectBounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const isInside: boolean = this.isPointInBounds(touchX, touchY, bounds)

    if (isInside) {
      const handle = this.hitTestHandle(touchX, touchY, bounds)
      if (handle) {
        this.isResizing = true
        this.resizeHandle = handle
        this.resizeStartX = touchX
        this.resizeStartY = touchY
        this.resizeStartBounds = {
          x: bounds.x, y: bounds.y,
          width: bounds.width, height: bounds.height,
          rotation: bounds.rotation
        }
        return
      }
      this.isDragging = true
      this.dragStartX = touchX
      this.dragStartY = touchY
      this.dragElementStartX = bounds.x
      this.dragElementStartY = bounds.y
      return
    }

    const handle = this.hitTestHandle(touchX, touchY, bounds)
    if (handle) {
      this.isResizing = true
      this.resizeHandle = handle
      this.resizeStartX = touchX
      this.resizeStartY = touchY
      this.resizeStartBounds = {
        x: bounds.x, y: bounds.y,
        width: bounds.width, height: bounds.height,
        rotation: bounds.rotation
      }
    }
  }

  private handleEditingTouchMove(touchX: number, touchY: number): void {
    if (this.isDragging && this.selectedElementId) {
      this.handleDragMove(touchX, touchY)
    } else if (this.isResizing && this.resizeHandle && this.resizeStartBounds) {
      this.handleResizeMove(touchX, touchY)
    }
  }

  private handleEditingTouchUp(): void {
    if (this.isDragging && this.selectedElementId) {
      this.commitElementMove()
    } else if (this.isResizing && this.selectedElementId) {
      this.commitElementResize()
    }
    this.isDragging = false
    this.isResizing = false
    this.resizeHandle = null
    this.resizeStartBounds = null
  }

  private handleDragMove(touchX: number, touchY: number): void {
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    const dx: number = touchX - this.dragStartX
    const dy: number = touchY - this.dragStartY
    const newX: number = this.dragElementStartX + dx
    const newY: number = this.dragElementStartY + dy
    const newXmm: number = pxToMm((newX - viewport.offsetX) / viewport.scale)
    const newYmm: number = pxToMm((newY - viewport.offsetY) / viewport.scale)
    element.x = newXmm
    element.y = newYmm
    this.render()
  }

  private handleResizeMove(touchX: number, touchY: number): void {
    if (!this.resizeHandle || !this.resizeStartBounds) {
      return
    }
    const dx: number = touchX - this.resizeStartX
    const dy: number = touchY - this.resizeStartY
    const minSize: number = 20

    let newW: number = this.resizeStartBounds.width
    let newH: number = this.resizeStartBounds.height
    let newX: number = this.resizeStartBounds.x
    let newY: number = this.resizeStartBounds.y

    switch (this.resizeHandle) {
      case 'topLeft':
        newW = Math.max(minSize, this.resizeStartBounds.width - dx)
        newH = Math.max(minSize, this.resizeStartBounds.height - dy)
        newX = this.resizeStartBounds.x + (this.resizeStartBounds.width - newW)
        newY = this.resizeStartBounds.y + (this.resizeStartBounds.height - newH)
        break
      case 'topCenter':
        newH = Math.max(minSize, this.resizeStartBounds.height - dy)
        newY = this.resizeStartBounds.y + (this.resizeStartBounds.height - newH)
        break
      case 'topRight':
        newW = Math.max(minSize, this.resizeStartBounds.width + dx)
        newH = Math.max(minSize, this.resizeStartBounds.height - dy)
        newY = this.resizeStartBounds.y + (this.resizeStartBounds.height - newH)
        break
      case 'middleRight':
        newW = Math.max(minSize, this.resizeStartBounds.width + dx)
        break
      case 'bottomRight':
        newW = Math.max(minSize, this.resizeStartBounds.width + dx)
        newH = Math.max(minSize, this.resizeStartBounds.height + dy)
        break
      case 'bottomCenter':
        newH = Math.max(minSize, this.resizeStartBounds.height + dy)
        break
      case 'bottomLeft':
        newW = Math.max(minSize, this.resizeStartBounds.width - dx)
        newH = Math.max(minSize, this.resizeStartBounds.height + dy)
        newX = this.resizeStartBounds.x + (this.resizeStartBounds.width - newW)
        break
      case 'middleLeft':
        newW = Math.max(minSize, this.resizeStartBounds.width - dx)
        newX = this.resizeStartBounds.x + (this.resizeStartBounds.width - newW)
        break
    }

    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    element.x = pxToMm((newX - viewport.offsetX) / viewport.scale)
    element.y = pxToMm((newY - viewport.offsetY) / viewport.scale)
    element.width = pxToMm(newW / viewport.scale)
    element.height = pxToMm(newH / viewport.scale)
    this.render()
  }

  private commitElementMove(): void {
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element || !this.onElementMove) {
      return
    }
    this.onElementMove(element.id, element.x, element.y)
  }

  private commitElementResize(): void {
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element || !this.onElementResize) {
      return
    }
    this.onElementResize(element.id, element.width, element.height)
    if (this.onElementMove) {
      this.onElementMove(element.id, element.x, element.y)
    }
  }

  private handleElementClick(touchX: number, touchY: number): void {
    if (!this.page || !this.page.elements || this.page.elements.length === 0) {
      this.notifyElementClick(null)
      return
    }
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const point: Point = { x: touchX, y: touchY }
    const result: HitTestResult = ElementHitTestUtil.hitTest(
      point, this.page.elements, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    if (result.hit && result.element) {
      const elementId: string = result.element.id
      if (elementId === this.selectedElementId) {
        this.notifyElementClick(null)
      } else {
        this.notifyElementClick(elementId)
      }
    } else {
      this.notifyElementClick(null)
    }
  }

  private notifyElementClick(elementId: string | null): void {
    if (this.onElementClick) {
      this.onElementClick(elementId)
    }
  }

  private drawSelectedElementBorder(viewport: AnnotationRenderViewport): void {
    if (!this.selectedElementId || !this.isEditing) {
      return
    }
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const padding: number = 4
    this.context.save()
    this.context.strokeStyle = '#E86F17'
    this.context.lineWidth = 2
    this.context.setLineDash([6, 4])
    this.context.strokeRect(
      bounds.x - padding,
      bounds.y - padding,
      bounds.width + padding * 2,
      bounds.height + padding * 2
    )
    this.context.setLineDash([])
    this.context.restore()
  }

  private drawSearchHighlight(viewport: AnnotationRenderViewport): void {
    if (!this.searchHighlightElementId || this.searchHighlightPageIndex !== this.pageIndex ||
      !this.page || !this.page.elements) {
      return
    }
    let element: ElementDTO | null = null
    for (const el of this.page.elements) {
      if (el.id === this.searchHighlightElementId) {
        element = el
        break
      }
    }
    if (!element) {
      return
    }
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const padding: number = 2
    this.context.save()
    this.context.strokeStyle = '#FF9500'
    this.context.lineWidth = 2
    this.context.strokeRect(
      bounds.x - padding,
      bounds.y - padding,
      bounds.width + padding * 2,
      bounds.height + padding * 2
    )
    this.context.restore()
  }

  private drawSelectedElementHandles(viewport: AnnotationRenderViewport): void {
    if (!this.selectedElementId || !this.isEditing) {
      return
    }
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    this.context.save()
    const handleSize: number = HANDLE_SIZE_PX
    const handles: HandleType[] = [
      'topLeft', 'topCenter', 'topRight',
      'middleRight', 'bottomRight', 'bottomCenter',
      'bottomLeft', 'middleLeft'
    ]
    for (const handleType of handles) {
      const pos = this.getHandlePosition(handleType, bounds)
      this.context.beginPath()
      this.context.arc(pos.x, pos.y, handleSize / 2, 0, Math.PI * 2)
      this.context.fillStyle = '#FFFFFF'
      this.context.fill()
      this.context.strokeStyle = '#E86F17'
      this.context.lineWidth = 2
      this.context.stroke()
    }
    this.context.restore()
  }

  private drawDeleteButton(viewport: AnnotationRenderViewport): void {
    if (!this.selectedElementId || !this.isEditing) {
      return
    }
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const center: Point = this.getDeleteButtonCenter(bounds)
    const radius: number = HANDLE_SIZE_PX / 2
    this.context.save()
    // 圆形底（与控制点同尺寸）
    this.context.beginPath()
    this.context.arc(center.x, center.y, radius, 0, Math.PI * 2)
    this.context.fillStyle = '#E86F17'
    this.context.fill()
    this.context.strokeStyle = '#FFFFFF'
    this.context.lineWidth = 2
    this.context.stroke()
    // × 叉号
    const gap: number = radius * 0.5
    this.context.beginPath()
    this.context.moveTo(center.x - gap, center.y - gap)
    this.context.lineTo(center.x + gap, center.y + gap)
    this.context.moveTo(center.x + gap, center.y - gap)
    this.context.lineTo(center.x - gap, center.y + gap)
    this.context.strokeStyle = '#FFFFFF'
    this.context.lineWidth = 1.5
    this.context.lineCap = 'round'
    this.context.stroke()
    this.context.restore()
  }

  private getDeleteButtonCenter(bounds: RectBounds): Point {
    return {
      x: bounds.x + bounds.width + DELETE_BUTTON_OFFSET_PX,
      y: bounds.y - DELETE_BUTTON_OFFSET_PX
    }
  }

  private isTouchOnDeleteButton(touchX: number, touchY: number): boolean {
    if (!this.selectedElementId || !this.isEditing || !this.page) {
      return false
    }
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return false
    }
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )
    const center: Point = this.getDeleteButtonCenter(bounds)
    const dist: number = Math.sqrt(
      Math.pow(touchX - center.x, 2) + Math.pow(touchY - center.y, 2)
    )
    return dist <= HANDLE_HIT_RADIUS_PX
  }

  private handleDeleteButtonTouch(event: TouchEvent): void {
    switch (event.type) {
      case TouchType.Down:
        this.isDeletePressed = true
        break
      case TouchType.Up:
        if (this.isDeletePressed && this.onElementDelete && this.selectedElementId) {
          this.onElementDelete(this.selectedElementId)
        }
        this.isDeletePressed = false
        break
      default:
        break
    }
  }

  private getHandlePosition(type: HandleType, bounds: RectBounds): Point {
    const cx = bounds.x + bounds.width / 2
    const cy = bounds.y + bounds.height / 2
    const x = bounds.x
    const y = bounds.y
    const w = bounds.width
    const h = bounds.height
    const result: Point = { x: x, y: y }
    switch (type) {
      case 'topLeft':
        result.x = x
        result.y = y
        break
      case 'topCenter':
        result.x = cx
        result.y = y
        break
      case 'topRight':
        result.x = x + w
        result.y = y
        break
      case 'middleRight':
        result.x = x + w
        result.y = cy
        break
      case 'bottomRight':
        result.x = x + w
        result.y = y + h
        break
      case 'bottomCenter':
        result.x = cx
        result.y = y + h
        break
      case 'bottomLeft':
        result.x = x
        result.y = y + h
        break
      case 'middleLeft':
        result.x = x
        result.y = cy
        break
      default:
        break
    }
    return result
  }

  private hitTestHandle(touchX: number, touchY: number, bounds: RectBounds): HandleType | null {
    const minDim: number = Math.min(bounds.width, bounds.height)
    const adaptiveRadius: number = Math.max(10, Math.min(HANDLE_HIT_RADIUS_PX, minDim / 4))
    const centerLeft: number = bounds.x + bounds.width * 0.25
    const centerRight: number = bounds.x + bounds.width * 0.75
    const centerTop: number = bounds.y + bounds.height * 0.25
    const centerBottom: number = bounds.y + bounds.height * 0.75
    if (touchX > centerLeft && touchX < centerRight &&
      touchY > centerTop && touchY < centerBottom) {
      return null
    }
    const handles: HandleType[] = [
      'topLeft', 'topCenter', 'topRight',
      'middleRight', 'bottomRight', 'bottomCenter',
      'bottomLeft', 'middleLeft'
    ]
    for (const handleType of handles) {
      const pos = this.getHandlePosition(handleType, bounds)
      const dist = Math.sqrt(Math.pow(touchX - pos.x, 2) + Math.pow(touchY - pos.y, 2))
      if (dist <= adaptiveRadius) {
        return handleType
      }
    }
    return null
  }

  private isPointInBounds(x: number, y: number, bounds: RectBounds): boolean {
    return x >= bounds.x && x <= bounds.x + bounds.width &&
      y >= bounds.y && y <= bounds.y + bounds.height
  }

  private findSelectedElement(): ElementDTO | null {
    if (!this.page || !this.page.elements) {
      return null
    }
    for (const element of this.page.elements) {
      if (element.id === this.selectedElementId) {
        return element
      }
    }
    return null
  }
}
