import { OfdDocumentDTO } from '../model/OfdTypes'
import {
  DocumentBinaryResult,
  DocumentFileInput,
  DocumentToolsApi
} from '../model/DocumentToolTypes'

/** 合并、拆分、页数和页面提取业务层，网络调用由 A 的 OfdApi 提供。 */
export class DocumentToolsManager {
  private readonly api: DocumentToolsApi

  constructor(api: DocumentToolsApi) {
    this.api = api
  }

  async mergeOfd(files: DocumentFileInput[]): Promise<OfdDocumentDTO> {
    this.validateMergeFiles(files)
    return this.api.mergeOfd(this.fileUris(files), this.fileNames(files))
  }

  async mergePdf(files: DocumentFileInput[]): Promise<DocumentBinaryResult> {
    this.validateMergeFiles(files)
    const data: ArrayBuffer = await this.api.mergePdf(this.fileUris(files), this.fileNames(files))
    return this.binaryResult(data, 'merged.pdf', 'application/pdf')
  }

  async splitOfd(fileId: string, splitAfterPage: number,
    pageCount?: number, title?: string): Promise<DocumentBinaryResult> {
    this.validateText(fileId, 'fileId')
    this.validateSplitPage(splitAfterPage, pageCount)
    const data: ArrayBuffer = await this.api.splitOfd(fileId, splitAfterPage, title)
    return this.binaryResult(data, 'ofd-split.zip', 'application/zip')
  }

  async splitPdf(file: DocumentFileInput, splitAfterPage: number,
    pageCount?: number): Promise<DocumentBinaryResult> {
    this.validateFile(file)
    this.validateSplitPage(splitAfterPage, pageCount)
    const data: ArrayBuffer = await this.api.splitPdf(file.fileUri, file.fileName, splitAfterPage)
    return this.binaryResult(data, 'pdf-split.zip', 'application/zip')
  }

  async getPdfPageCount(file: DocumentFileInput): Promise<number> {
    this.validateFile(file)
    const pageCount: number = await this.api.getPdfPageCount(file.fileUri, file.fileName)
    this.validatePageCount(pageCount)
    return pageCount
  }

  getOfdPageCount(document: OfdDocumentDTO): number {
    this.validatePageCount(document.pageCount)
    return document.pageCount
  }

  async extractPdf(file: DocumentFileInput, pages: number[],
    pageCount?: number): Promise<DocumentBinaryResult> {
    this.validateFile(file)
    const normalizedPages: number[] = this.normalizePages(pages, pageCount)
    const data: ArrayBuffer = await this.api.extractPdf(file.fileUri, file.fileName, normalizedPages)
    return this.binaryResult(data, this.baseName(file.fileName) + '-pages.pdf', 'application/pdf')
  }

  private validateMergeFiles(files: DocumentFileInput[]): void {
    if (files.length < 2) {
      throw new Error('合并至少需要两个文件')
    }
    files.forEach((file: DocumentFileInput) => this.validateFile(file))
  }

  private validateFile(file: DocumentFileInput): void {
    this.validateText(file.fileUri, 'fileUri')
    this.validateText(file.fileName, 'fileName')
  }

  private validateSplitPage(splitAfterPage: number, pageCount?: number): void {
    if (!Number.isInteger(splitAfterPage) || splitAfterPage < 1) {
      throw new Error('拆分页码必须是从 1 开始的整数')
    }
    if (pageCount !== undefined) {
      this.validatePageCount(pageCount)
      if (splitAfterPage >= pageCount) {
        throw new Error('拆分页码必须小于文档总页数')
      }
    }
  }

  private validatePageCount(pageCount: number): void {
    if (!Number.isInteger(pageCount) || pageCount < 1) {
      throw new Error('文档页数必须是正整数')
    }
  }

  private normalizePages(pages: number[], pageCount?: number): number[] {
    if (pages.length === 0) {
      throw new Error('至少选择一个需要提取的页面')
    }
    if (pageCount !== undefined) {
      this.validatePageCount(pageCount)
    }
    const result: number[] = []
    pages.forEach((page: number) => {
      if (!Number.isInteger(page) || page < 1) {
        throw new Error('提取页码必须是从 1 开始的整数')
      }
      if (pageCount !== undefined && page > pageCount) {
        throw new Error('提取页码不能超过文档总页数')
      }
      if (result.indexOf(page) < 0) {
        result.push(page)
      }
    })
    result.sort((left: number, right: number) => left - right)
    return result
  }

  private binaryResult(data: ArrayBuffer, fileName: string, mimeType: string): DocumentBinaryResult {
    if (data.byteLength === 0) {
      throw new Error('文档工具接口返回了空文件')
    }
    return new DocumentBinaryResult(data, fileName, mimeType)
  }

  private fileUris(files: DocumentFileInput[]): string[] {
    return files.map((file: DocumentFileInput) => file.fileUri)
  }

  private fileNames(files: DocumentFileInput[]): string[] {
    return files.map((file: DocumentFileInput) => file.fileName)
  }

  private baseName(fileName: string): string {
    const dotIndex: number = fileName.lastIndexOf('.')
    return dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName
  }

  private validateText(value: string, name: string): void {
    if (value.trim().length === 0) {
      throw new Error(name + ' 不能为空')
    }
  }
}
