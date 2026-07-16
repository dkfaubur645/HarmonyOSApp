import { AnnotationDTO, AnnotationReplyDTO } from '../main/ets/model/OfdTypes'
import { AnnotationApi } from '../main/ets/model/AnnotationTypes'

/** 单元测试使用的内存 API，实现与 API #5～#16 相同的业务语义。 */
export class MemoryAnnotationApi implements AnnotationApi {
  private annotations: AnnotationDTO[] = []
  private replies: AnnotationReplyDTO[] = []
  private annotationSequence: number = 1
  private replySequence: number = 1

  async getPageAnnotations(fileId: string, pageIndex: number): Promise<AnnotationDTO[]> {
    return this.annotations.filter((item: AnnotationDTO) => item.pageIndex === pageIndex)
  }

  async getAllAnnotations(fileId: string): Promise<AnnotationDTO[]> {
    return this.annotations.slice()
  }

  async postAnnotation(fileId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    const created: AnnotationDTO = MemoryAnnotationApi.copyAnnotation(
      'annotation-' + String(this.annotationSequence++), request)
    this.annotations.push(created)
    return created
  }

  async putAnnotation(fileId: string, annotationId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    const updated: AnnotationDTO = MemoryAnnotationApi.copyAnnotation(annotationId, request)
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotationId)
    this.annotations.push(updated)
    return updated
  }

  async deleteAnnotation(fileId: string, annotationId: string): Promise<void> {
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.id !== annotationId)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.annotationId !== annotationId)
  }

  async deletePageAnnotations(fileId: string, pageIndex: number): Promise<void> {
    const ids: string[] = []
    this.annotations.forEach((item: AnnotationDTO) => {
      if (item.pageIndex === pageIndex && item.id !== undefined) {
        ids.push(item.id)
      }
    })
    this.annotations = this.annotations.filter((item: AnnotationDTO) => item.pageIndex !== pageIndex)
    this.replies = this.replies.filter((item: AnnotationReplyDTO) =>
      item.annotationId === undefined || ids.indexOf(item.annotationId) < 0)
  }

  async getAllAnnotationReplies(fileId: string): Promise<AnnotationReplyDTO[]> {
    return this.replies.slice()
  }

  async getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReplyDTO[]> {
    return this.replies.filter((item: AnnotationReplyDTO) => item.annotationId === annotationId)
  }

  async postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    const created: AnnotationReplyDTO = {
      id: 'reply-' + String(this.replySequence++),
      annotationId: annotationId,
      content: request.content,
      author: request.author,
      parentReplyId: request.parentReplyId
    }
    this.replies.push(created)
    return created
  }

  async putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    const updated: AnnotationReplyDTO = {
      id: replyId,
      annotationId: annotationId,
      content: request.content,
      author: request.author,
      parentReplyId: request.parentReplyId
    }
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== replyId)
    this.replies.push(updated)
    return updated
  }

  async deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void> {
    this.replies = this.replies.filter((item: AnnotationReplyDTO) => item.id !== replyId)
  }

  async syncAnnotationReplies(fileId: string, replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    this.replies = replies.slice()
    return this.replies.slice()
  }

  private static copyAnnotation(id: string, request: AnnotationDTO): AnnotationDTO {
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
      strokeColor: request.strokeColor,
      lineWidth: request.lineWidth,
      content: request.content,
      fontSize: request.fontSize,
      fontColor: request.fontColor,
      pathPoints: request.pathPoints,
      stampBase64: request.stampBase64,
      actionType: request.actionType,
      targetPageIndex: request.targetPageIndex,
      uri: request.uri,
      hidden: request.hidden
    }
  }
}
