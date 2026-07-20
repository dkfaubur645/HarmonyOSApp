import { DocumentToolsApi } from '../main/ets/model/DocumentToolTypes'
import { OfdDocumentDTO } from '../main/ets/model/OfdTypes'

export class MemoryDocumentToolsApi implements DocumentToolsApi {
  lastMethod: string = ''
  lastPages: number[] = []

  async mergeOfd(fileUris: string[], fileNames: string[]): Promise<OfdDocumentDTO> {
    this.lastMethod = 'mergeOfd'
    return { fileId: 'merged-ofd', pageCount: 4, pages: [] }
  }

  async mergePdf(fileUris: string[], fileNames: string[]): Promise<ArrayBuffer> {
    return this.result('mergePdf')
  }

  async splitOfd(fileId: string, splitAfterPage: number, title?: string): Promise<ArrayBuffer> {
    return this.result('splitOfd')
  }

  async splitPdf(fileUri: string, fileName: string, splitAfterPage: number): Promise<ArrayBuffer> {
    return this.result('splitPdf')
  }

  async getPdfPageCount(fileUri: string, fileName: string): Promise<number> {
    this.lastMethod = 'getPdfPageCount'
    return 6
  }

  async extractPdf(fileUri: string, fileName: string, pages: number[]): Promise<ArrayBuffer> {
    this.lastPages = pages.slice()
    return this.result('extractPdf')
  }

  private result(method: string): ArrayBuffer {
    this.lastMethod = method
    return new ArrayBuffer(8)
  }
}
