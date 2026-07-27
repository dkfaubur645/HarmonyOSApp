// business/DocumentManager.ets

import { OfdApi } from '../api/OfdApi'
import { AppState } from '../store/AppState'
import { OfdDocumentDTO, PageDTO, OutlineItem } from '../model/OfdTypes'
import { readFileToArrayBuffer } from '../utils/FileUtil'
import util from '@ohos.util'

export class DocumentManager {
  private api: OfdApi
  private state: AppState

  constructor() {
    this.api = new OfdApi()
    this.state = AppState.getInstance()
  }

  // ============================================================
  // 打开文档
  // ============================================================

  /**
   * 打开 OFD 文档
   */
  async openOfd(fileUri: string, fileName: string): Promise<void> {
    this.state.setLoading(true)
    this.state.clearError()
    try {
      let doc: OfdDocumentDTO = await this.api.parseOfd(fileUri, fileName)

      // ✅ 如果后端返回的是字符串，解析为对象
      if (typeof doc === 'string') {
        doc = JSON.parse(doc) as OfdDocumentDTO
        console.info('[DocumentManager] doc 已从字符串解析为对象')
      }

      // ✅ 防御性检查：确保 pages 存在
      if (!doc.pages || !Array.isArray(doc.pages)) {
        console.error('[DocumentManager] 无效的文档数据，pages 缺失')
        throw new Error('解析结果无效：缺少页面数据')
      }

      this.state.setDocument(doc)
      this.state.documentType = 'OFD'
      this.state.sourceFileUri = fileUri
      this.state.pdfBase64 = ''
      this.state.annotations = {}
      console.info('[DocumentManager] OFD 打开成功: ' + this.state.title + ', 页数: ' + this.state.pages.length)
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : '打开 OFD 失败'
      this.state.setError(msg)
      throw new Error(msg)
    } finally {
      this.state.setLoading(false)
    }
  }

  /**
   * 打开 PDF 文档
   */
  async openPdf(fileUri: string, fileName: string): Promise<void> {
    this.state.setLoading(true)
    this.state.clearError()
    try {
      const pdfData: ArrayBuffer = await readFileToArrayBuffer(fileUri)
      const base64Helper: util.Base64Helper = new util.Base64Helper()
      const pdfBase64: string = base64Helper.encodeToStringSync(new Uint8Array(pdfData))
      let doc: OfdDocumentDTO = await this.api.parsePdf(fileUri, fileName)

      // ✅ 如果后端返回的是字符串，解析为对象
      if (typeof doc === 'string') {
        doc = JSON.parse(doc) as OfdDocumentDTO
        console.info('[DocumentManager] doc 已从字符串解析为对象')
      }

      // ✅ 防御性检查：确保 pages 存在
      if (!doc.pages || !Array.isArray(doc.pages)) {
        console.error('[DocumentManager] 无效的文档数据，pages 缺失')
        throw new Error('解析结果无效：缺少页面数据')
      }

      this.state.setDocument(doc)
      this.state.documentType = 'PDF'
      this.state.sourceFileUri = fileUri
      this.state.pdfBase64 = pdfBase64
      this.state.annotations = {}
      console.info('[DocumentManager] PDF 打开成功: ' + this.state.title + ', 页数: ' + this.state.pages.length)
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : '打开 PDF 失败'
      this.state.setError(msg)
      throw new Error(msg)
    } finally {
      this.state.setLoading(false)
    }
  }

  // ============================================================
  // 页面操作
  // ============================================================

  getCurrentPage(): PageDTO | undefined {
    return this.state.getCurrentPage()
  }

  getPages(): PageDTO[] {
    return this.state.pages
  }

  getPageCount(): number {
    return this.state.getPageCount()
  }

  goToPage(index: number): void {
    this.state.goToPage(index)
  }

  getCurrentPageIndex(): number {
    return this.state.currentPageIndex
  }

  // ============================================================
  // 文档信息
  // ============================================================

  getFileId(): string {
    return this.state.fileId
  }

  getTitle(): string {
    return this.state.title
  }

  getOutlines(): OutlineItem[] {
    return this.state.outlines
  }

  // ============================================================
  // 状态查询
  // ============================================================

  isLoading(): boolean {
    return this.state.isLoading
  }

  getErrorMessage(): string {
    return this.state.errorMessage
  }

  // ============================================================
  // 重置
  // ============================================================

  reset(): void {
    this.state.resetDocument()
  }

}
