// business/DocumentManager.ets

import { OfdApi, SaveResult } from '../api/OfdApi'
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

      // 默认使用服务器生成的 PDF 作为高保真阅读/批注背景。
      // 失败时保留 /parse 结果，编辑器会自动回退到 PageCanvas。
      try {
        await this.prepareHighFidelityPreview()
        console.info('[DocumentManager] OFD 高保真背景准备完成')
      } catch (previewError) {
        console.warn('[DocumentManager] OFD 高保真背景生成失败，回退 Canvas: ' +
          String(previewError))
        this.state.clearError()
      }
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
  // 保存文档（调用 /save API，持久化元素编辑）
  // ============================================================

  /**
   * 调用后端 /save 接口，将当前 AppState 中的元素编辑（TEXT/IMAGE/PATH 等）
   * 提交到服务器持久化，并同步元素的 xmlObjId。
   *
   * @returns 保存后的 OFD 二进制数据（ArrayBuffer）
   */
  async saveDocument(): Promise<ArrayBuffer> {
    if (this.state.fileId.trim().length === 0) {
      throw new Error('缺少文档 fileId，无法保存')
    }

    // 从当前状态构建文档 DTO（已过滤 pageBackgroundBase64 等大字段）
    const doc: OfdDocumentDTO = this.state.buildDocument()

    // 统计请求体大小，便于排查 500 问题
    const payloadStr: string = JSON.stringify(doc)
    console.info('[DocumentManager] 开始保存文档编辑，fileId=' + this.state.fileId +
      ', 页数=' + String(doc.pageCount) +
      ', 请求体大小=' + String(payloadStr.length) + ' chars (' +
      String((payloadStr.length / 1024).toFixed(1)) + ' KB)')

    const result: SaveResult = await this.api.save(doc)

    if (result.arrayBuffer.byteLength === 0) {
      throw new Error('服务器返回了空的 OFD 文件')
    }

    // 应用元素同步信息（更新 xmlObjId）
    this.state.applyElementSync(result.syncHeaders)

    // 清除元素的 isDirty/isNew 标记
    this.state.clearElementDirtyFlags()

    console.info('[DocumentManager] 文档编辑保存成功，同步元素数=' +
      String(result.syncHeaders.length))

    return result.arrayBuffer
  }

  // ============================================================
  // 重置
  // ============================================================

  reset(): void {
    this.state.resetDocument()
  }

  /**
   * 按需生成当前 OFD 的高保真 PDF 预览。
   * 结果会缓存在 AppState，重复切换预览时不再请求服务器。
   */
  async prepareHighFidelityPreview(): Promise<string> {
    if (this.state.documentType !== 'OFD') {
      return this.state.pdfBase64
    }
    if (this.state.pdfBase64.length > 0) {
      return this.state.pdfBase64
    }
    if (this.state.sourceFileUri.trim().length === 0) {
      throw new Error('缺少当前 OFD 文件地址，无法生成高保真预览')
    }

    this.state.setLoading(true)
    this.state.clearError()
    try {
      const previewPdf: ArrayBuffer = await this.api.toPdf(
        this.state.sourceFileUri, this.state.title.endsWith('.ofd') ?
          this.state.title : this.state.title + '.ofd')
      if (previewPdf.byteLength === 0) {
        throw new Error('服务器返回了空的 PDF 预览')
      }
      const base64Helper: util.Base64Helper = new util.Base64Helper()
      this.state.pdfBase64 = base64Helper.encodeToStringSync(new Uint8Array(previewPdf))
      return this.state.pdfBase64
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : '生成高保真预览失败'
      this.state.setError(msg)
      throw new Error(msg)
    } finally {
      this.state.setLoading(false)
    }
  }

}
