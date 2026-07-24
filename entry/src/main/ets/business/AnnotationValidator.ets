import { AnnotationDTO, AnnotationReplyDTO } from '../model/OfdTypes'
import { AnnotationLinkType, AnnotationType } from '../model/AnnotationTypes'

export class AnnotationValidator {
  static validateFileId(fileId: string): void {
    if (fileId.trim().length === 0) {
      throw new Error('fileId 不能为空，请先解析文档')
    }
  }

  static validateId(id: string | undefined, name: string = 'ID'): void {
    if (id === undefined || id.trim().length === 0) {
      throw new Error(name + ' 不能为空')
    }
  }

  static validatePageIndex(pageIndex: number): void {
    if (!Number.isInteger(pageIndex) || pageIndex < 0) {
      throw new Error('pageIndex 必须是从 0 开始的整数')
    }
  }

  static validateAnnotation(annotation: AnnotationDTO): void {
    AnnotationValidator.validatePageIndex(annotation.pageIndex)
    AnnotationValidator.validateFiniteNumber(annotation.x, 'x')
    AnnotationValidator.validateFiniteNumber(annotation.y, 'y')
    AnnotationValidator.validatePositiveNumber(annotation.width, 'width')
    AnnotationValidator.validatePositiveNumber(annotation.height, 'height')

    if (annotation.opacity !== undefined &&
      (!Number.isFinite(annotation.opacity) || annotation.opacity < 0 || annotation.opacity > 1)) {
      throw new Error('opacity 必须在 0 到 1 之间')
    }
    if (annotation.lineWidth !== undefined) {
      AnnotationValidator.validatePositiveNumber(annotation.lineWidth, 'lineWidth')
    }
    if (annotation.fontSize !== undefined) {
      AnnotationValidator.validatePositiveNumber(annotation.fontSize, 'fontSize')
    }
    if (annotation.color !== undefined) {
      AnnotationValidator.validateColor(annotation.color, 'color')
    }
    if (annotation.strokeColor !== undefined) {
      AnnotationValidator.validateColor(annotation.strokeColor, 'strokeColor')
    }
    if (annotation.fontColor !== undefined) {
      AnnotationValidator.validateColor(annotation.fontColor, 'fontColor')
    }

    AnnotationValidator.validateTypeSpecificFields(annotation)
  }

  static validateReply(reply: AnnotationReplyDTO): void {
    if (typeof reply.content !== 'string' || reply.content.trim().length === 0) {
      throw new Error('回复内容不能为空')
    }
  }

  private static validateTypeSpecificFields(annotation: AnnotationDTO): void {
    switch (annotation.type) {
      case AnnotationType.TEXTBOX:
      case AnnotationType.STICKYNOTE:
      case AnnotationType.REPLACE:
        AnnotationValidator.requireText(annotation.content, 'content')
        break
      case AnnotationType.FREEHAND:
        AnnotationValidator.requireText(annotation.pathPoints, 'pathPoints')
        break
      case AnnotationType.STAMP:
        AnnotationValidator.requireText(annotation.stampBase64, 'stampBase64')
        break
      case AnnotationType.LINK:
        if (annotation.actionType === AnnotationLinkType.URI) {
          AnnotationValidator.requireText(annotation.uri, 'uri')
        } else if (annotation.actionType === AnnotationLinkType.GOTO_PAGE) {
          if (annotation.targetPageIndex === undefined) {
            throw new Error('GOTO_PAGE 必须包含 targetPageIndex')
          }
          AnnotationValidator.validatePageIndex(annotation.targetPageIndex)
        } else {
          throw new Error('LINK 必须包含有效的 actionType')
        }
        break
      default:
        break
    }
  }

  private static validateColor(value: string, name: string): void {
    const colorPattern: RegExp = /^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/
    if (!colorPattern.test(value)) {
      throw new Error(name + ' 必须是 #RRGGBB 或 #AARRGGBB 格式')
    }
  }

  private static validateFiniteNumber(value: number, name: string): void {
    if (!Number.isFinite(value)) {
      throw new Error(name + ' 必须是有限数字')
    }
  }

  private static validatePositiveNumber(value: number, name: string): void {
    if (!Number.isFinite(value) || value <= 0) {
      throw new Error(name + ' 必须大于 0')
    }
  }

  private static requireText(value: string | undefined, name: string): void {
    if (typeof value !== 'string' || value.trim().length === 0) {
      throw new Error(name + ' 不能为空')
    }
  }
}
