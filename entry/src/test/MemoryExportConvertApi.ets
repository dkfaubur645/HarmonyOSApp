import { ExportConvertApi } from '../main/ets/model/ExportConvertTypes'

export class MemoryExportConvertApi implements ExportConvertApi {
  lastMethod: string = ''

  async toPdf(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('toPdf')
  }

  async fromPdf(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('fromPdf')
  }

  async ofdToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('ofdToWord')
  }

  async pdfToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('pdfToWord')
  }

  async ofdToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('ofdToPpt')
  }

  async pdfToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('pdfToPpt')
  }

  async ofdToHtml(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('ofdToHtml')
  }

  async ofdToText(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.result('ofdToText')
  }

  private result(method: string): ArrayBuffer {
    this.lastMethod = method
    return new ArrayBuffer(8)
  }
}
