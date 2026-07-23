import { AnnotationDTO, AnnotationReplyDTO, AnnotationType as OfdAnnotationType } from '../model/OfdTypes'
import { AnnotationApi } from '../model/AnnotationTypes'
import { AppState } from '../store/AppState'
import { AnnotationValidator } from './AnnotationValidator'

/** 批注业务入口：对接 A 的 OfdApi、OfdTypes 和 AppState。 */
export class AnnotationManager {
  private readonly api: AnnotationApi
  private readonly state: AppState | undefined
  private fileId: string
  private annotations: AnnotationDTO[] = []
  private replies: AnnotationReplyDTO[] = []

  constructor(api: AnnotationApi, fileId: string, state?: AppState) {
    AnnotationValidator.validateFileId(fileId)
    this.api = api
    this.fileId = fileId
    this.state = state
  }

  setFileId(fileId: string): void {
    AnnotationValidator.validateFileId(fileId)
    if (this.fileId !== fileId) {
      this.fileId = fileId
      this.annotations = []
      this.replies = []
      this.syncAppState()
    }
  }

  getFileId(): string {
    return this.fileId
  }

  getAnnotations(): AnnotationDTO[] {
    return this.annotations.slice()
  }

  getPageAnnotationsFromCache(pageIndex: number, includeHidden: boolean = false): AnnotationDTO[] {
    AnnotationValidator.validatePageIndex(pageIndex)
    return this.annotations.filter((item: AnnotationDTO) =>
      item.pageIndex === pageIndex && (includeHidden || item.hidden !== true))
  }

  getAnnotationsByType(type: OfdAnnotationType): AnnotationDTO[] {
    return this.annotations.filter((item: AnnotationDTO) => item.type === type)
  }

  getAnnotationById(annotationId: string): AnnotationDTO | undefined {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    return this.annotations.find((item: AnnotationDTO) => item.id === annotationId)
  }

  getReplies(): AnnotationReplyDTO[] {
    return this.replies.slice()
  }

  getRepliesFromCache(annotationId: string): AnnotationReplyDTO[] {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    return this.replies.filter((item: AnnotationReplyDTO) => item.annotationId === annotationId)
  }

  async loadPageAnnotations(pageIndex: number): Promise<AnnotationDTO[]> {
    AnnotationValidator.validatePageIndex(pageIndex)
    const loaded: AnnotationDTO[] = await this.api.getPageAnnotations(this.fileId, pageIndex)
    loaded.forEach((item: AnnotationDTO) => AnnotationValidator.validateAnnotation(item))
    this.annotations = this.annotations
      .filter((item: AnnotationDTO) => item.pageIndex !== pageIndex)
      .concat(loaded)
    this.syncAppState()
    return loaded.slice()
  }

  async loadAllAnnotations(): Promise<AnnotationDTO[]> {
    const loaded: AnnotationDTO[] = await this.api.getAllAnnotations(this.fileId)
    loaded.forEach((item: AnnotationDTO) => AnnotationValidator.validateAnnotation(item))
    this.annotations = loaded.slice()
    this.syncAppState()
    return this.getAnnotations()
  }

  async createAnnotation(request: AnnotationDTO): Promise<AnnotationDTO> {
    AnnotationValidator.validateAnnotation(request)
    const created: AnnotationDTO = await this.api.postAnnotation(this.fileId, request)
    AnnotationValidator.validateId(created.id, 'annotationId')
    AnnotationValidator.validateAnnotation(created)
    this.upsertAnnotation(created)
    return created
  }

  async updateAnnotation(annotationId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    AnnotationValidator.validateAnnotation(request)
    const updated: AnnotationDTO = await this.api.putAnnotation(this.fileId, annotationId, request)
    AnnotationValidator.validateId(updated.id, 'annotationId')
    AnnotationValidator.validateAnnotation(updated)
    this.upsertAnnotation(updated)
    return updated
  }

  async deleteAnnotation(annotationId: string): Promise<void> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    await this.api.deleteAnnotation(this.fileId, annotationId)
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotationId)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.annotationId !== annotationId)
    this.syncAppState()
  }

  async clearPageAnnotations(pageIndex: number): Promise<void> {
    AnnotationValidator.validatePageIndex(pageIndex)
    await this.api.deletePageAnnotations(this.fileId, pageIndex)
    const deletedIds: string[] = []
    this.annotations.forEach((item: AnnotationDTO) => {
      if (item.pageIndex === pageIndex && item.id !== undefined) {
        deletedIds.push(item.id)
      }
    })
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.pageIndex !== pageIndex)
    this.replies = this.replies.filter((reply: AnnotationReplyDTO) =>
      reply.annotationId === undefined || deletedIds.indexOf(reply.annotationId) < 0)
    this.syncAppState()
  }

  async loadAllReplies(): Promise<AnnotationReplyDTO[]> {
    const loaded: AnnotationReplyDTO[] = await this.api.getAllAnnotationReplies(this.fileId)
    this.validateReplies(loaded)
    this.replies = loaded.slice()
    return this.getReplies()
  }

  async loadReplies(annotationId: string): Promise<AnnotationReplyDTO[]> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    const loaded: AnnotationReplyDTO[] = await this.api.getAnnotationReplies(this.fileId, annotationId)
    this.validateReplies(loaded)
    this.replies = this.replies
      .filter((item: AnnotationReplyDTO) => item.annotationId !== annotationId)
      .concat(loaded)
    return loaded.slice()
  }

  async createReply(annotationId: string, request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    AnnotationValidator.validateReply(request)
    request.annotationId = annotationId
    const created: AnnotationReplyDTO = await this.api.postAnnotationReply(this.fileId, annotationId, request)
    this.validateReplyEntity(created)
    this.upsertReply(created)
    return created
  }

  async updateReply(annotationId: string, replyId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    AnnotationValidator.validateId(replyId, 'replyId')
    AnnotationValidator.validateReply(request)
    request.id = replyId
    request.annotationId = annotationId
    const updated: AnnotationReplyDTO = await this.api.putAnnotationReply(
      this.fileId, annotationId, replyId, request)
    this.validateReplyEntity(updated)
    this.upsertReply(updated)
    return updated
  }

  async deleteReply(annotationId: string, replyId: string): Promise<void> {
    AnnotationValidator.validateId(annotationId, 'annotationId')
    AnnotationValidator.validateId(replyId, 'replyId')
    await this.api.deleteAnnotationReply(this.fileId, annotationId, replyId)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== replyId)
  }

  async syncReplies(replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    this.validateReplies(replies)
    const synced: AnnotationReplyDTO[] = await this.api.syncAnnotationReplies(this.fileId, replies.slice())
    this.validateReplies(synced)
    this.replies = synced.slice()
    return this.getReplies()
  }

  private upsertAnnotation(annotation: AnnotationDTO): void {
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotation.id)
    this.annotations.push(annotation)
    this.syncAppState()
  }

  private upsertReply(reply: AnnotationReplyDTO): void {
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== reply.id)
    this.replies.push(reply)
  }

  private validateReplies(replies: AnnotationReplyDTO[]): void {
    replies.forEach((item: AnnotationReplyDTO) => this.validateReplyEntity(item))
  }

  private validateReplyEntity(reply: AnnotationReplyDTO): void {
    AnnotationValidator.validateId(reply.id, 'replyId')
    AnnotationValidator.validateId(reply.annotationId, 'annotationId')
    AnnotationValidator.validateReply(reply)
  }

  private syncAppState(): void {
    if (this.state === undefined) {
      return
    }
    const grouped: Record<number, AnnotationDTO[]> = {}
    this.annotations.forEach((annotation: AnnotationDTO) => {
      if (grouped[annotation.pageIndex] === undefined) {
        grouped[annotation.pageIndex] = []
      }
      grouped[annotation.pageIndex].push(annotation)
    })
    this.state.setAnnotations(grouped)
  }
}
