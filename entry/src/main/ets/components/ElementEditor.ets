// components/ElementEditor.ets

import { ElementDTO, Point } from '../model/OfdTypes'
import { ElementHitTestUtil, HandleType, HANDLE_SIZE } from '../utils/ElementHitTestUtil'
import { AnnotationRenderViewport } from '../model/AnnotationRenderTypes'
import { pxToMm } from '../utils/CoordinateUtil'

@Component
export struct ElementEditor {
  @Prop element: ElementDTO | null = null
  @Prop viewport: AnnotationRenderViewport = new AnnotationRenderViewport(1, 0, 0)

  onElementMove?: (elementId: string, newXmm: number, newYmm: number) => void
  onElementDelete?: (elementId: string) => void
  onElementResize?: (elementId: string, newWidthMm: number, newHeightMm: number) => void

  @State elementX: number = 0
  @State elementY: number = 0
  @State elementW: number = 0
  @State elementH: number = 0

  @State isDragging: boolean = false
  @State dragStartX: number = 0
  @State dragStartY: number = 0
  @State dragElementStartX: number = 0
  @State dragElementStartY: number = 0

  @State isResizing: boolean = false
  @State resizeHandle: HandleType | null = null
  @State resizeStartX: number = 0
  @State resizeStartY: number = 0
  @State resizeStartW: number = 0
  @State resizeStartH: number = 0

  private viewportScale: number = 1
  private viewportOffsetX: number = 0
  private viewportOffsetY: number = 0

  aboutToAppear(): void {
    this.updateLayoutFromElement()
  }

  private updateLayoutFromElement(): void {
    if (!this.element) {
      return
    }
    const bounds = ElementHitTestUtil.getElementBoundsPx(
      this.element, this.viewportScale, this.viewportOffsetX, this.viewportOffsetY
    )
    this.elementX = bounds.x
    this.elementY = bounds.y
    this.elementW = bounds.width
    this.elementH = bounds.height
  }

  private resetInteractionState(): void {
    this.isDragging = false
    this.isResizing = false
    this.resizeHandle = null
  }

  private updateViewportParams(): void {
    this.viewportScale = this.viewport.scale
    this.viewportOffsetX = this.viewport.offsetX
    this.viewportOffsetY = this.viewport.offsetY
  }

  build() {
    Column() {
      if (this.element) {
        this.ElementEditorContent()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private ElementEditorContent() {
    Stack() {
      Rect()
        .width(this.elementW)
        .height(this.elementH)
        .stroke('#E86F17')
        .strokeWidth(2)
        .fill('transparent')
        .position({ x: this.elementX, y: this.elementY })

      this.buildHandle('topLeft')
      this.buildHandle('topCenter')
      this.buildHandle('topRight')
      this.buildHandle('middleRight')
      this.buildHandle('bottomRight')
      this.buildHandle('bottomCenter')
      this.buildHandle('bottomLeft')
      this.buildHandle('middleLeft')

      this.buildDeleteButton()
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  private buildHandle(type: HandleType) {
    Circle()
      .width(HANDLE_SIZE)
      .height(HANDLE_SIZE)
      .fill('#FFFFFF')
      .stroke('#E86F17')
      .strokeWidth(2)
      .shadow({ radius: 3, color: '#40000000', offsetX: 1, offsetY: 1 })
      .position({
        x: this.getHandlePosition(type).x - HANDLE_SIZE / 2,
        y: this.getHandlePosition(type).y - HANDLE_SIZE / 2
      })
      .hitTestBehavior(HitTestMode.Default)
      .onTouch((event: TouchEvent) => {
        this.handleHandleTouch(event, type)
      })
  }

  @Builder
  private buildDeleteButton() {
    Stack() {
      Circle()
        .width(24)
        .height(24)
        .fill('#E86F17')
        .stroke('#FFFFFF')
        .strokeWidth(2)

      Text('×')
        .fontSize(14)
        .fontColor('#FFFFFF')
        .fontWeight(FontWeight.Bold)
        .width(24)
        .height(24)
        .textAlign(TextAlign.Center)
    }
    .position({
      x: this.elementX + this.elementW - 24,
      y: this.elementY - 24
    })
    .width(24)
    .height(24)
    .hitTestBehavior(HitTestMode.Default)
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Up && this.onElementDelete && this.element) {
        this.onElementDelete(this.element.id)
      }
    })
  }

  private getHandlePosition(type: HandleType): Point {
    const cx = this.elementX + this.elementW / 2
    const cy = this.elementY + this.elementH / 2
    const x = this.elementX
    const y = this.elementY
    const w = this.elementW
    const h = this.elementH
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

  private handleHandleTouch(event: TouchEvent, type: HandleType): void {
    if (event.touches.length === 0) {
      return
    }
    const touchX: number = event.touches[0].x
    const touchY: number = event.touches[0].y

    switch (event.type) {
      case TouchType.Down:
        this.isResizing = true
        this.resizeHandle = type
        this.resizeStartX = touchX
        this.resizeStartY = touchY
        this.resizeStartW = this.elementW
        this.resizeStartH = this.elementH
        break

      case TouchType.Move:
        if (this.isResizing && this.resizeHandle) {
          this.handleResizeMove(touchX, touchY)
        }
        break

      case TouchType.Up:
        if (this.isResizing && this.resizeHandle && this.element) {
          this.commitResize()
        }
        this.isResizing = false
        this.resizeHandle = null
        break

      default:
        break
    }
  }

  private handleResizeMove(touchX: number, touchY: number): void {
    if (!this.resizeHandle) {
      return
    }
    const dx: number = touchX - this.resizeStartX
    const dy: number = touchY - this.resizeStartY
    const minSize: number = 20

    let newW: number = this.resizeStartW
    let newH: number = this.resizeStartH
    let newX: number = this.elementX
    let newY: number = this.elementY

    switch (this.resizeHandle) {
      case 'topLeft':
        newW = Math.max(minSize, this.resizeStartW - dx)
        newH = Math.max(minSize, this.resizeStartH - dy)
        newX = this.elementX + (this.resizeStartW - newW)
        newY = this.elementY + (this.resizeStartH - newH)
        break
      case 'topCenter':
        newH = Math.max(minSize, this.resizeStartH - dy)
        newY = this.elementY + (this.resizeStartH - newH)
        break
      case 'topRight':
        newW = Math.max(minSize, this.resizeStartW + dx)
        newH = Math.max(minSize, this.resizeStartH - dy)
        newY = this.elementY + (this.resizeStartH - newH)
        break
      case 'middleRight':
        newW = Math.max(minSize, this.resizeStartW + dx)
        break
      case 'bottomRight':
        newW = Math.max(minSize, this.resizeStartW + dx)
        newH = Math.max(minSize, this.resizeStartH + dy)
        break
      case 'bottomCenter':
        newH = Math.max(minSize, this.resizeStartH + dy)
        break
      case 'bottomLeft':
        newW = Math.max(minSize, this.resizeStartW - dx)
        newH = Math.max(minSize, this.resizeStartH + dy)
        newX = this.elementX + (this.resizeStartW - newW)
        break
      case 'middleLeft':
        newW = Math.max(minSize, this.resizeStartW - dx)
        newX = this.elementX + (this.resizeStartW - newW)
        break
    }

    this.elementX = newX
    this.elementY = newY
    this.elementW = newW
    this.elementH = newH
  }

  private commitResize(): void {
    if (!this.element || !this.resizeHandle) {
      return
    }
    const newWidthMm: number = pxToMm(this.elementW / this.viewportScale)
    const newHeightMm: number = pxToMm(this.elementH / this.viewportScale)
    const newXmm: number = pxToMm((this.elementX - this.viewportOffsetX) / this.viewportScale)
    const newYmm: number = pxToMm((this.elementY - this.viewportOffsetY) / this.viewportScale)

    this.element.x = newXmm
    this.element.y = newYmm
    this.element.width = newWidthMm
    this.element.height = newHeightMm

    if (this.onElementResize) {
      this.onElementResize(this.element.id, newWidthMm, newHeightMm)
    }
    if (this.onElementMove) {
      this.onElementMove(this.element.id, newXmm, newYmm)
    }
  }

  handleElementAreaTouch(event: TouchEvent): void {
    if (!this.element || event.touches.length === 0) {
      return
    }
    const touchX: number = event.touches[0].x
    const touchY: number = event.touches[0].y

    switch (event.type) {
      case TouchType.Down:
        this.isDragging = true
        this.dragStartX = touchX
        this.dragStartY = touchY
        this.dragElementStartX = this.elementX
        this.dragElementStartY = this.elementY
        break

      case TouchType.Move:
        if (this.isDragging) {
          const dx: number = touchX - this.dragStartX
          const dy: number = touchY - this.dragStartY
          this.elementX = this.dragElementStartX + dx
          this.elementY = this.dragElementStartY + dy
        }
        break

      case TouchType.Up:
        if (this.isDragging && this.element) {
          this.commitMove()
        }
        this.isDragging = false
        break

      default:
        break
    }
  }

  private commitMove(): void {
    if (!this.element) {
      return
    }
    const newXmm: number = pxToMm((this.elementX - this.viewportOffsetX) / this.viewportScale)
    const newYmm: number = pxToMm((this.elementY - this.viewportOffsetY) / this.viewportScale)

    this.element.x = newXmm
    this.element.y = newYmm

    if (this.onElementMove) {
      this.onElementMove(this.element.id, newXmm, newYmm)
    }
  }
}
