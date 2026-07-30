import { AnnotationDTO } from '../model/OfdTypes'
import { AnnotationType } from '../model/AnnotationTypes'
import {
  AnnotationRenderCommand,
  AnnotationRenderPoint,
  AnnotationRenderViewport
} from '../model/AnnotationRenderTypes'
import { StampCatalog, StampTemplate } from '../model/StampTypes'

const ANNOTATION_MM_TO_PX: number = 3.78

class AnnotationCoordinateConverter {
  private scale: number
  private offsetX: number
  private offsetY: number

  constructor(scale: number, offsetX: number, offsetY: number) {
    this.scale = scale
    this.offsetX = offsetX
    this.offsetY = offsetY
  }

  mmToPx(mm: number): number {
    return mm * ANNOTATION_MM_TO_PX * this.scale
  }

  pageToCanvas(xMm: number, yMm: number): AnnotationRenderPoint {
    return new AnnotationRenderPoint(
      this.mmToPx(xMm) + this.offsetX,
      this.mmToPx(yMm) + this.offsetY)
  }
}

/** 将后端毫米坐标批注转换成与 Canvas 无关的像素绘制命令。 */
export class AnnotationRenderEngine {
  buildPageCommands(annotations: AnnotationDTO[], pageIndex: number,
    viewport: AnnotationRenderViewport = new AnnotationRenderViewport(),
    selectedAnnotationId: string = ''): AnnotationRenderCommand[] {
    const converter: AnnotationCoordinateConverter = new AnnotationCoordinateConverter(
      viewport.scale, viewport.offsetX, viewport.offsetY)
    const commands: AnnotationRenderCommand[] = []
    annotations.forEach((annotation: AnnotationDTO) => {
      if (annotation.pageIndex !== pageIndex || annotation.hidden === true) {
        return
      }
      this.buildAnnotationCommands(annotation, converter).forEach((command: AnnotationRenderCommand) => {
        commands.push(command)
      })
      if (annotation.id !== undefined && annotation.id === selectedAnnotationId) {
        commands.push(this.createSelectionCommand(annotation, converter))
      }
    })
    return commands
  }

  private buildAnnotationCommands(annotation: AnnotationDTO,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand[] {
    const bounds: AnnotationRenderCommand = this.createBoundsCommand(annotation, converter)
    switch (annotation.type) {
      case AnnotationType.HIGHLIGHT:
        bounds.type = 'FILL_RECT'
        return [bounds]
      case AnnotationType.UNDERLINE:
        return [this.createHorizontalLine(bounds, bounds.y + bounds.height)]
      case AnnotationType.SQUIGGLY:
        return [this.createSquiggly(annotation, bounds, converter)]
      case AnnotationType.STRIKEOUT:
        return [this.createHorizontalLine(bounds, bounds.y + bounds.height / 2)]
      case AnnotationType.REPLACE:
        return [this.createHorizontalLine(bounds, bounds.y + bounds.height / 2),
          this.createTextCommand(annotation.content || '替换', bounds)]
      case AnnotationType.TEXTBOX:
        bounds.type = 'STROKE_RECT'
        return [bounds, this.createTextCommand(annotation.content || '', bounds)]
      case AnnotationType.STICKYNOTE:
        bounds.type = 'FILL_RECT'
        return [bounds, this.createTextCommand(annotation.content || '便签', bounds)]
      case AnnotationType.ARROW:
        return this.createArrow(annotation, bounds, converter)
      case AnnotationType.CIRCLE:
        bounds.type = 'ELLIPSE'
        return [bounds]
      case AnnotationType.RECTANGLE:
        bounds.type = 'STROKE_RECT'
        return [bounds]
      case AnnotationType.FREEHAND:
        return [this.createPathCommand(annotation, bounds, converter)]
      case AnnotationType.STAMP:
        const stamp: StampTemplate | undefined =
          StampCatalog.findByImageBase64(annotation.stampBase64)
        bounds.type = 'STAMP'
        bounds.text = stamp === undefined ? '图章' : stamp.label
        bounds.color = stamp === undefined ? bounds.color : stamp.color
        bounds.opacity = annotation.opacity === undefined ? 1 : annotation.opacity
        return [bounds]
      case AnnotationType.LINK:
        bounds.type = 'STROKE_RECT'
        return [bounds, this.createTextCommand('链接', bounds)]
      default:
        return []
    }
  }

  private createBoundsCommand(annotation: AnnotationDTO,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand {
    const origin: AnnotationRenderPoint = converter.pageToCanvas(annotation.x, annotation.y)
    const command: AnnotationRenderCommand = new AnnotationRenderCommand('STROKE_RECT')
    command.x = origin.x
    command.y = origin.y
    command.width = converter.mmToPx(annotation.width)
    command.height = converter.mmToPx(annotation.height)
    command.color = annotation.strokeColor || annotation.color || '#333333'
    command.opacity = annotation.opacity === undefined ? 1 : annotation.opacity
    command.lineWidth = converter.mmToPx(annotation.lineWidth === undefined ? 0.5 : annotation.lineWidth)
    return command
  }

  private createHorizontalLine(bounds: AnnotationRenderCommand, y: number): AnnotationRenderCommand {
    const command: AnnotationRenderCommand = new AnnotationRenderCommand('LINE')
    command.points = [new AnnotationRenderPoint(bounds.x, y),
      new AnnotationRenderPoint(bounds.x + bounds.width, y)]
    this.copyStyle(bounds, command)
    return command
  }

  private createSquiggly(annotation: AnnotationDTO, bounds: AnnotationRenderCommand,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand {
    const fromPath: AnnotationRenderPoint[] = this.parsePathPoints(annotation.pathPoints, converter)
    const command: AnnotationRenderCommand = new AnnotationRenderCommand('POLYLINE')
    if (fromPath.length >= 2) {
      command.points = fromPath
    } else {
      const step: number = Math.max(3, bounds.lineWidth * 3)
      let x: number = bounds.x
      let high: boolean = true
      while (x <= bounds.x + bounds.width) {
        command.points.push(new AnnotationRenderPoint(x,
          bounds.y + bounds.height - (high ? step : 0)))
        high = !high
        x += step
      }
    }
    this.copyStyle(bounds, command)
    return command
  }

  private createPathCommand(annotation: AnnotationDTO, bounds: AnnotationRenderCommand,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand {
    const command: AnnotationRenderCommand = new AnnotationRenderCommand('POLYLINE')
    command.points = this.parsePathPoints(annotation.pathPoints, converter)
    this.copyStyle(bounds, command)
    return command
  }

  private createArrow(annotation: AnnotationDTO, bounds: AnnotationRenderCommand,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand[] {
    const pathPoints: AnnotationRenderPoint[] =
      this.parsePathPoints(annotation.pathPoints, converter)
    let start: AnnotationRenderPoint =
      new AnnotationRenderPoint(bounds.x, bounds.y)
    let end: AnnotationRenderPoint =
      new AnnotationRenderPoint(bounds.x + bounds.width, bounds.y + bounds.height)
    if (pathPoints.length >= 2) {
      start = pathPoints[0]
      end = pathPoints[pathPoints.length - 1]
    }
    const line: AnnotationRenderCommand = new AnnotationRenderCommand('LINE')
    line.points = [start, end]
    this.copyStyle(bounds, line)
    const size: number = Math.max(7, bounds.lineWidth * 4)
    const angle: number = Math.atan2(end.y - start.y, end.x - start.x)
    const head: AnnotationRenderCommand = new AnnotationRenderCommand('POLYGON')
    head.points = [
      end,
      new AnnotationRenderPoint(
        end.x - size * Math.cos(angle - Math.PI / 6),
        end.y - size * Math.sin(angle - Math.PI / 6)),
      new AnnotationRenderPoint(
        end.x - size * Math.cos(angle + Math.PI / 6),
        end.y - size * Math.sin(angle + Math.PI / 6))
    ]
    this.copyStyle(bounds, head)
    return [line, head]
  }

  private createTextCommand(text: string, bounds: AnnotationRenderCommand): AnnotationRenderCommand {
    const command: AnnotationRenderCommand = new AnnotationRenderCommand('TEXT')
    command.x = bounds.x + 4
    command.y = bounds.y + Math.max(14, bounds.height / 2)
    command.text = text
    command.fontSize = Math.max(12, Math.min(22, bounds.height * 0.45))
    this.copyStyle(bounds, command)
    return command
  }

  private createSelectionCommand(annotation: AnnotationDTO,
    converter: AnnotationCoordinateConverter): AnnotationRenderCommand {
    const command: AnnotationRenderCommand = this.createBoundsCommand(annotation, converter)
    command.type = 'SELECTION'
    command.color = '#007DFF'
    command.opacity = 1
    command.lineWidth = 2
    return command
  }

  private parsePathPoints(pathPoints: string | undefined,
    converter: AnnotationCoordinateConverter): AnnotationRenderPoint[] {
    if (typeof pathPoints !== 'string' || pathPoints.trim().length === 0) {
      return []
    }
    try {
      const raw: number[][] = JSON.parse(pathPoints) as number[][]
      const points: AnnotationRenderPoint[] = []
      raw.forEach((pair: number[]) => {
        if (pair.length >= 2 && Number.isFinite(pair[0]) && Number.isFinite(pair[1])) {
          points.push(converter.pageToCanvas(pair[0], pair[1]))
        }
      })
      return points
    } catch (error) {
      return []
    }
  }

  private copyStyle(source: AnnotationRenderCommand, target: AnnotationRenderCommand): void {
    target.color = source.color
    target.opacity = source.opacity
    target.lineWidth = source.lineWidth
  }
}
