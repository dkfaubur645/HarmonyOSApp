//创建不同类型批注并补充默认样式

import {
  AnnotationCreateRequest,
  AnnotationLink,
  AnnotationPoint,
  AnnotationType
} from '../model/AnnotationTypes';
import { AnnotationValidator } from './AnnotationValidator';

export interface AnnotationDraftOptions {
  color?: string;
  opacity?: number;
  content?: string;
  replacementText?: string;
  fontSize?: number;
  fontColor?: string;
  lineWidth?: number;
  points?: AnnotationPoint[];
  endX?: number;
  endY?: number;
  stampName?: string;
  link?: AnnotationLink;
  author?: string;
}

export class AnnotationFactory {
  static create(type: AnnotationType, pageIndex: number, x: number, y: number,
    width: number, height: number, options: AnnotationDraftOptions = {}): AnnotationCreateRequest {
    const request: AnnotationCreateRequest = {
      type: type,
      pageIndex: pageIndex,
      x: x,
      y: y,
      width: width,
      height: height,
      color: options.color === undefined ? AnnotationFactory.defaultColor(type) : options.color,
      opacity: options.opacity === undefined ? AnnotationFactory.defaultOpacity(type) : options.opacity,
      content: options.content,
      replacementText: options.replacementText,
      fontSize: options.fontSize === undefined ? 12 : options.fontSize,
      fontColor: options.fontColor === undefined ? '#333333' : options.fontColor,
      lineWidth: options.lineWidth === undefined ? 1 : options.lineWidth,
      points: options.points,
      endX: options.endX,
      endY: options.endY,
      stampName: options.stampName,
      link: options.link,
      author: options.author,
      hidden: false
    };
    AnnotationValidator.validateAnnotation(request);
    return request;
  }

  private static defaultColor(type: AnnotationType): string {
    switch (type) {
      case AnnotationType.HIGHLIGHT:
        return '#FFF59D';
      case AnnotationType.STICKYNOTE:
        return '#FFD54F';
      case AnnotationType.REPLACE:
      case AnnotationType.STRIKEOUT:
        return '#E53935';
      case AnnotationType.LINK:
        return '#1976D2';
      default:
        return '#333333';
    }
  }

  private static defaultOpacity(type: AnnotationType): number {
    return type === AnnotationType.HIGHLIGHT ? 0.45 : 1;
  }
}
