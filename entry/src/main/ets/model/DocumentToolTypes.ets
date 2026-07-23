import { OfdDocumentDTO } from './OfdTypes'

export interface DocumentToolsApi {
  mergeOfd(fileUris: string[], fileNames: string[]): Promise<OfdDocumentDTO>
  mergePdf(fileUris: string[], fileNames: string[]): Promise<ArrayBuffer>
  splitOfd(fileId: string, splitAfterPage: number, title?: string): Promise<ArrayBuffer>
  splitPdf(fileUri: string, fileName: string, splitAfterPage: number): Promise<ArrayBuffer>
  getPdfPageCount(fileUri: string, fileName: string): Promise<number>
  extractPdf(fileUri: string, fileName: string, pages: number[]): Promise<ArrayBuffer>
}

export class DocumentFileInput {
  fileUri: string
  fileName: string

  constructor(fileUri: string, fileName: string) {
    this.fileUri = fileUri
    this.fileName = fileName
  }
}

export class DocumentBinaryResult {
  data: ArrayBuffer
  fileName: string
  mimeType: string

  constructor(data: ArrayBuffer, fileName: string, mimeType: string) {
    this.data = data
    this.fileName = fileName
    this.mimeType = mimeType
  }
}
