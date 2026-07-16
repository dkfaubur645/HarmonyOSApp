// business/AnnotationManager.ets

import { AnnotationDTO, AnnotationReplyDTO } from '../model/OfdTypes'
import { OfdApi } from '../api/OfdApi'
import { AppState } from '../store/AppState'

/**
 * 批注业务管理器（独立版本，不依赖外部校验器）
 */
export class AnnotationManager {
  private readonly api: OfdApi
  private readonly state: AppState | undefined
  private fileId: string
  private annotations: AnnotationDTO[] = []
  private replies: AnnotationReplyDTO[] = []

  constructor(api: OfdApi, fileId: string, state?: AppState) {
    this.validateFileId(fileId)
    this.api = api
    this.fileId = fileId
    this.state = state
  }

  // ============================================================
  // 校验方法（内联）
  // ============================================================

  private validateFileId(fileId: string): void {
    if (fileId.trim().length === 0) {
      throw new Error('fileId 不能为空，请先解析文档')
    }
  }

  private validateId(id: string | undefined, name: string): void {
    if (id === undefined || id.trim().length === 0) {
      throw new Error(name + ' 不能为空')
    }
  }

  private validatePageIndex(pageIndex: number): void {
    if (!Number.isInteger(pageIndex) || pageIndex < 0) {
      throw new Error('pageIndex 必须是从 0 开始的整数')
    }
  }

  private validatePositiveNumber(value: number, name: string): void {
    if (!Number.isFinite(value) || value <= 0) {
      throw new Error(name + ' 必须大于 0')
    }
  }

  private validateColor(value: string, name: string): void {
    const colorPattern: RegExp = /^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/
    if (!colorPattern.test(value)) {
      throw new Error(name + ' 必须是 #RRGGBB 或 #AARRGGBB 格式')
    }
  }

  private validateAnnotation(annotation: AnnotationDTO): void {
    this.validatePageIndex(annotation.pageIndex)
    if (!Number.isFinite(annotation.x)) {
      throw new Error('x 必须是有限数字')
    }
    if (!Number.isFinite(annotation.y)) {
      throw new Error('y 必须是有限数字')
    }
    this.validatePositiveNumber(annotation.width, 'width')
    this.validatePositiveNumber(annotation.height, 'height')

    if (annotation.opacity !== undefined &&
      (!Number.isFinite(annotation.opacity) || annotation.opacity < 0 || annotation.opacity > 1)) {
      throw new Error('opacity 必须在 0 到 1 之间')
    }
    if (annotation.lineWidth !== undefined) {
      this.validatePositiveNumber(annotation.lineWidth, 'lineWidth')
    }
    if (annotation.fontSize !== undefined) {
      this.validatePositiveNumber(annotation.fontSize, 'fontSize')
    }
    if (annotation.color !== undefined) {
      this.validateColor(annotation.color, 'color')
    }
    if (annotation.strokeColor !== undefined) {
      this.validateColor(annotation.strokeColor, 'strokeColor')
    }
    if (annotation.fontColor !== undefined) {
      this.validateColor(annotation.fontColor, 'fontColor')
    }

    // 类型特定校验
    const type: string = annotation.type
    switch (type) {
      case 'TEXTBOX':
      case 'STICKYNOTE':
      case 'REPLACE':
        if (annotation.content === undefined || annotation.content.trim().length === 0) {
          throw new Error('content 不能为空')
        }
        break
      case 'FREEHAND':
        if (annotation.pathPoints === undefined || annotation.pathPoints.trim().length === 0) {
          throw new Error('pathPoints 不能为空')
        }
        break
      case 'STAMP':
        if (annotation.stampBase64 === undefined || annotation.stampBase64.trim().length === 0) {
          throw new Error('stampBase64 不能为空')
        }
        break
      case 'LINK':
        if (annotation.actionType === 'URI') {
          if (annotation.uri === undefined || annotation.uri.trim().length === 0) {
            throw new Error('uri 不能为空')
          }
        } else if (annotation.actionType === 'GOTO_PAGE') {
          if (annotation.targetPageIndex === undefined) {
            throw new Error('GOTO_PAGE 必须包含 targetPageIndex')
          }
          this.validatePageIndex(annotation.targetPageIndex)
        } else {
          throw new Error('LINK 必须包含有效的 actionType')
        }
        break
      default:
        break
    }
  }

  private validateReply(reply: AnnotationReplyDTO): void {
    if (reply.content.trim().length === 0) {
      throw new Error('回复内容不能为空')
    }
  }

  // ============================================================
  // 会话管理
  // ============================================================

  setFileId(fileId: string): void {
    this.validateFileId(fileId)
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

  // ============================================================
  // 批注查询
  // ============================================================

  getAnnotations(): AnnotationDTO[] {
    return this.annotations.slice()
  }

  getPageAnnotationsFromCache(pageIndex: number, includeHidden: boolean = false): AnnotationDTO[] {
    this.validatePageIndex(pageIndex)
    return this.annotations.filter((item: AnnotationDTO) =>
    item.pageIndex === pageIndex && (includeHidden || item.hidden !== true)
    )
  }

  getAnnotationById(annotationId: string): AnnotationDTO | undefined {
    this.validateId(annotationId, 'annotationId')
    return this.annotations.find((item: AnnotationDTO) => item.id === annotationId)
  }

  getReplies(): AnnotationReplyDTO[] {
    return this.replies.slice()
  }

  getRepliesFromCache(annotationId: string): AnnotationReplyDTO[] {
    this.validateId(annotationId, 'annotationId')
    return this.replies.filter((item: AnnotationReplyDTO) => item.annotationId === annotationId)
  }

  // ============================================================
  // 加载
  // ============================================================

  async loadPageAnnotations(pageIndex: number): Promise<AnnotationDTO[]> {
    this.validatePageIndex(pageIndex)
    const loaded: AnnotationDTO[] = await this.api.getPageAnnotations(this.fileId, pageIndex)
    loaded.forEach((item: AnnotationDTO) => this.validateAnnotation(item))
    this.annotations = this.annotations
      .filter((item: AnnotationDTO) => item.pageIndex !== pageIndex)
      .concat(loaded)
    this.syncAppState()
    return loaded.slice()
  }

  async loadAllAnnotations(): Promise<AnnotationDTO[]> {
    const loaded: AnnotationDTO[] = await this.api.getAllAnnotations(this.fileId)
    loaded.forEach((item: AnnotationDTO) => this.validateAnnotation(item))
    this.annotations = loaded.slice()
    this.syncAppState()
    return this.getAnnotations()
  }

  async loadAllReplies(): Promise<AnnotationReplyDTO[]> {
    const loaded: AnnotationReplyDTO[] = await this.api.getAllAnnotationReplies(this.fileId)
    loaded.forEach((item: AnnotationReplyDTO) => this.validateReply(item))
    this.replies = loaded.slice()
    return this.getReplies()
  }

  async loadReplies(annotationId: string): Promise<AnnotationReplyDTO[]> {
    this.validateId(annotationId, 'annotationId')
    const loaded: AnnotationReplyDTO[] = await this.api.getAnnotationReplies(this.fileId, annotationId)
    loaded.forEach((item: AnnotationReplyDTO) => this.validateReply(item))
    this.replies = this.replies
      .filter((item: AnnotationReplyDTO) => item.annotationId !== annotationId)
      .concat(loaded)
    return loaded.slice()
  }

  // ============================================================
  // 批注 CRUD
  // ============================================================

  async createAnnotation(request: AnnotationDTO): Promise<AnnotationDTO> {
    this.validateAnnotation(request)
    const created: AnnotationDTO = await this.api.postAnnotation(this.fileId, request)
    this.validateId(created.id, 'annotationId')
    this.validateAnnotation(created)
    this.upsertAnnotation(created)
    return created
  }

  async updateAnnotation(annotationId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    this.validateId(annotationId, 'annotationId')
    this.validateAnnotation(request)
    const updated: AnnotationDTO = await this.api.putAnnotation(this.fileId, annotationId, request)
    this.validateId(updated.id, 'annotationId')
    this.validateAnnotation(updated)
    this.upsertAnnotation(updated)
    return updated
  }

  async deleteAnnotation(annotationId: string): Promise<void> {
    this.validateId(annotationId, 'annotationId')
    await this.api.deleteAnnotation(this.fileId, annotationId)
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotationId)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.annotationId !== annotationId)
    this.syncAppState()
  }

  async clearPageAnnotations(pageIndex: number): Promise<void> {
    this.validatePageIndex(pageIndex)
    await this.api.deletePageAnnotations(this.fileId, pageIndex)
    const deletedIds: string[] = []
    this.annotations.forEach((item: AnnotationDTO) => {
      if (item.pageIndex === pageIndex && item.id !== undefined) {
        deletedIds.push(item.id)
      }
    })
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.pageIndex !== pageIndex)
    this.replies = this.replies.filter((reply: AnnotationReplyDTO) =>
    reply.annotationId === undefined || !deletedIds.includes(reply.annotationId)
    )
    this.syncAppState()
  }

  async toggleAnnotationHidden(annotationId: string, hidden: boolean): Promise<AnnotationDTO> {
    const existing: AnnotationDTO | undefined = this.getAnnotationById(annotationId)
    if (!existing) {
      throw new Error('批注不存在: ' + annotationId)
    }
    const updatedRequest: AnnotationDTO = JSON.parse(JSON.stringify(existing)) as AnnotationDTO
    updatedRequest.hidden = hidden
    return this.updateAnnotation(annotationId, updatedRequest)
  }

  // ============================================================
  // 回复 CRUD
  // ============================================================

  async createReply(annotationId: string, request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    this.validateId(annotationId, 'annotationId')
    this.validateReply(request)
    request.annotationId = annotationId
    const created: AnnotationReplyDTO = await this.api.postAnnotationReply(this.fileId, annotationId, request)
    this.validateId(created.id, 'replyId')
    this.validateReply(created)
    this.upsertReply(created)
    return created
  }

  async updateReply(annotationId: string, replyId: string, request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    this.validateId(annotationId, 'annotationId')
    this.validateId(replyId, 'replyId')
    this.validateReply(request)
    request.id = replyId
    request.annotationId = annotationId
    const updated: AnnotationReplyDTO = await this.api.putAnnotationReply(this.fileId, annotationId, replyId, request)
    this.validateId(updated.id, 'replyId')
    this.validateReply(updated)
    this.upsertReply(updated)
    return updated
  }

  async deleteReply(annotationId: string, replyId: string): Promise<void> {
    this.validateId(annotationId, 'annotationId')
    this.validateId(replyId, 'replyId')
    await this.api.deleteAnnotationReply(this.fileId, annotationId, replyId)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== replyId)
  }

  async syncReplies(replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    replies.forEach((item: AnnotationReplyDTO) => this.validateReply(item))
    const synced: AnnotationReplyDTO[] = await this.api.syncAnnotationReplies(this.fileId, replies.slice())
    synced.forEach((item: AnnotationReplyDTO) => this.validateReply(item))
    this.replies = synced.slice()
    return this.getReplies()
  }

  // ============================================================
  // 内部辅助
  // ============================================================

  private upsertAnnotation(annotation: AnnotationDTO): void {
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotation.id)
    this.annotations.push(annotation)
    this.syncAppState()
  }

  private upsertReply(reply: AnnotationReplyDTO): void {
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== reply.id)
    this.replies.push(reply)
  }

  private syncAppState(): void {
    if (this.state === undefined) {
      return
    }
    const grouped: Record<number, AnnotationDTO[]> = {}
    this.annotations.forEach((annotation: AnnotationDTO) => {
      if (!grouped[annotation.pageIndex]) {
        grouped[annotation.pageIndex] = []
      }
      grouped[annotation.pageIndex].push(annotation)
    })
    this.state.setAnnotations(grouped)
  }
}