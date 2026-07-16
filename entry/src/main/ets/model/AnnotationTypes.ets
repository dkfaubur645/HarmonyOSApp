import {
  AnnotationDTO,
  AnnotationReplyDTO,
  AnnotationType as OfdAnnotationType,
  LinkActionType
} from './OfdTypes'

/** 兼容 ArkTS 的批注类型常量，实际类型以 A 的 OfdTypes 为唯一来源。 */
export class AnnotationType {
  static readonly HIGHLIGHT: OfdAnnotationType = 'HIGHLIGHT'
  static readonly UNDERLINE: OfdAnnotationType = 'UNDERLINE'
  static readonly SQUIGGLY: OfdAnnotationType = 'SQUIGGLY'
  static readonly STRIKEOUT: OfdAnnotationType = 'STRIKEOUT'
  static readonly REPLACE: OfdAnnotationType = 'REPLACE'
  static readonly TEXTBOX: OfdAnnotationType = 'TEXTBOX'
  static readonly STICKYNOTE: OfdAnnotationType = 'STICKYNOTE'
  static readonly ARROW: OfdAnnotationType = 'ARROW'
  static readonly CIRCLE: OfdAnnotationType = 'CIRCLE'
  static readonly RECTANGLE: OfdAnnotationType = 'RECTANGLE'
  static readonly FREEHAND: OfdAnnotationType = 'FREEHAND'
  static readonly STAMP: OfdAnnotationType = 'STAMP'
  static readonly LINK: OfdAnnotationType = 'LINK'
}

export class AnnotationLinkType {
  static readonly GOTO_PAGE: LinkActionType = 'GOTO_PAGE'
  static readonly URI: LinkActionType = 'URI'
}

export interface AnnotationPoint {
  x: number
  y: number
}

export interface AnnotationDraftOptions {
  color?: string
  opacity?: number
  content?: string
  fontSize?: number
  fontColor?: string
  strokeColor?: string
  lineWidth?: number
  points?: AnnotationPoint[]
  stampBase64?: string
  actionType?: LinkActionType
  targetPageIndex?: number
  uri?: string
  hidden?: boolean
}

/** C 模块依赖的 API #5～#16 契约。 */
export interface AnnotationApi {
  getPageAnnotations(fileId: string, pageIndex: number): Promise<AnnotationDTO[]>
  getAllAnnotations(fileId: string): Promise<AnnotationDTO[]>
  postAnnotation(fileId: string, request: AnnotationDTO): Promise<AnnotationDTO>
  putAnnotation(fileId: string, annotationId: string, request: AnnotationDTO): Promise<AnnotationDTO>
  deleteAnnotation(fileId: string, annotationId: string): Promise<void>
  deletePageAnnotations(fileId: string, pageIndex: number): Promise<void>
  getAllAnnotationReplies(fileId: string): Promise<AnnotationReplyDTO[]>
  getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReplyDTO[]>
  postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO>
  putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO>
  deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void>
  syncAnnotationReplies(fileId: string, replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]>
}
