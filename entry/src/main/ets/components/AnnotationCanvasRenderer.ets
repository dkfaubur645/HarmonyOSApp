import { AnnotationDTO } from '../model/OfdTypes'
import { AnnotationRenderEngine } from '../business/AnnotationRenderEngine'
import {
  AnnotationRenderCommand,
  AnnotationRenderPoint,
  AnnotationRenderViewport
} from '../model/AnnotationRenderTypes'

/** 供 B 的页面 Canvas 调用，不持有页面或网络状态。 */
export class AnnotationCanvasRenderer {
  private readonly engine: AnnotationRenderEngine = new AnnotationRenderEngine()

  draw(context: CanvasRenderingContext2D, annotations: AnnotationDTO[], pageIndex: number,
    viewport: AnnotationRenderViewport = new AnnotationRenderViewport(),
    selectedAnnotationId: string = ''): void {
    const commands: AnnotationRenderCommand[] = this.engine.buildPageCommands(
      annotations, pageIndex, viewport, selectedAnnotationId)
    commands.forEach((command: AnnotationRenderCommand) => this.drawCommand(context, command))
  }

  private drawCommand(context: CanvasRenderingContext2D, command: AnnotationRenderCommand): void {
    context.save()
    context.globalAlpha = command.opacity
    context.fillStyle = command.color
    context.strokeStyle = command.color
    context.lineWidth = command.lineWidth
    switch (command.type) {
      case 'FILL_RECT':
        context.fillRect(command.x, command.y, command.width, command.height)
        break
      case 'STROKE_RECT':
      case 'SELECTION':
        context.strokeRect(command.x, command.y, command.width, command.height)
        break
      case 'ELLIPSE':
        context.beginPath()
        context.ellipse(command.x + command.width / 2, command.y + command.height / 2,
          command.width / 2, command.height / 2, 0, 0, Math.PI * 2)
        context.stroke()
        break
      case 'LINE':
      case 'POLYLINE':
        this.drawPoints(context, command.points, false)
        break
      case 'POLYGON':
        this.drawPoints(context, command.points, true)
        break
      case 'TEXT':
        context.font = String(command.fontSize) + 'px sans-serif'
        context.fillText(command.text, command.x, command.y)
        break
      case 'STAMP':
        this.drawStamp(context, command)
        break
      default:
        break
    }
    context.restore()
  }

  private drawStamp(context: CanvasRenderingContext2D, command: AnnotationRenderCommand): void {
    const inset: number = Math.max(2, Math.min(command.width, command.height) * 0.08)
    context.fillStyle = command.color
    context.fillRect(command.x, command.y, command.width, command.height)
    context.strokeStyle = '#FFFFFF'
    context.lineWidth = Math.max(1, inset * 0.45)
    context.strokeRect(
      command.x + inset, command.y + inset,
      Math.max(1, command.width - inset * 2),
      Math.max(1, command.height - inset * 2))
    context.fillStyle = '#FFFFFF'
    context.font = 'bold ' + String(Math.max(10, command.height * 0.42)) + 'px sans-serif'
    context.textAlign = 'center'
    context.textBaseline = 'middle'
    context.fillText(
      command.text,
      command.x + command.width / 2,
      command.y + command.height / 2)
    context.textAlign = 'start'
    context.textBaseline = 'alphabetic'
  }

  private drawPoints(context: CanvasRenderingContext2D,
    points: AnnotationRenderPoint[], fill: boolean): void {
    if (points.length < 2) {
      return
    }
    context.beginPath()
    context.moveTo(points[0].x, points[0].y)
    for (let index: number = 1; index < points.length; index++) {
      context.lineTo(points[index].x, points[index].y)
    }
    if (fill) {
      context.closePath()
      context.fill()
    } else {
      context.stroke()
    }
  }
}
