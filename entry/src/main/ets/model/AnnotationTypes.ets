/**
 * 批注核心领域模型，定义13种批注、回复、链接、手绘点和 API
 *
 * 本文件由 C 模块维护，避免与 A 正在建设的 OfdTypes.ets 产生并行开发冲突。
 * 集成时 OfdTypes.ets 可以直接重新导出这里的类型。
 */

export enum AnnotationType {
  HIGHLIGHT = 'HIGHLIGHT',
  UNDERLINE = 'UNDERLINE',
  SQUIGGLY = 'SQUIGGLY',
  STRIKEOUT = 'STRIKEOUT',
  REPLACE = 'REPLACE',
  TEXTBOX = 'TEXTBOX',
  STICKYNOTE = 'STICKYNOTE',
  ARROW = 'ARROW',
  CIRCLE = 'CIRCLE',
  RECTANGLE = 'RECTANGLE',
  FREEHAND = 'FREEHAND',
  STAMP = 'STAMP',
  LINK = 'LINK'
}

export enum AnnotationLinkType {
  GOTO_PAGE = 'GOTO_PAGE',
  URI = 'URI'
}

export interface AnnotationPoint {
  x: number;
  y: number;
}

export interface AnnotationLink {
  type: AnnotationLinkType;
  uri?: string;
  targetPageIndex?: number;
}

/** 新增和修改批注共用的数据结构，坐标单位统一为毫米。 */
export interface AnnotationPayload {
  type: AnnotationType;
  pageIndex: number;
  x: number;
  y: number;
  width: number;
  height: number;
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
  hidden?: boolean;
}

export interface Annotation extends AnnotationPayload {
  id: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface AnnotationCreateRequest extends AnnotationPayload {
}

export interface AnnotationUpdateRequest extends AnnotationPayload {
}

export interface AnnotationReply {
  id: string;
  annotationId: string;
  content: string;
  author?: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface AnnotationReplyCreateRequest {
  content: string;
  author?: string;
}

export interface AnnotationReplyUpdateRequest {
  content: string;
  author?: string;
}

export interface AnnotationReplySyncRequest {
  replies: AnnotationReply[];
}

/**
 * C 模块依赖的最小 API 契约。A 的 OfdApi 完成后只需实现这些方法即可联调。
 */
export interface AnnotationApi {
  getPageAnnotations(fileId: string, pageIndex: number): Promise<Annotation[]>;
  getAllAnnotations(fileId: string): Promise<Annotation[]>;
  postAnnotation(fileId: string, request: AnnotationCreateRequest): Promise<Annotation>;
  putAnnotation(fileId: string, annotationId: string, request: AnnotationPayload): Promise<Annotation>;
  deleteAnnotation(fileId: string, annotationId: string): Promise<void>;
  deletePageAnnotations(fileId: string, pageIndex: number): Promise<void>;
  getAllAnnotationReplies(fileId: string): Promise<AnnotationReply[]>;
  getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReply[]>;
  postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyCreateRequest): Promise<AnnotationReply>;
  putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyUpdateRequest): Promise<AnnotationReply>;
  deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void>;
  syncAnnotationReplies(fileId: string, request: AnnotationReplySyncRequest): Promise<AnnotationReply[]>;
}
