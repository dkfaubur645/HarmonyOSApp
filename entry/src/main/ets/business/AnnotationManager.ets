//实现批注 CRUD、缓存、查询以及回复管理

import {
  Annotation,
  AnnotationApi,
  AnnotationCreateRequest,
  AnnotationReply,
  AnnotationReplyCreateRequest,
  AnnotationReplySyncRequest,
  AnnotationReplyUpdateRequest,
  AnnotationType,
  AnnotationPayload
} from '../model/AnnotationTypes';
import { AnnotationValidator } from './AnnotationValidator';

/**
 * 批注业务入口。
 * 只依赖 AnnotationApi 契约，不直接依赖 OfdApi
 */
export class AnnotationManager {
  private readonly api: AnnotationApi;
  private fileId: string;
  private annotations: Annotation[] = [];
  private replies: AnnotationReply[] = [];

  constructor(api: AnnotationApi, fileId: string) {
    AnnotationValidator.validateFileId(fileId);
    this.api = api;
    this.fileId = fileId;
  }

  setFileId(fileId: string): void {
    AnnotationValidator.validateFileId(fileId);
    if (this.fileId !== fileId) {
      this.fileId = fileId;
      this.annotations = [];
      this.replies = [];
    }
  }

  getFileId(): string {
    return this.fileId;
  }

  getAnnotations(): Annotation[] {
    return this.annotations.slice();
  }

  getPageAnnotationsFromCache(pageIndex: number): Annotation[] {
    AnnotationValidator.validatePageIndex(pageIndex);
    return this.annotations.filter((item) => item.pageIndex === pageIndex && item.hidden !== true);
  }

  getAnnotationsByType(type: AnnotationType): Annotation[] {
    return this.annotations.filter((item) => item.type === type);
  }

  getAnnotationById(annotationId: string): Annotation | undefined {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    return this.annotations.find((item) => item.id === annotationId);
  }

  getReplies(): AnnotationReply[] {
    return this.replies.slice();
  }

  getRepliesFromCache(annotationId: string): AnnotationReply[] {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    return this.replies.filter((item) => item.annotationId === annotationId);
  }

  async loadPageAnnotations(pageIndex: number): Promise<Annotation[]> {
    AnnotationValidator.validatePageIndex(pageIndex);
    const loaded: Annotation[] = await this.api.getPageAnnotations(this.fileId, pageIndex);
    loaded.forEach((item) => AnnotationValidator.validateAnnotation(item));
    this.annotations = this.annotations.filter((item) => item.pageIndex !== pageIndex).concat(loaded);
    return loaded.slice();
  }

  async loadAllAnnotations(): Promise<Annotation[]> {
    const loaded: Annotation[] = await this.api.getAllAnnotations(this.fileId);
    loaded.forEach((item) => AnnotationValidator.validateAnnotation(item));
    this.annotations = loaded.slice();
    return this.getAnnotations();
  }

  async createAnnotation(request: AnnotationCreateRequest): Promise<Annotation> {
    AnnotationValidator.validateAnnotation(request);
    const created: Annotation = await this.api.postAnnotation(this.fileId, request);
    AnnotationValidator.validateId(created.id, 'annotationId');
    AnnotationValidator.validateAnnotation(created);
    this.upsertAnnotation(created);
    return created;
  }

  async updateAnnotation(annotationId: string, request: AnnotationPayload): Promise<Annotation> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    AnnotationValidator.validateAnnotation(request);
    const updated: Annotation = await this.api.putAnnotation(this.fileId, annotationId, request);
    AnnotationValidator.validateAnnotation(updated);
    this.upsertAnnotation(updated);
    return updated;
  }

  async deleteAnnotation(annotationId: string): Promise<void> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    await this.api.deleteAnnotation(this.fileId, annotationId);
    this.annotations = this.annotations.filter((item) => item.id !== annotationId);
    this.replies = this.replies.filter((item) => item.annotationId !== annotationId);
  }

  async clearPageAnnotations(pageIndex: number): Promise<void> {
    AnnotationValidator.validatePageIndex(pageIndex);
    await this.api.deletePageAnnotations(this.fileId, pageIndex);
    const deletedIds: string[] = this.annotations
      .filter((item) => item.pageIndex === pageIndex)
      .map((item) => item.id);
    this.annotations = this.annotations.filter((item) => item.pageIndex !== pageIndex);
    this.replies = this.replies.filter((reply) => deletedIds.indexOf(reply.annotationId) < 0);
  }

  async loadAllReplies(): Promise<AnnotationReply[]> {
    const loaded: AnnotationReply[] = await this.api.getAllAnnotationReplies(this.fileId);
    this.validateReplies(loaded);
    this.replies = loaded.slice();
    return this.getReplies();
  }

  async loadReplies(annotationId: string): Promise<AnnotationReply[]> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    const loaded: AnnotationReply[] = await this.api.getAnnotationReplies(this.fileId, annotationId);
    this.validateReplies(loaded);
    this.replies = this.replies.filter((item) => item.annotationId !== annotationId).concat(loaded);
    return loaded.slice();
  }

  async createReply(annotationId: string, request: AnnotationReplyCreateRequest): Promise<AnnotationReply> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    AnnotationValidator.validateReply(request);
    const created: AnnotationReply = await this.api.postAnnotationReply(this.fileId, annotationId, request);
    this.validateReplyEntity(created);
    this.upsertReply(created);
    return created;
  }

  async updateReply(annotationId: string, replyId: string,
    request: AnnotationReplyUpdateRequest): Promise<AnnotationReply> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    AnnotationValidator.validateId(replyId, 'replyId');
    AnnotationValidator.validateReply(request);
    const updated: AnnotationReply = await this.api.putAnnotationReply(
      this.fileId, annotationId, replyId, request);
    this.validateReplyEntity(updated);
    this.upsertReply(updated);
    return updated;
  }

  async deleteReply(annotationId: string, replyId: string): Promise<void> {
    AnnotationValidator.validateId(annotationId, 'annotationId');
    AnnotationValidator.validateId(replyId, 'replyId');
    await this.api.deleteAnnotationReply(this.fileId, annotationId, replyId);
    this.replies = this.replies.filter((item) => item.id !== replyId);
  }

  async syncReplies(replies: AnnotationReply[]): Promise<AnnotationReply[]> {
    this.validateReplies(replies);
    const request: AnnotationReplySyncRequest = { replies: replies.slice() };
    const synced: AnnotationReply[] = await this.api.syncAnnotationReplies(this.fileId, request);
    this.validateReplies(synced);
    this.replies = synced.slice();
    return this.getReplies();
  }

  private upsertAnnotation(annotation: Annotation): void {
    this.annotations = this.annotations.filter((item) => item.id !== annotation.id);
    this.annotations.push(annotation);
  }

  private upsertReply(reply: AnnotationReply): void {
    this.replies = this.replies.filter((item) => item.id !== reply.id);
    this.replies.push(reply);
  }

  private validateReplies(replies: AnnotationReply[]): void {
    replies.forEach((item) => this.validateReplyEntity(item));
  }

  private validateReplyEntity(reply: AnnotationReply): void {
    AnnotationValidator.validateId(reply.id, 'replyId');
    AnnotationValidator.validateId(reply.annotationId, 'annotationId');
    AnnotationValidator.validateReplyContent(reply.content);
  }
}
