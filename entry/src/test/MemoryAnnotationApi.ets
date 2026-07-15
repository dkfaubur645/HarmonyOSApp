import {
  Annotation,
  AnnotationApi,
  AnnotationCreateRequest,
  AnnotationReply,
  AnnotationReplyCreateRequest,
  AnnotationReplySyncRequest,
  AnnotationReplyUpdateRequest,
  AnnotationPayload
} from '../main/ets/model/AnnotationTypes';

/** 单元测试使用的内存 API，实现与真实服务器相同的业务语义。 */
export class MemoryAnnotationApi implements AnnotationApi {
  private annotations: Annotation[] = [];
  private replies: AnnotationReply[] = [];
  private annotationSequence: number = 1;
  private replySequence: number = 1;

  async getPageAnnotations(fileId: string, pageIndex: number): Promise<Annotation[]> {
    return this.annotations.filter((item) => item.pageIndex === pageIndex);
  }

  async getAllAnnotations(fileId: string): Promise<Annotation[]> {
    return this.annotations.slice();
  }

  async postAnnotation(fileId: string, request: AnnotationCreateRequest): Promise<Annotation> {
    const created: Annotation = this.toAnnotation(`annotation-${this.annotationSequence++}`, request);
    this.annotations.push(created);
    return created;
  }

  async putAnnotation(fileId: string, annotationId: string,
    request: AnnotationPayload): Promise<Annotation> {
    const updated: Annotation = this.toAnnotation(annotationId, request);
    this.annotations = this.annotations.filter((item) => item.id !== annotationId);
    this.annotations.push(updated);
    return updated;
  }

  async deleteAnnotation(fileId: string, annotationId: string): Promise<void> {
    this.annotations = this.annotations.filter((item) => item.id !== annotationId);
    this.replies = this.replies.filter((item) => item.annotationId !== annotationId);
  }

  async deletePageAnnotations(fileId: string, pageIndex: number): Promise<void> {
    const ids: string[] = this.annotations.filter((item) => item.pageIndex === pageIndex).map((item) => item.id);
    this.annotations = this.annotations.filter((item) => item.pageIndex !== pageIndex);
    this.replies = this.replies.filter((item) => ids.indexOf(item.annotationId) < 0);
  }

  async getAllAnnotationReplies(fileId: string): Promise<AnnotationReply[]> {
    return this.replies.slice();
  }

  async getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReply[]> {
    return this.replies.filter((item) => item.annotationId === annotationId);
  }

  async postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyCreateRequest): Promise<AnnotationReply> {
    const created: AnnotationReply = {
      id: `reply-${this.replySequence++}`,
      annotationId: annotationId,
      content: request.content,
      author: request.author
    };
    this.replies.push(created);
    return created;
  }

  async putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyUpdateRequest): Promise<AnnotationReply> {
    const updated: AnnotationReply = {
      id: replyId,
      annotationId: annotationId,
      content: request.content,
      author: request.author
    };
    this.replies = this.replies.filter((item) => item.id !== replyId);
    this.replies.push(updated);
    return updated;
  }

  async deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void> {
    this.replies = this.replies.filter((item) => item.id !== replyId);
  }

  async syncAnnotationReplies(fileId: string, request: AnnotationReplySyncRequest): Promise<AnnotationReply[]> {
    this.replies = request.replies.slice();
    return this.replies.slice();
  }

  private toAnnotation(id: string, request: AnnotationPayload): Annotation {
    return {
      id: id,
      type: request.type,
      pageIndex: request.pageIndex,
      x: request.x,
      y: request.y,
      width: request.width,
      height: request.height,
      color: request.color,
      opacity: request.opacity,
      content: request.content,
      replacementText: request.replacementText,
      fontSize: request.fontSize,
      fontColor: request.fontColor,
      lineWidth: request.lineWidth,
      points: request.points,
      endX: request.endX,
      endY: request.endY,
      stampName: request.stampName,
      link: request.link,
      author: request.author,
      hidden: request.hidden
    };
  }
}
