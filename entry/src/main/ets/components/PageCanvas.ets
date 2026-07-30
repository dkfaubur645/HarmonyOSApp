// components/PageCanvas.ets

import { PageDTO, AnnotationDTO, ElementDTO, Point } from '../model/OfdTypes'
import { RenderUtil } from '../utils/RenderUtil'
import { AnnotationCanvasRenderer } from './AnnotationCanvasRenderer'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { CoordinateConverter, mmToPx, pxToMm } from '../utils/CoordinateUtil'
import { AnnotationPoint } from '../model/AnnotationTypes'
import { ElementHitTestUtil, HitTestResult, HandleType, RectBounds } from '../utils/ElementHitTestUtil'

// 控制点尺寸（px）
const HANDLE_SIZE_PX: number = 16
// 控制点命中半径（px）
const HANDLE_HIT_RADIUS_PX: number = 20

@Component
export struct PageCanvas {
  // ===== 原有属性 =====
  @Prop page: PageDTO
  @Prop zoom: number = 1.0
  @Prop pageIndex: number = 0
  @Prop translateX: number = 0
  @Prop translateY: number = 0
  @Prop isEditing: boolean = false

  // ===== 批注相关属性 =====
  @Prop annotations: AnnotationDTO[] = []
  @Prop selectedAnnotationId: string = ''
  @Prop annotationEnabled: boolean = false

  // ===== 元素选中相关属性 =====
  @Prop @Watch('onSelectedElementChange') selectedElementId: string = ''

  // ===== 强制重渲染版本号 =====
  @Prop @Watch('onForceRerender') forceRerenderVersion: number = 0

  // ===== 数据版本控制 =====
  @Prop @Watch('onDataVersionChange') dataVersion: number = 0

  // ===== 搜索高亮相关属性 =====
  @Prop @Watch('onSearchHighlightChange') searchHighlightElementId: string = ''
  @Prop searchMatchStart: number = 0
  @Prop searchMatchEnd: number = 0

  // ===== 回调 =====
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

  // ===== 状态 =====
  @State canvasWidth: number = 0
  @State canvasHeight: number = 0

  // ===== 私有成员 =====
  private settings: RenderingContextSettings = new RenderingContextSettings(true)
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings)
  private annotationRenderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()

  // ===== 批注触摸状态 =====
  private touchStartX: number = 0
  private touchStartY: number = 0
  private touchPath: AnnotationPoint[] = []

  // ===== 元素触摸交互状态 =====
  private elementTouchStartX: number = 0
  private elementTouchStartY: number = 0
  private elementTouchMoved: boolean = false
  private readonly CLICK_MOVE_THRESHOLD: number = 10

  // ===== 拖拽状态 =====
  private isDragging: boolean = false
  private dragStartX: number = 0
  private dragStartY: number = 0
  private dragElementStartX: number = 0
  private dragElementStartY: number = 0

  // ===== 缩放状态 =====
  private isResizing: boolean = false
  private resizeHandle: HandleType | null = null
  private resizeStartX: number = 0
  private resizeStartY: number = 0
  private resizeStartBounds: RectBounds | null = null

  // ===== 渲染版本控制 =====
  private renderVersion: number = 0
  private lastLoggedSize: string = ''

  // ============================================================
  // 生命周期
  // ============================================================

  aboutToAppear(): void {
    this.render()
  }

  private onSelectedElementChange(): void {
    console.info('[PageCanvas] 选中元素变化:', this.selectedElementId)
    this.render()
  }

  private onForceRerender(): void {
    console.info('[PageCanvas] 强制重新渲染, 版本:', this.forceRerenderVersion)
    this.render()
  }

  private onDataVersionChange(): void {
    console.info('[PageCanvas] 数据版本变化, 版本:', this.dataVersion)
    // 强制重新渲染，获取最新元素数据
    this.render()
  }

  private onSearchHighlightChange(): void {
    console.info('[PageCanvas] 搜索高亮变化:', this.searchHighlightElementId)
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

  // ============================================================
  // 渲染方法
  // ============================================================

  render(): void {
    if (!this.page) {
      console.warn('[PageCanvas] page 数据为空')
      return
    }
    if (this.canvasWidth <= 0 || this.canvasHeight <= 0) {
      console.warn('[PageCanvas] Canvas 尺寸无效')
      return
    }

    // 日志（首次或尺寸变化时打印）
    const sizeLog: string = String(this.pageIndex) + ':' +
      String(this.canvasWidth) + 'x' + String(this.canvasHeight)
    if (this.lastLoggedSize !== sizeLog) {
      this.lastLoggedSize = sizeLog
      console.info('[PageCanvas] 渲染页码: ' + String(this.pageIndex) +
        '，尺寸: ' + String(this.canvasWidth) + 'x' + String(this.canvasHeight) +
        '，元素数: ' + String(this.page.elements?.length || 0))
    }

    // 版本控制（防止异步渲染覆盖）
    this.renderVersion += 1
    const currentVersion: number = this.renderVersion
    const isCurrentRender = (): boolean => currentVersion === this.renderVersion

    // 计算视口
    const viewport: AnnotationRenderViewport = this.calculateViewport()

    // 渲染正文
    const backgroundPending: boolean = RenderUtil.renderPage(
      this.context,
      this.page,
      this.zoom,
      this.translateX,
      this.translateY,
      () => {
        if (isCurrentRender()) {
          this.drawSearchHighlight(viewport)
          this.renderAnnotations(viewport)
          if (this.isEditing) {
            this.drawSelectedElementBorder(viewport)
            this.drawSelectedElementHandles(viewport)
          }
        }
      },
      isCurrentRender,
      viewport
    )

    if (!backgroundPending) {
      this.drawSearchHighlight(viewport)
      this.renderAnnotations(viewport)
      if (this.isEditing) {
        this.drawSelectedElementBorder(viewport)
        this.drawSelectedElementHandles(viewport)
      }
    }
  }

  /**
   * 渲染批注
   */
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

  // ============================================================
  // 视口计算
  // ============================================================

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

  // ============================================================
  // 批注触摸交互
  // ============================================================

  private handleAnnotationTouch(event: TouchEvent): void {
    if (event.touches.length === 0) return

    // 阻止事件冒泡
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

        // 回调父组件创建批注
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

  /**
   * 屏幕坐标 → 页面坐标（mm）
   */
  private canvasPointToPage(x: number, y: number): AnnotationPoint {
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const converter: CoordinateConverter = new CoordinateConverter(
      viewport.scale,
      viewport.offsetX,
      viewport.offsetY
    )
    return converter.canvasToPage(x, y)
  }

  // ============================================================
  // 元素触摸交互（点击、拖拽、缩放）
  // ============================================================

  private handleElementTouch(event: TouchEvent, touchX: number, touchY: number): void {
    // 编辑模式下，处理选中元素的拖拽和缩放
    if (this.isEditing && this.selectedElementId) {
      this.handleEditingTouch(event, touchX, touchY)
      return
    }

    // 非编辑模式或无选中元素时，处理点击选择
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

  /**
   * 编辑模式下的触摸处理（拖拽、缩放）
   */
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

    // 先检测是否点击了元素内部（优先拖拽）
    // 再检测是否点击了控制点（缩放）
    // 调整顺序：先判断是否在元素范围内，若在中心区域则直接拖拽
    const isInside: boolean = this.isPointInBounds(touchX, touchY, bounds)

    if (isInside) {
      // 点击在元素内部：先检查是否命中控制点（仅在边缘区域有效，中心区域已排除）
      const handle = this.hitTestHandle(touchX, touchY, bounds)
      if (handle) {
        // 开始缩放操作
        this.isResizing = true
        this.resizeHandle = handle
        this.resizeStartX = touchX
        this.resizeStartY = touchY
        this.resizeStartBounds = {
          x: bounds.x,
          y: bounds.y,
          width: bounds.width,
          height: bounds.height,
          rotation: bounds.rotation
        }
        return
      }

      // 元素内部且未命中控制点 → 拖拽
      this.isDragging = true
      this.dragStartX = touchX
      this.dragStartY = touchY
      this.dragElementStartX = bounds.x
      this.dragElementStartY = bounds.y
      return
    }

    // 点击在元素外部：检查是否命中控制点（控制点可能略微超出元素边界）
    const handle = this.hitTestHandle(touchX, touchY, bounds)
    if (handle) {
      this.isResizing = true
      this.resizeHandle = handle
      this.resizeStartX = touchX
      this.resizeStartY = touchY
      this.resizeStartBounds = {
        x: bounds.x,
        y: bounds.y,
        width: bounds.width,
        height: bounds.height,
        rotation: bounds.rotation
      }
      return
    }

    // 点击空白区域，取消选中
    this.notifyElementClick(null)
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

    // 重置状态
    this.isDragging = false
    this.isResizing = false
    this.resizeHandle = null
    this.resizeStartBounds = null
  }

  /**
   * 拖拽移动处理
   */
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

    // 转换回 mm 坐标
    const newXmm: number = pxToMm((newX - viewport.offsetX) / viewport.scale)
    const newYmm: number = pxToMm((newY - viewport.offsetY) / viewport.scale)

    // 临时更新元素位置（用于实时预览）
    element.x = newXmm
    element.y = newYmm

    // 重新渲染
    this.render()
  }

  /**
   * 缩放处理
   */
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

    // 更新元素属性
    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element) {
      return
    }

    element.x = pxToMm((newX - viewport.offsetX) / viewport.scale)
    element.y = pxToMm((newY - viewport.offsetY) / viewport.scale)
    element.width = pxToMm(newW / viewport.scale)
    element.height = pxToMm(newH / viewport.scale)

    // 重新渲染
    this.render()
  }

  /**
   * 提交拖拽结果
   */
  private commitElementMove(): void {
    const element: ElementDTO | null = this.findSelectedElement()
    if (!element || !this.onElementMove) {
      return
    }
    this.onElementMove(element.id, element.x, element.y)
  }

  /**
   * 提交缩放结果
   */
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

  // ============================================================
  // 元素点击选择交互
  // ============================================================

  private handleElementClick(touchX: number, touchY: number): void {
    if (!this.page || !this.page.elements || this.page.elements.length === 0) {
      console.info('[PageCanvas] 点击: 无元素')
      this.notifyElementClick(null)
      return
    }

    const viewport: AnnotationRenderViewport = this.calculateViewport()
    const point: Point = { x: touchX, y: touchY }
    const result: HitTestResult = ElementHitTestUtil.hitTest(
      point, this.page.elements, viewport.scale, viewport.offsetX, viewport.offsetY
    )

    console.info('[PageCanvas] 点击检测: point=', point, 'hit=', result.hit, 'elementId=', result.element?.id)

    if (result.hit && result.element) {
      const elementId: string = result.element.id
      if (elementId === this.selectedElementId) {
        console.info('[PageCanvas] 取消选中:', elementId)
        this.notifyElementClick(null)
      } else {
        console.info('[PageCanvas] 选中元素:', elementId)
        this.notifyElementClick(elementId)
      }
    } else {
      console.info('[PageCanvas] 点击空白区域')
      this.notifyElementClick(null)
    }
  }

  private notifyElementClick(elementId: string | null): void {
    if (this.onElementClick) {
      this.onElementClick(elementId)
    }
  }

  // ============================================================
  // 选中元素边框和控制点绘制
  // ============================================================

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

    // 边框略微外扩，避免与元素边界重叠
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

      // 绘制控制点
      this.context.beginPath()
      this.context.arc(pos.x, pos.y, handleSize / 2, 0, Math.PI * 2)

      // 填充白色
      this.context.fillStyle = '#FFFFFF'
      this.context.fill()

      // 边框橙色
      this.context.strokeStyle = '#E86F17'
      this.context.lineWidth = 2
      this.context.stroke()
    }

    this.context.restore()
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

  // ============================================================
  // 搜索高亮绘制
  // ============================================================

  private drawSearchHighlight(viewport: AnnotationRenderViewport): void {
    if (!this.searchHighlightElementId) {
      return
    }

    const element: ElementDTO | null = this.findElementById(this.searchHighlightElementId)
    if (!element) {
      return
    }

    const bounds: RectBounds = ElementHitTestUtil.getElementBoundsPx(
      element, viewport.scale, viewport.offsetX, viewport.offsetY
    )

    this.context.save()

    const padding: number = 2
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

  private findElementById(elementId: string): ElementDTO | null {
    if (!this.page || !this.page.elements) {
      return null
    }
    for (const element of this.page.elements) {
      if (element.id === elementId) {
        return element
      }
    }
    return null
  }

  private hitTestHandle(touchX: number, touchY: number, bounds: RectBounds): HandleType | null {
    const minDim: number = Math.min(bounds.width, bounds.height)
    // 自适应命中半径：不超过元素最小维度的 1/4，最小 10px
    // 解决小元素时控制点命中范围过大导致总是误判为缩放的问题
    const adaptiveRadius: number = Math.max(10, Math.min(HANDLE_HIT_RADIUS_PX, minDim / 4))

    // 中心拖拽区域：元素中间 50% 的区域优先作为拖拽区
    // 确保用户点击元素中心时执行移动而非缩放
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
        console.info('[PageCanvas] 命中控制点:', handleType, '半径:', adaptiveRadius, '元素最小维度:', minDim)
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