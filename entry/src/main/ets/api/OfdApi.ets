// api/OfdApi.ets

import http from '@ohos.net.http'
import util from '@ohos.util'
import { readFileToArrayBuffer, buildMultipartBody } from '../utils/FileUtil'
import { OfdDocumentDTO } from '../model/OfdTypes'

const DEFAULT_BASE_URL: string = 'http://82.156.210.167:8080/api/ofd'

// ============================================================
// 接口定义（精确匹配 http.MultiFormData）
// ============================================================

interface MultiFormDataItem {
  name: string
  value: ArrayBuffer
  filename: string
  type: string
  contentType: string
}

// ============================================================
// OfdApi 类
// ============================================================

interface GeneratedObjectLiteralInterface_1 {
  name: string;
  value: ArrayBuffer;
  filename: string;
  type: string;
  contentType: string;
}

interface GeneratedObjectLiteralInterface_2 {
  name: string;
  uri: string;
  fileName: string;
  type: string;
  contentType: string;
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
  // 统一请求方法（严格鸿蒙）
  // ============================================================
  // api/OfdApi.ets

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
  let header: Record<string, string> = {}

  // ---------- 文件上传（手动构造 multipart） ----------
  if (fileUri) {
    console.info('[OfdApi] 文件上传 URI: ' + fileUri)
    console.info('[OfdApi] 文件名: ' + (fileName || 'doc.ofd'))

    // 1. 读取文件为 ArrayBuffer
    const fileData: ArrayBuffer = await readFileToArrayBuffer(fileUri)

    // 2. 手动构造 multipart body
    const multipart = buildMultipartBody(
      fileData,
      fileName || 'doc.ofd',
      'file'
      )

    // 3. 设置 extraData 为 multipart body
    extraData = multipart.body

    // 4. 设置 Content-Type（包含 boundary）
    header = {
      'Content-Type': multipart.contentType
    }
  }

  // ---------- JSON 请求（仅当无文件上传） ----------
  if (body && !fileUri) {
  extraData = typeof body === 'string' ? body : JSON.stringify(body)
  header = { 'Content-Type': 'application/json' }
}

const url: string = this.baseUrl + path
console.info('[OfdApi] ' + method + ' ' + url)
console.info('[OfdApi] 是否有文件: ' + (fileUri ? '是' : '否'))

const timeoutMs: number = timeout || 30000
const isBinary: boolean = isBinaryResponse || false

// ---------- 发送请求 ----------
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
if (response.responseCode !== 200) {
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
  // 核心 API
  // ============================================================

  // #1 GET /health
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

  // #3 POST /parse-pdf
  async parsePdf(fileUri: string, fileName: string): Promise<OfdDocumentDTO> {
    return this.request<OfdDocumentDTO>('/parse-pdf', http.RequestMethod.POST, undefined, fileUri, fileName, false, 300000)
  }

  // #4 POST /save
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

      let syncHeaders: Array<ElementSyncItem> = []
      const header: Record<string, string> = response.header as Record<string, string>
      const syncHeader: string | undefined = header['x-ofd-element-sync'] || header['X-OFD-Element-Sync']
      if (syncHeader) {
        try {
          syncHeaders = JSON.parse(syncHeader) as Array<ElementSyncItem>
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

  // #17 GET /{fileId}/export
  async exportWithAnnotations(fileId: string): Promise<ArrayBuffer> {
    return this.request<ArrayBuffer>('/' + fileId + '/export', http.RequestMethod.GET, undefined, undefined, undefined, true, 600000)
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
  syncHeaders: Array<ElementSyncItem>
}