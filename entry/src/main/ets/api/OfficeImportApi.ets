import http from '@ohos.net.http'
import util from '@ohos.util'
import { buildMultipartBody, readFileToArrayBuffer } from '../utils/FileUtil'

const DEFAULT_BASE_URL: string = 'http://82.156.210.167:8080/api/ofd'

/**
 * Office/WPS 转 OFD 的独立适配器。
 * 该能力不在 A 已封装的 36 个接口中，因此不修改 OfdApi。
 */
export class OfficeImportApi {
  private baseUrl: string

  constructor(baseUrl: string = DEFAULT_BASE_URL) {
    this.baseUrl = this.normalizeBaseUrl(baseUrl)
  }

  setBaseUrl(baseUrl: string): void {
    this.baseUrl = this.normalizeBaseUrl(baseUrl)
  }

  async fromOffice(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    const fileData: ArrayBuffer = await readFileToArrayBuffer(fileUri)
    const multipart = buildMultipartBody(fileData, fileName, 'file')
    const client: http.HttpRequest = http.createHttp()
    try {
      const response: http.HttpResponse = await client.request(this.baseUrl + '/from-office', {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': multipart.contentType },
        extraData: multipart.body,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 60000,
        readTimeout: 900000
      })
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(this.errorMessage(response))
      }
      const result: ArrayBuffer = response.result as ArrayBuffer
      if (result.byteLength === 0) {
        throw new Error('服务器返回了空的 OFD 文件')
      }
      return result
    } finally {
      client.destroy()
    }
  }

  private errorMessage(response: http.HttpResponse): string {
    if (typeof response.result === 'string' && response.result.trim().length > 0) {
      return response.result
    }
    if (response.result instanceof ArrayBuffer && response.result.byteLength > 0) {
      try {
        const decoder: util.TextDecoder = new util.TextDecoder('utf-8')
        const detail: string = decoder.decode(new Uint8Array(response.result)).trim()
        if (detail.length > 0) {
          return detail
        }
      } catch {
        // 二进制错误体无法解码时使用状态码。
      }
    }
    return 'Office 转 OFD 失败：HTTP ' + String(response.responseCode)
  }

  private normalizeBaseUrl(baseUrl: string): string {
    const trimmed: string = baseUrl.trim()
    return trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed
  }
}
