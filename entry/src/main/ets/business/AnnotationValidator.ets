//校验批注公共字段和类型专属字段

import {
  AnnotationLinkType,
  AnnotationPayload,
  AnnotationReplyCreateRequest,
  AnnotationReplyUpdateRequest,
  AnnotationType
} from '../model/AnnotationTypes';

export class AnnotationValidator {
  static validateFileId(fileId: string): void {
    if (fileId.trim().length === 0) {
      throw new Error('fileId 不能为空');
    }
  }

  static validateId(id: string, name: string = 'ID'): void {
    if (id.trim().length === 0) {
      throw new Error(`${name} 不能为空`);
    }
  }

  static validatePageIndex(pageIndex: number): void {
    if (!Number.isInteger(pageIndex) || pageIndex < 0) {
      throw new Error('pageIndex 必须是从 0 开始的整数');
    }
  }

  static validateAnnotation(annotation: AnnotationPayload): void {
    AnnotationValidator.validatePageIndex(annotation.pageIndex);
    AnnotationValidator.validateFiniteNumber(annotation.x, 'x');
    AnnotationValidator.validateFiniteNumber(annotation.y, 'y');
    AnnotationValidator.validatePositiveNumber(annotation.width, 'width');
    AnnotationValidator.validatePositiveNumber(annotation.height, 'height');

    if (annotation.opacity !== undefined &&
      (annotation.opacity < 0 || annotation.opacity > 1 || !Number.isFinite(annotation.opacity))) {
      throw new Error('opacity 必须在 0 到 1 之间');
    }
    if (annotation.lineWidth !== undefined) {
      AnnotationValidator.validatePositiveNumber(annotation.lineWidth, 'lineWidth');
    }
    if (annotation.fontSize !== undefined) {
      AnnotationValidator.validatePositiveNumber(annotation.fontSize, 'fontSize');
    }
    if (annotation.color !== undefined) {
      AnnotationValidator.validateColor(annotation.color, 'color');
    }
    if (annotation.fontColor !== undefined) {
      AnnotationValidator.validateColor(annotation.fontColor, 'fontColor');
    }

    AnnotationValidator.validateTypeSpecificFields(annotation);
  }

  static validateReply(request: AnnotationReplyCreateRequest | AnnotationReplyUpdateRequest): void {
    AnnotationValidator.validateReplyContent(request.content);
  }

  static validateReplyContent(content: string): void {
    if (content.trim().length === 0) {
      throw new Error('回复内容不能为空');
    }
  }

  private static validateTypeSpecificFields(annotation: AnnotationPayload): void {
    switch (annotation.type) {
      case AnnotationType.TEXTBOX:
      case AnnotationType.STICKYNOTE:
        AnnotationValidator.requireText(annotation.content, 'content');
        break;
      case AnnotationType.REPLACE:
        AnnotationValidator.requireText(annotation.replacementText, 'replacementText');
        break;
      case AnnotationType.ARROW:
        if (annotation.endX === undefined || annotation.endY === undefined) {
          throw new Error('ARROW 必须包含 endX 和 endY');
        }
        AnnotationValidator.validateFiniteNumber(annotation.endX, 'endX');
        AnnotationValidator.validateFiniteNumber(annotation.endY, 'endY');
        break;
      case AnnotationType.FREEHAND:
        if (annotation.points === undefined || annotation.points.length < 2) {
          throw new Error('FREEHAND 至少需要两个路径点');
        }
        annotation.points.forEach((point) => {
          AnnotationValidator.validateFiniteNumber(point.x, 'point.x');
          AnnotationValidator.validateFiniteNumber(point.y, 'point.y');
        });
        break;
      case AnnotationType.STAMP:
        AnnotationValidator.requireText(annotation.stampName, 'stampName');
        break;
      case AnnotationType.LINK:
        if (annotation.link === undefined) {
          throw new Error('LINK 必须包含 link');
        }
        if (annotation.link.type === AnnotationLinkType.URI) {
          AnnotationValidator.requireText(annotation.link.uri, 'link.uri');
        } else if (annotation.link.type === AnnotationLinkType.GOTO_PAGE) {
          if (annotation.link.targetPageIndex === undefined) {
            throw new Error('GOTO_PAGE 必须包含 targetPageIndex');
          }
          AnnotationValidator.validatePageIndex(annotation.link.targetPageIndex);
        }
        break;
      default:
        break;
    }
  }

  private static validateColor(value: string, name: string): void {
    const colorPattern: RegExp = /^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/;
    if (!colorPattern.test(value)) {
      throw new Error(`${name} 必须是 #RRGGBB 或 #AARRGGBB 格式`);
    }
  }

  private static validateFiniteNumber(value: number, name: string): void {
    if (!Number.isFinite(value)) {
      throw new Error(`${name} 必须是有限数字`);
    }
  }

  private static validatePositiveNumber(value: number, name: string): void {
    if (!Number.isFinite(value) || value <= 0) {
      throw new Error(`${name} 必须大于 0`);
    }
  }

  private static requireText(value: string | undefined, name: string): void {
    if (value === undefined || value.trim().length === 0) {
      throw new Error(`${name} 不能为空`);
    }
  }
}
