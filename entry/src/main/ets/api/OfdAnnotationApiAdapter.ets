import { AnnotationDTO, AnnotationReplyDTO } from '../model/OfdTypes'
import { AnnotationApi } from '../model/AnnotationTypes'
import { OfdApi } from './OfdApi'

/**
 * 将 A 的统一 OfdApi 适配为 C 的批注业务接口。
 * 这里只转换返回结构，不重复实现 HTTP 请求。
 */
export class OfdAnnotationApiAdapter implements AnnotationApi {
  private readonly api: OfdApi

  constructor(api: OfdApi = new OfdApi()) {
    this.api = api
  }

  getOfdApi(): OfdApi {
    return this.api
  }

  async getPageAnnotations(fileId: string, pageIndex: number): Promise<AnnotationDTO[]> {
    const result: AnnotationDTO[] = await this.api.getPageAnnotations(fileId, pageIndex)
    return Array.isArray(result) ? result : []
  }

  async getAllAnnotations(fileId: string): Promise<AnnotationDTO[]> {
    const grouped: Record<number, AnnotationDTO[]> = await this.api.getAllAnnotations(fileId)
    const annotations: AnnotationDTO[] = []
    const pageKeys: string[] = Object.keys(grouped)
    for (const pageKey of pageKeys) {
      const pageIndex: number = Number(pageKey)
      if (!Number.isInteger(pageIndex) || pageIndex < 0) {
        console.warn('[OfdAnnotationApiAdapter] 忽略非法批注分页键: ' + pageKey)
        continue
      }
      const pageAnnotations: AnnotationDTO[] | undefined = grouped[Number(pageKey)]
      if (!Array.isArray(pageAnnotations)) {
        continue
      }
      for (const annotation of pageAnnotations) {
        annotation.pageIndex = pageIndex
        annotations.push(annotation)
      }
    }
    return annotations
  }

  async postAnnotation(fileId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    return this.api.postAnnotation(fileId, request)
  }

  async putAnnotation(fileId: string, annotationId: string,
    request: AnnotationDTO): Promise<AnnotationDTO> {
    return this.api.putAnnotation(fileId, annotationId, request)
  }

  async deleteAnnotation(fileId: string, annotationId: string): Promise<void> {
    return this.api.deleteAnnotation(fileId, annotationId)
  }

  async deletePageAnnotations(fileId: string, pageIndex: number): Promise<void> {
    return this.api.deletePageAnnotations(fileId, pageIndex)
  }

  async getAllAnnotationReplies(fileId: string): Promise<AnnotationReplyDTO[]> {
    const result: AnnotationReplyDTO[] = await this.api.getAllAnnotationReplies(fileId)
    return Array.isArray(result) ? result : []
  }

  async getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReplyDTO[]> {
    const result: AnnotationReplyDTO[] = await this.api.getAnnotationReplies(fileId, annotationId)
    return Array.isArray(result) ? result : []
  }

  async postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    return this.api.postAnnotationReply(fileId, annotationId, request)
  }

  async putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    return this.api.putAnnotationReply(fileId, annotationId, replyId, request)
  }

  async deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void> {
    return this.api.deleteAnnotationReply(fileId, annotationId, replyId)
  }

  async syncAnnotationReplies(fileId: string,
    replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    return this.api.syncAnnotationReplies(fileId, replies)
  }
}
