// api/OfdApi.ets

import http from '@ohos.net.http'
import util from '@ohos.util'
import { readFileToArrayBuffer, buildMultipartBody } from '../utils/FileUtil'
import {
  OfdDocumentDTO,
  AnnotationDTO,
  AnnotationReplyDTO,
  PdfExportRequest,
  SplitOfdRequest,
  PdfPageCountResponse,
  SignatureVerifyResult,
  OutlineItem
} from '../model/OfdTypes'

const DEFAULT_BASE_URL: string = 'http://82.156.210.167:8080/api/ofd'

// ============================================================
// 自定义 MultiFormData 接口（匹配 http.MultiFormData）
// ============================================================

// ============================================================
// OfdApi 类
// ============================================================

export class OfdApi {
  private baseUrl: string

  constructor() {
    this.baseUrl = DEFAULT_BASE_URL
  }

  setBaseUrl(url: string): void {
    let cleanUrl: string = url.trim()
    if (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.slice(0, -1)
    }
    this.baseUrl = cleanUrl
  }

  getBaseUrl(): string {
    return this.baseUrl
  }

  // ============================================================
  // 统一请求方法
  // ============================================================

  private async request<T>(
    path: string,
    method: http.RequestMethod,
    body?: object | string,
    fileUri?: string,
    fileName?: string,
    isBinaryResponse?: boolean,
    timeout?: number,
    fields?: Record<string, string | number>
  ): Promise<T> {
    const client: http.HttpRequest = http.createHttp()
    try {
      let extraData: string | ArrayBuffer | undefined = undefined
      let header: Record<string, string> = {}

      // ---------- 文件上传 ----------
      if (fileUri) {
        const fileData: ArrayBuffer = await readFileToArrayBuffer(fileUri)
        const multipart = buildMultipartBody(
          fileData,
          fileName || 'doc.ofd',
          'file',
          fields
        )
        extraData = multipart.body
        header = { 'Content-Type': multipart.contentType }
      }

      // ---------- JSON 请求 ----------
      if (body && !fileUri) {
        if (typeof body === 'string') {
          extraData = body
        } else {
          extraData = JSON.stringify(body)
        }
        header = { 'Content-Type': 'application/json' }
      }

      const url: string = this.baseUrl + path
      console.info('[OfdApi] ' + method + ' ' + url)
      console.info('[OfdApi] 是否有文件: ' + (fileUri ? '是' : '否'))

      const timeoutMs: number = timeout || 30000
      const isBinary: boolean = isBinaryResponse || false

      const requestOptions: http.HttpRequestOptions = {
        method: method,
        header: header,
        extraData: extraData,
        expectDataType: isBinary ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.OBJECT,
        connectTimeout: timeoutMs,
        readTimeout: timeoutMs,
      }

      const response: http.HttpResponse = await client.request(url, requestOptions)

      // ---------- 错误处理 ----------
      if (response.responseCode < 200 || response.responseCode >= 300) {
        console.info('[OfdApi] 错误响应码: ' + response.responseCode)
        console.info('[OfdApi] 响应头: ' + JSON.stringify(response.header))

        if (typeof response.result === 'string') {
          console.info('[OfdApi] 错误响应体(字符串): ' + response.result)
        } else if (response.result instanceof ArrayBuffer) {
          try {
            const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
            const errorText: string = decoder.decode(new Uint8Array(response.result))
            console.info('[OfdApi] 错误响应体(解码后): ' + errorText)
          } catch (e) {
            console.info('[OfdApi] 错误响应体: 无法解码，原始二进制长度=' + response.result.byteLength)
          }
        } else {
          console.info('[OfdApi] 错误响应体(其他类型): ' + JSON.stringify(response.result))
        }

        let errorMsg: string = 'HTTP ' + response.responseCode
        if (typeof response.result === 'string') {
          errorMsg = response.result
        } else if (response.result instanceof ArrayBuffer) {
          try {
            const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
            errorMsg = decoder.decode(new Uint8Array(response.result))
          } catch (e) {
            errorMsg = 'HTTP ' + response.responseCode
          }
        }
        throw new Error(errorMsg)
      }

      return response.result as T
    } finally {
      client.destroy()
    }
  }

  // ============================================================
  // #1 ~ #17：核心 API + 批注 API
  // ============================================================

  // #1 GET /health
  async health(): Promise<string> {
    const client: http.HttpRequest = http.createHttp()
    const url: string = this.baseUrl + '/health'

    try {
      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 10000,
        readTimeout: 10000,
      })

      if (response.responseCode !== 200) {
        throw new Error('HTTP ' + response.responseCode)
      }

      if (typeof response.result === 'string') {
        return response.result
      }

      if (response.result instanceof ArrayBuffer) {
        const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
        return decoder.decode(new Uint8Array(response.result))
      }

      return JSON.stringify(response.result)
    } finally {
      client.destroy()
    }
  }

  // #2 POST /parse
  async parseOfd(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    return this.request<OfdDocumentDTO>('/parse', http.RequestMethod.POST, undefined, fileUri, fileName, false, 300000)
  }

  /**
   * #3 POST /parse-pdf
   *
   * 与 Web 端一致：后端只返回页尺寸 + fileId，页面内容为空（elements=[]）。
   * 真正的 PDF 画面必须由移动端用本地 PDF 渲染器（如 pdf.js / PDFKit / 系统 PdfView）
   * 根据「本地 PDF 文件字节」绘制；批注走 annotations API。
   *
   * 切勿把「elements 为空」当成失败再去调 /from-pdf：
   * PDF→OFD 对票据/表格类文档经常只转出模板边框，文字丢失，出现「只显示模板层」。
   */
  async parsePdf(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    return this.request<OfdDocumentDTO>(
      '/parse-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, false, 300000)
  }

  /**
   * 显式：PDF → OFD 再 parse（仅在需要 OFD 元素编辑、且接受转换损耗时使用）。
   * 打开预览请用 parsePdf + 本地 PDF 渲染，不要用本方法。
   */
  async parsePdfAsOfd(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    const ofdData: ArrayBuffer = await this.convertPdfToOfdWithRetry(fileUri, fileName)
    const ofdName: string = this.replaceFileExtension(fileName, '.ofd')
    return this.parseOfdBuffer(ofdData, ofdName)
  }

  private async convertPdfToOfdWithRetry(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    let lastMessage: string = '未知错误'
    for (let attempt: number = 1; attempt <= 3; attempt++) {
      try {
        console.info('[OfdApi] PDF 转 OFD，第 ' + String(attempt) + ' 次尝试')
        return await this.fromPdf(fileUri, fileName)
      } catch (error) {
        lastMessage = error instanceof Error ? error.message : String(error)
        console.warn('[OfdApi] PDF 转 OFD 第 ' + String(attempt) + ' 次失败: ' + lastMessage)
        if (attempt < 3) {
          await new Promise<void>((resolve: () => void) => {
            setTimeout(resolve, 1000)
          })
        }
      }
    }
    throw new Error('服务器连续 3 次无法完成 PDF 转换，请稍后重试。最后一次错误：' + lastMessage)
  }

  private replaceFileExtension(fileName: string, extension: string): string {
    const dotIndex: number = fileName.lastIndexOf('.')
    return (dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName) + extension
  }

  private async parseOfdBuffer(fileData: ArrayBuffer, fileName: string): Promise<OfdDocumentDTO> {
    const multipart = buildMultipartBody(fileData, fileName, 'file')
    const client: http.HttpRequest = http.createHttp()
    try {
      const response: http.HttpResponse = await client.request(this.baseUrl + '/parse', {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': multipart.contentType },
        extraData: multipart.body,
        expectDataType: http.HttpDataType.OBJECT,
        connectTimeout: 60000,
        readTimeout: 300000,
      })
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error('PDF 转 OFD 后解析失败: HTTP ' + String(response.responseCode))
      }
      if (typeof response.result === 'string') {
        return JSON.parse(response.result) as OfdDocumentDTO
      }
      if (response.result instanceof ArrayBuffer) {
        const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
        return JSON.parse(decoder.decode(new Uint8Array(response.result))) as OfdDocumentDTO
      }
      return response.result as OfdDocumentDTO
    } finally {
      client.destroy()
    }
  }

  // #4 POST /save
  async save(doc: OfdDocumentDTO): Promise<SaveResult> {
    const client: http.HttpRequest = http.createHttp()
    const url: string = this.baseUrl + '/save'

    // 序列化请求体，记录大小便于排查
    const payload: string = JSON.stringify(doc)
    console.info('[OfdApi] POST /save 请求体大小: ' + String(payload.length) + ' chars (' +
      String((payload.length / 1024).toFixed(1)) + ' KB), 页数: ' + String(doc.pageCount))

    try {
      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: payload,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 60000,
        readTimeout: 600000,
      })

      if (response.responseCode !== 200) {
        let errorMsg: string = 'HTTP ' + response.responseCode
        if (typeof response.result === 'string') {
          errorMsg = 'HTTP ' + String(response.responseCode) + ': ' + response.result
        } else if (response.result instanceof ArrayBuffer) {
          try {
            const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
            const body: string = decoder.decode(new Uint8Array(response.result))
            errorMsg = 'HTTP ' + String(response.responseCode) + ': ' + body
          } catch (e) {
            errorMsg = 'HTTP ' + String(response.responseCode) + ' (响应体无法解析)'
          }
        }
        console.error('[OfdApi] /save 失败: ' + errorMsg + ', 请求体大小: ' + String(payload.length))
        throw new Error(errorMsg)
      }

      let syncHeaders: ElementSyncItem[] = []
      const header: Record<string, string> = response.header as Record<string, string>
      const syncHeader: string | undefined = header['x-ofd-element-sync'] || header['X-OFD-Element-Sync']
      if (syncHeader) {
        try {
          syncHeaders = JSON.parse(syncHeader) as ElementSyncItem[]
          console.info('[OfdApi] 同步 ' + syncHeaders.length + ' 个元素')
        } catch (e) {
          syncHeaders = []
        }
      }

      return {
        arrayBuffer: response.result as ArrayBuffer,
        syncHeaders: syncHeaders
      }
    } finally {
      client.destroy()
    }
  }

  // #5 GET /{fileId}/annotations
  async getPageAnnotations(fileId: string, pageIndex: number): Promise<AnnotationDTO[]> {
    const path: string = '/' + fileId + '/annotations?pageIndex=' + String(pageIndex)
    return this.request<AnnotationDTO[]>(path, http.RequestMethod.GET, undefined, undefined, undefined, false, 60000)
  }

  // #6 GET /{fileId}/annotations/all
  async getAllAnnotations(fileId: string): Promise<Record<number, AnnotationDTO[]>> {
    const path: string = '/' + fileId + '/annotations/all'
    return this.request<Record<number, AnnotationDTO[]>>(path, http.RequestMethod.GET, undefined, undefined, undefined, false, 60000)
  }

  private buildAnnotationPayload(annotation: AnnotationDTO): Record<string, Object> {
    if (!Number.isInteger(annotation.pageIndex) || annotation.pageIndex < 0) {
      throw new Error('pageIndex 必须是从 0 开始的整数')
    }
    const requestFields: string[] = [
      'type', 'pageIndex', 'x', 'y', 'width', 'height',
      'color', 'opacity', 'strokeColor', 'lineWidth',
      'content', 'fontSize', 'fontColor', 'pathPoints',
      'stampBase64', 'actionType', 'targetPageIndex', 'uri', 'hidden'
    ]
    const payload: Record<string, Object> =
      JSON.parse(JSON.stringify(annotation, requestFields)) as Record<string, Object>
    payload['pageIndex'] = annotation.pageIndex
    return payload
  }

  // #7 POST /{fileId}/annotations
  async postAnnotation(fileId: string, annotation: AnnotationDTO): Promise<AnnotationDTO> {
    const payload: Record<string, Object> = this.buildAnnotationPayload(annotation)
    const path: string = '/' + encodeURIComponent(fileId) + '/annotations'
    return this.request<AnnotationDTO>(path, http.RequestMethod.POST, payload, undefined, undefined, false, 60000)
  }

  // #8 PUT /{fileId}/annotations/{id}
  async putAnnotation(fileId: string, annotationId: string, annotation: AnnotationDTO): Promise<AnnotationDTO> {
    const payload: Record<string, Object> = this.buildAnnotationPayload(annotation)
    const path: string = '/' + encodeURIComponent(fileId) +
      '/annotations/' + encodeURIComponent(annotationId)
    return this.request<AnnotationDTO>(path, http.RequestMethod.PUT, payload, undefined, undefined, false, 60000)
  }

  // #9 DELETE /{fileId}/annotations/{id}
  async deleteAnnotation(fileId: string, annotationId: string): Promise<void> {
    const path: string = '/' + fileId + '/annotations/' + annotationId
    return this.request<void>(path, http.RequestMethod.DELETE, undefined, undefined, undefined, false, 60000)
  }

  // #10 DELETE /{fileId}/annotations?pageIndex={pageIndex}
  async deletePageAnnotations(fileId: string, pageIndex: number): Promise<void> {
    const path: string = '/' + fileId + '/annotations?pageIndex=' + String(pageIndex)
    return this.request<void>(path, http.RequestMethod.DELETE, undefined, undefined, undefined, false, 60000)
  }

  // #11 GET /{fileId}/annotation-replies/all
  async getAllAnnotationReplies(fileId: string): Promise<AnnotationReplyDTO[]> {
    const path: string = '/' + fileId + '/annotation-replies/all'
    return this.request<AnnotationReplyDTO[]>(path, http.RequestMethod.GET, undefined, undefined, undefined, false, 60000)
  }

  // #12 GET /{fileId}/annotations/{id}/replies
  async getAnnotationReplies(fileId: string, annotationId: string): Promise<AnnotationReplyDTO[]> {
    const path: string = '/' + fileId + '/annotations/' + annotationId + '/replies'
    return this.request<AnnotationReplyDTO[]>(path, http.RequestMethod.GET, undefined, undefined, undefined, false, 60000)
  }

  // #13 POST /{fileId}/annotations/{id}/replies
  async postAnnotationReply(fileId: string, annotationId: string, reply: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    const path: string = '/' + fileId + '/annotations/' + annotationId + '/replies'
    return this.request<AnnotationReplyDTO>(path, http.RequestMethod.POST, reply, undefined, undefined, false, 60000)
  }

  // #14 PUT /{fileId}/annotations/{id}/replies/{replyId}
  async putAnnotationReply(fileId: string, annotationId: string, replyId: string, reply: AnnotationReplyDTO): Promise<AnnotationReplyDTO> {
    const path: string = '/' + fileId + '/annotations/' + annotationId + '/replies/' + replyId
    return this.request<AnnotationReplyDTO>(path, http.RequestMethod.PUT, reply, undefined, undefined, false, 60000)
  }

  // #15 DELETE /{fileId}/annotations/{id}/replies/{replyId}
  async deleteAnnotationReply(fileId: string, annotationId: string, replyId: string): Promise<void> {
    const path: string = '/' + fileId + '/annotations/' + annotationId + '/replies/' + replyId
    return this.request<void>(path, http.RequestMethod.DELETE, undefined, undefined, undefined, false, 60000)
  }

  // #16 PUT /{fileId}/annotation-replies/sync
  async syncAnnotationReplies(fileId: string, replies: AnnotationReplyDTO[]): Promise<AnnotationReplyDTO[]> {
    const path: string = '/' + fileId + '/annotation-replies/sync'
    return this.request<AnnotationReplyDTO[]>(path, http.RequestMethod.PUT, replies, undefined, undefined, false, 60000)
  }

  // #17 GET /{fileId}/export
  async exportWithAnnotations(fileId: string): Promise<ArrayBuffer> {
    const path: string = '/' + fileId + '/export'
    return this.request<ArrayBuffer>(path, http.RequestMethod.GET, undefined, undefined, undefined, true, 600000)
  }

  // ============================================================
  // #18 导出 PDF
  // ============================================================

  // #18 POST /{fileId}/export-pdf
  async exportPdf(fileId: string, request?: PdfExportRequest): Promise<ArrayBuffer> {
    const path: string = '/' + fileId + '/export-pdf'
    if (request) {
      return this.request<ArrayBuffer>(path, http.RequestMethod.POST, request, undefined, undefined, true, 300000)
    } else {
      return this.request<ArrayBuffer>(path, http.RequestMethod.POST, undefined, undefined, undefined, true, 300000)
    }
  }

  // ============================================================
  // #19 ~ #20 合并
  // ============================================================

  // #19 POST /merge
  async mergeOfd(fileUris: string[], fileNames: string[]): Promise<OfdDocumentDTO> {
    if (fileUris.length < 2) {
      throw new Error('至少选择 2 个 OFD 文件')
    }
    const result: OfdDocumentDTO = await this.requestMultipleFiles<OfdDocumentDTO>(
      '/merge', fileUris, fileNames, 'application/ofd', false, 300000)
    if (typeof result.fileId !== 'string' || result.fileId.length === 0) {
      throw new Error('OFD 合并响应缺少 fileId')
    }
    return result
  }

  // #20 POST /merge-pdf
  async mergePdf(fileUris: string[], fileNames: string[]): Promise<ArrayBuffer> {
    if (fileUris.length < 2) {
      throw new Error('至少选择 2 个 PDF 文件')
    }
    return this.requestMultipleFiles<ArrayBuffer>(
      '/merge-pdf', fileUris, fileNames, 'application/pdf', true, 600000)
  }

  private async requestMultipleFiles<T>(
    path: string,
    fileUris: string[],
    fileNames: string[],
    contentType: string,
    binaryResponse: boolean,
    timeout: number
  ): Promise<T> {
    const client: http.HttpRequest = http.createHttp()
    try {
      const boundary: string = '----HarmonyBoundary' + Date.now().toString(16)
      const CRLF: string = '\r\n'
      const encoder: util.TextEncoder = new util.TextEncoder()
      const parts: Uint8Array[] = []
      for (let i: number = 0; i < fileUris.length; i++) {
        const fileData: ArrayBuffer = await readFileToArrayBuffer(fileUris[i])
        const fallbackExtension: string = contentType === 'application/pdf' ? '.pdf' : '.ofd'
        const fileName: string = fileNames[i] || 'doc' + (i + 1) + fallbackExtension
        const fileHeader: string =
          '--' + boundary + CRLF +
            'Content-Disposition: form-data; name="files"; filename="' + fileName + '"' + CRLF +
            'Content-Type: ' + contentType + CRLF +
            CRLF
        parts.push(encoder.encode(fileHeader))
        parts.push(new Uint8Array(fileData))
        parts.push(encoder.encode(CRLF))
      }
      parts.push(encoder.encode('--' + boundary + '--' + CRLF))

      let totalLength: number = 0
      for (const part of parts) {
        totalLength += part.length
      }
      const body: Uint8Array = new Uint8Array(totalLength)
      let offset: number = 0
      for (const part of parts) {
        body.set(part, offset)
        offset += part.length
      }

      const url: string = this.baseUrl + path
      console.info('[OfdApi] merge upload count: ' + String(fileUris.length) + ', path: ' + path)
      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'multipart/form-data; boundary=' + boundary },
        extraData: body.buffer as ArrayBuffer,
        expectDataType: binaryResponse ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.OBJECT,
        connectTimeout: 60000,
        readTimeout: timeout,
      })
      if (response.responseCode < 200 || response.responseCode >= 300) {
        const errorDetail: string = typeof response.result === 'string'
          ? response.result
          : JSON.stringify(response.result)
        console.error('[OfdApi] merge failed HTTP ' + String(response.responseCode) + ': ' + errorDetail)
        throw new Error('HTTP ' + response.responseCode + (errorDetail ? ': ' + errorDetail : ''))
      }
      if (!binaryResponse) {
        if (typeof response.result === 'string') {
          return JSON.parse(response.result) as T
        }
        if (response.result instanceof ArrayBuffer) {
          const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
          const jsonText: string = decoder.decode(new Uint8Array(response.result))
          return JSON.parse(jsonText) as T
        }
      }
      return response.result as T
    } finally {
      client.destroy()
    }
  }

  // ============================================================
  // #21 ~ #23 拆分
  // ============================================================

  // #21 POST /split-ofd
  async splitOfd(fileId: string, splitAfterPage: number, title?: string): Promise<ArrayBuffer> {
    const body: SplitOfdRequest = {
      fileId: fileId,
      splitAfterPage: splitAfterPage,
      title: title
    }
    return this.request<ArrayBuffer>('/split-ofd', http.RequestMethod.POST, body, undefined, undefined, true, 300000)
  }

  // #22 POST /split-pdf
  async splitPdf(fileUri: string, fileName: string, splitAfterPage: number): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {
      "splitAfterPage": splitAfterPage
    }
    return this.request<ArrayBuffer>('/split-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000, fields)
  }

  // #23 POST /pdf-page-count
  async getPdfPageCount(fileUri: string, fileName: string): Promise<number> {
    const result: PdfPageCountResponse = await this.request<PdfPageCountResponse>(
      '/pdf-page-count',
      http.RequestMethod.POST,
      undefined,
      fileUri,
      fileName,
      false,
      120000
    )
    return result.pageCount
  }

  // ============================================================
  // #24 ~ #31 格式转换
  // ============================================================

  // #24 POST /to-pdf
  async toPdf(fileUri: string, fileName: string, outlines?: OutlineItem[]): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {}
    if (outlines) {
      fields['outlines'] = JSON.stringify(outlines)
    }
    return this.request<ArrayBuffer>('/to-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000, fields)
  }

  // #25 POST /from-pdf
  async fromPdf(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/from-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000)
  }

  // #26 POST /ofd-to-word
  async ofdToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/ofd-to-word', http.RequestMethod.POST, undefined, fileUri, fileName, true, 900000)
  }

  // #27 POST /pdf-to-word
  async pdfToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/pdf-to-word', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000)
  }

  // #28 POST /ofd-to-ppt
  async ofdToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/ofd-to-ppt', http.RequestMethod.POST, undefined, fileUri, fileName, true, 900000)
  }

  // #29 POST /pdf-to-ppt
  async pdfToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/pdf-to-ppt', http.RequestMethod.POST, undefined, fileUri, fileName, true, 900000)
  }

  // #30 POST /ofd-to-html
  async ofdToHtml(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/ofd-to-html', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000)
  }

  // #31 POST /ofd-to-text
  async ofdToText(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/ofd-to-text', http.RequestMethod.POST, undefined, fileUri, fileName, true, 600000)
  }

  // ============================================================
  // #32 ~ #33 签章
  // ============================================================

  // #32 POST /verify-signature
  async verifySignature(fileUri: string, fileName: string): Promise<SignatureVerifyResult> {
    return this.request<SignatureVerifyResult>('/verify-signature', http.RequestMethod.POST, undefined, fileUri, fileName, false, 120000)
  }

  // #33 POST /sign-gm
  async signGm(params: SignGmParams): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {}
    if (params.name) fields['name'] = params.name
    if (params.page !== undefined) fields['page'] = params.page
    if (params.x !== undefined) fields['x'] = params.x
    if (params.y !== undefined) fields['y'] = params.y
    if (params.width !== undefined) fields['width'] = params.width
    if (params.height !== undefined) fields['height'] = params.height

    if (params.sealImageUri) {
      const client: http.HttpRequest = http.createHttp()
      try {
        const url: string = this.baseUrl + '/sign-gm'
        const fileData: ArrayBuffer = await readFileToArrayBuffer(params.fileUri)
        const sealData: ArrayBuffer = await readFileToArrayBuffer(params.sealImageUri)
        const boundary: string = '----HarmonyBoundary' + Date.now().toString(16)
        const CRLF: string = '\r\n'
        const encoder: util.TextEncoder = new util.TextEncoder()

        const parts: Uint8Array[] = []

        parts.push(encoder.encode(
          '--' + boundary + CRLF +
            'Content-Disposition: form-data; name="file"; filename="' + (params.fileName || 'doc.ofd') + '"' + CRLF +
            'Content-Type: application/octet-stream' + CRLF +
            CRLF
        ))
        parts.push(new Uint8Array(fileData))
        parts.push(encoder.encode(CRLF))

        parts.push(encoder.encode(
          '--' + boundary + CRLF +
            'Content-Disposition: form-data; name="sealImage"; filename="seal.png"' + CRLF +
            'Content-Type: image/png' + CRLF +
            CRLF
        ))
        parts.push(new Uint8Array(sealData))
        parts.push(encoder.encode(CRLF))

        const fieldKeys: string[] = Object.keys(fields)
        for (const key of fieldKeys) {
          const value: string = String(fields[key])
          parts.push(encoder.encode(
            '--' + boundary + CRLF +
              'Content-Disposition: form-data; name="' + key + '"' + CRLF +
              CRLF +
              value + CRLF
          ))
        }

        parts.push(encoder.encode('--' + boundary + '--' + CRLF))

        let totalLength: number = 0
        for (const part of parts) {
          totalLength += part.length
        }
        const body: Uint8Array = new Uint8Array(totalLength)
        let offset: number = 0
        for (const part of parts) {
          body.set(part, offset)
          offset += part.length
        }

        const response: http.HttpResponse = await client.request(url, {
          method: http.RequestMethod.POST,
          header: { 'Content-Type': 'multipart/form-data; boundary=' + boundary },
          extraData: body.buffer as ArrayBuffer,
          expectDataType: http.HttpDataType.ARRAY_BUFFER,
          connectTimeout: 60000,
          readTimeout: 180000,
        })
        if (response.responseCode !== 200) {
          throw new Error('HTTP ' + response.responseCode)
        }
        return response.result as ArrayBuffer
      } finally {
        client.destroy()
      }
    }

    return this.request<ArrayBuffer>('/sign-gm', http.RequestMethod.POST, undefined, params.fileUri, params.fileName, true, 180000, fields)
  }

  // ============================================================
  // #34 水印
  // ============================================================

  // #34 POST /watermark-ofd
  async watermarkOfd(params: WatermarkParams): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {
      "text": params.text
    }
    if (params.fontSize !== undefined) fields['fontSize'] = params.fontSize
    if (params.color) fields['color'] = params.color
    if (params.opacity !== undefined) fields['opacity'] = params.opacity
    if (params.angle !== undefined) fields['angle'] = params.angle
    if (params.bold !== undefined) fields['bold'] = params.bold ? 1 : 0

    return this.request<ArrayBuffer>('/watermark-ofd', http.RequestMethod.POST, undefined, params.fileUri, params.fileName, true, 300000, fields)
  }

  // ============================================================
  // #35 ~ #36 提取
  // ============================================================

  // #35 POST /extract-ofd
  async extractOfd(fileUri: string, fileName: string, pages: number[]): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {
      "pages": pages.join(',')
    }
    return this.request<ArrayBuffer>('/extract-ofd', http.RequestMethod.POST, undefined, fileUri, fileName, true, 300000, fields)
  }

  // #36 POST /extract-pdf
  async extractPdf(fileUri: string, fileName: string, pages: number[]): Promise<ArrayBuffer> {
    const fields: Record<string, string | number> = {
      "pages": pages.join(',')
    }
    return this.request<ArrayBuffer>('/extract-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, true, 300000, fields)
  }
}

// ============================================================
// 导出类型
// ============================================================

export interface ElementSyncItem {
  pageIndex: number
  id: string
  xmlObjId: string
}

export interface SaveResult {
  arrayBuffer: ArrayBuffer
  syncHeaders: ElementSyncItem[]
}

export interface SignGmParams {
  fileUri: string
  fileName?: string
  sealImageUri?: string
  name?: string
  page?: number
  x?: number
  y?: number
  width?: number
  height?: number
}

export interface WatermarkParams {
  fileUri: string
  fileName?: string
  text: string
  fontSize?: number
  color?: string
  opacity?: number
  angle?: number
  bold?: boolean
}
