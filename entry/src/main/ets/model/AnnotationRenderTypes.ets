export type AnnotationRenderCommandType =
  'FILL_RECT' | 'STROKE_RECT' | 'LINE' | 'POLYLINE' | 'POLYGON' |
  'ELLIPSE' | 'TEXT' | 'STAMP' | 'SELECTION'

export class AnnotationRenderPoint {
  x: number
  y: number

  constructor(x: number, y: number) {
    this.x = x
    this.y = y
  }
}

export class AnnotationRenderViewport {
  scale: number
  offsetX: number
  offsetY: number

  constructor(scale: number = 1, offsetX: number = 0, offsetY: number = 0) {
    this.scale = scale
    this.offsetX = offsetX
    this.offsetY = offsetY
  }
}

export class AnnotationRenderCommand {
  type: AnnotationRenderCommandType
  x: number = 0
  y: number = 0
  width: number = 0
  height: number = 0
  points: AnnotationRenderPoint[] = []
  color: string = '#333333'
  opacity: number = 1
  lineWidth: number = 1
  text: string = ''
  fontSize: number = 14

  constructor(type: AnnotationRenderCommandType) {
    this.type = type
  }
}
