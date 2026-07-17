import http from '@ohos.net.http'
import util from '@ohos.util'
import { AnnotationDTO, AnnotationReplyDTO } from '../model/OfdTypes'
import { AnnotationApi } from '../model/AnnotationTypes'

const DEFAULT_BASE_URL: string = 'http://82.156.210.167:8080/api/ofd'

/** C 模块独立的 API #5～#16 客户端，A 可直接注入 AnnotationManager 使用。 */
export class AnnotationApiClient implements AnnotationApi {
  private baseUrl: string

  constructor(baseUrl: string = DEFAULT_BASE_URL) {
    this.baseUrl = AnnotationApiClient.normalizeBaseUrl(baseUrl)
  }

  setBaseUrl(baseUrl: string): void {
    this.baseUrl = AnnotationApiClient.normalizeBaseUrl(baseUrl)
  }

  getBaseUrl(): string {
    return this.baseUrl
  }

  async getPageAnnotations(fileId: string, pageIndex: number): Promise<AnnotationDTO[]> {
    return this.request<AnnotationDTO[]>(
      '/' + encodeURIComponent(fileId) + '/annotations?pageIndex=' + String(pageIndex),
      http.RequestMethod.GET)
  }

  async getAllAnnotations(fileId: string): Promise<AnnotationDTO[]> {
    return this.request<AnnotationDTO[]>(
      '/' + encodeURIComponent(fileId) + '/annotations/all', http.RequestMethod.GET)
  }

  async postAnnotation(fileId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    return this.request<AnnotationDTO>(
      '/' + encodeURIComponent(fileId) + '/annotations', http.RequestMethod.POST, request)
  }

  async putAnnotation(fileId: string, annotationId: string, request: AnnotationDTO): Promise<AnnotationDTO> {
    return this.request<AnnotationDTO>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId),
      http.RequestMethod.PUT, request)
  }

  async deleteAnnotation(fileId: string, annotationId: string): Promise<void> {
    await this.request<void>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId),
      http.RequestMethod.DELETE)
  }

  async deletePageAnnotations(fileId: string, pageIndex: number): Promise<void> {
    await this.request<void>(
      '/' + encodeURIComponent(fileId) + '/annotations?pageIndex=' + String(pageIndex),
      http.RequestMethod.DELETE)
  }

  async getAllAnnotationReplies(fileId: string): Promise<AnnotationReplyDTO[]> {
    return this.request<AnnotationReplyDTO[]>(
      '/' + encodeURIComponent(fileId) + '/annotation-replies/all', http.RequestMethod.GET)
  }

  async getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReplyDTO[]> {
    return this.request<AnnotationReplyDTO[]>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId) + '/replies',
      http.RequestMethod.GET)
  }

  async postAnnotationReply(fileId: string, annotationId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    return this.request<AnnotationReplyDTO>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId) + '/replies',
      http.RequestMethod.POST, request)
  }

  async putAnnotationReply(fileId: string, annotationId: string, replyId: string,
    request: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    return this.request<AnnotationReplyDTO>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId) +
        '/replies/' + encodeURIComponent(replyId), http.RequestMethod.PUT, request)
  }

  async deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void> {
    await this.request<void>(
      '/' + encodeURIComponent(fileId) + '/annotations/' + encodeURIComponent(annotationId) +
        '/replies/' + encodeURIComponent(replyId), http.RequestMethod.DELETE)
  }

  async syncAnnotationReplies(fileId: string, replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    return this.request<AnnotationReplyDTO[]>(
      '/' + encodeURIComponent(fileId) + '/annotation-replies/sync', http.RequestMethod.PUT, replies)
  }

  private async request<T>(path: string, method: http.RequestMethod, body?: object): Promise<T> {
    const client: http.HttpRequest = http.createHttp()
    try {
      const options: http.HttpRequestOptions = {
        method: method,
        connectTimeout: 15000,
        readTimeout: 60000,
        expectDataType: http.HttpDataType.OBJECT
      }
      if (body !== undefined) {
        options.header = { 'Content-Type': 'application/json' }
        options.extraData = JSON.stringify(body)
      }
      const response: http.HttpResponse = await client.request(this.baseUrl + path, options)
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(AnnotationApiClient.errorMessage(response))
      }
      return response.result as T
    } finally {
      client.destroy()
    }
  }

  private static normalizeBaseUrl(baseUrl: string): string {
    const trimmed: string = baseUrl.trim()
    return trimmed.endsWith('/') ? trimmed.slice(0, -1) : trimmed
  }

  private static errorMessage(response: http.HttpResponse): string {
    if (typeof response.result === 'string' && response.result.length > 0) {
      return response.result
    }
    if (response.result instanceof ArrayBuffer) {
      try {
        const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
        return decoder.decode(new Uint8Array(response.result))
      } catch (error) {
        return 'HTTP ' + String(response.responseCode)
      }
    }
    return 'HTTP ' + String(response.responseCode)
  }
}
