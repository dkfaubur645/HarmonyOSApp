// api/OfdApi.ets

import http from '@ohos.net.http'
import util from '@ohos.util'
import { readFileToArrayBuffer } from '../utils/FileUtil'

// ============================================================
// 1. 配置
// ============================================================

const DEFAULT_BASE_URL: string = 'http://82.156.210.167:8080/api/ofd'

// ============================================================
// 2. 类型定义（用于 save 响应）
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

export interface OfdDocumentDTO {
  fileId: string
  title?: string
  author?: string
  pageCount: number
  pages: object[]
  outlines?: object[]
}

// ============================================================
// 3. OfdApi 类
// ============================================================

interface GeneratedObjectLiteralInterface_1 {
  name: string;
  data: ArrayBuffer;
  filename: string;
  type: string;
}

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
  // 4. 统一请求方法
  // ============================================================

  private async request<T>(
    path: string,
    method: http.RequestMethod,
    body?: object | string,
    fileUri?: string,
    fileName?: string,
    isBinaryResponse?: boolean,
    timeout?: number
  ): Promise<T> {
    const client: http.HttpRequest = http.createHttp()
    try {
      let extraData: string | ArrayBuffer | undefined = undefined
      let multiFormDataList: Array<Object> | undefined = undefined

      // 文件上传
      if (fileUri) {
        const fileData: ArrayBuffer = await readFileToArrayBuffer(fileUri)
        const formItem: GeneratedObjectLiteralInterface_1 = {
          name: 'file',
          data: fileData,
          filename: fileName || 'doc.ofd',
          type: 'application/octet-stream'
        }
        multiFormDataList = [formItem]
      }

      // JSON 请求
      if (body) {
        extraData = typeof body === 'string' ? body : JSON.stringify(body)
      }

      const url: string = this.baseUrl + path
      console.info('[OfdApi] ' + method + ' ' + url)

      const timeoutMs: number = timeout || 30000
      const isBinary: boolean = isBinaryResponse || false

      const requestOptions: http.HttpRequestOptions = {
        method: method,
        header: {},
        extraData: extraData,
        multiFormDataList: multiFormDataList as Array<http.MultiFormData>,
        expectDataType: isBinary ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.OBJECT,
        connectTimeout: timeoutMs,
        readTimeout: timeoutMs,
      };
      const response: http.HttpResponse = await client.request(url, requestOptions);

      if (response.responseCode !== 200) {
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
  // 5. 核心 API
  // ============================================================

  /**
   * #1 GET /health - 健康检查
   */
  // #1 GET /health - 健康检查
  async health(): Promise<string> {
    const client: http.HttpRequest = http.createHttp()
    const url: string = this.baseUrl + '/health'

    try {
      console.info('[OfdApi] GET ' + url)

      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 10000,
        readTimeout: 10000,
      })

      console.info('[OfdApi] 响应码: ' + response.responseCode)
      console.info('[OfdApi] 响应类型: ' + typeof response.result)
      console.info('[OfdApi] 原始响应: ' + JSON.stringify(response.result))

      if (response.responseCode !== 200) {
        throw new Error('HTTP ' + response.responseCode)
      }

      // 如果 response.result 是字符串，直接返回
      if (typeof response.result === 'string') {
        return response.result as string
      }

      // 如果是 ArrayBuffer，尝试解码为文本
      if (response.result instanceof ArrayBuffer) {
        const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
        const text: string = decoder.decode(new Uint8Array(response.result))
        return text
      }

      // 如果是其他类型，转为字符串
      return JSON.stringify(response.result)
    } finally {
      client.destroy()
    }
  }

  /**
   * #2 POST /parse - 打开 OFD
   */
  async parseOfd(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    return this.request<OfdDocumentDTO>('/parse', http.RequestMethod.POST, undefined, fileUri, fileName, false, 300000)
  }

  /**
   * #3 POST /parse-pdf - 打开 PDF
   */
  async parsePdf(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    return this.request<OfdDocumentDTO>('/parse-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, false, 300000)
  }

  /**
   * #4 POST /save - 保存
   */
  async save(doc: OfdDocumentDTO): Promise<SaveResult> {
    const client: http.HttpRequest = http.createHttp()
    const url: string = this.baseUrl + '/save'

    try {
      console.info('[OfdApi] POST ' + url)

      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify(doc),
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 60000,
        readTimeout: 600000,
      })

      if (response.responseCode !== 200) {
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

      // 解析响应头
      let syncHeaders: ElementSyncItem[] = []
      const header: Record<string, string> = response.header as Record<string, string>
      const syncHeader: string | undefined = header['x-ofd-element-sync'] || header['X-OFD-Element-Sync']
      if (syncHeader) {
        try {
          syncHeaders = JSON.parse(syncHeader) as ElementSyncItem[]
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

  /**
   * #17 GET /{fileId}/export - 导出含批注 OFD
   */
  async exportWithAnnotations(fileId: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/' + fileId + '/export', http.RequestMethod.GET, undefined, undefined, undefined, true, 600000)
  }
}