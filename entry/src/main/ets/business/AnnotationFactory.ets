import { AnnotationDTO, AnnotationType as OfdAnnotationType } from '../model/OfdTypes'
import { AnnotationDraftOptions, AnnotationPoint, AnnotationType } from '../model/AnnotationTypes'
import { AnnotationValidator } from './AnnotationValidator'

/** 按 A 的 AnnotationDTO 创建可直接提交给 API #7 的批注。 */
export class AnnotationFactory {
  static create(type: OfdAnnotationType, pageIndex: number, x: number, y: number,
    width: number, height: number, options: AnnotationDraftOptions = {}): AnnotationDTO {
    const annotation: AnnotationDTO = {
      type: type,
      pageIndex: pageIndex,
      x: x,
      y: y,
      width: width,
      height: height,
      color: options.color === undefined ? AnnotationFactory.defaultColor(type) : options.color,
      opacity: options.opacity === undefined ? AnnotationFactory.defaultOpacity(type) : options.opacity,
      content: options.content,
      fontSize: options.fontSize === undefined ? 3.5 : options.fontSize,
      fontColor: options.fontColor === undefined ? '#333333' : options.fontColor,
      strokeColor: options.strokeColor,
      lineWidth: options.lineWidth === undefined ? 0.5 : options.lineWidth,
      pathPoints: AnnotationFactory.serializePoints(options.points),
      stampBase64: options.stampBase64,
      actionType: options.actionType,
      targetPageIndex: options.targetPageIndex,
      uri: options.uri,
      hidden: options.hidden === undefined ? false : options.hidden
    }
    AnnotationValidator.validateAnnotation(annotation)
    return annotation
  }

  static parsePathPoints(pathPoints: string | undefined): AnnotationPoint[] {
    if (typeof pathPoints !== 'string' || pathPoints.length === 0) {
      return []
    }
    const raw: number[][] = JSON.parse(pathPoints) as number[][]
    const points: AnnotationPoint[] = []
    raw.forEach((pair: number[]) => {
      if (pair.length >= 2) {
        points.push({ x: pair[0], y: pair[1] })
      }
    })
    return points
  }

  private static serializePoints(points: AnnotationPoint[] | undefined): string | undefined {
    if (points === undefined) {
      return undefined
    }
    const raw: number[][] = []
    points.forEach((point: AnnotationPoint) => {
      raw.push([point.x, point.y])
    })
    return JSON.stringify(raw)
  }

  private static defaultColor(type: OfdAnnotationType): string {
    switch (type) {
      case AnnotationType.HIGHLIGHT:
        return '#FFF59D'
      case AnnotationType.STICKYNOTE:
        return '#FFD54F'
      case AnnotationType.REPLACE:
      case AnnotationType.STRIKEOUT:
        return '#E53935'
      case AnnotationType.LINK:
        return '#1976D2'
      default:
        return '#333333'
    }
  }

  private static defaultOpacity(type: OfdAnnotationType): number {
    return type === AnnotationType.HIGHLIGHT ? 0.45 : 1
  }
}
