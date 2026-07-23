export type ConvertibleDocumentFormat = 'OFD' | 'PDF' | 'WORD' | 'PPT' | 'HTML' | 'TEXT'

export interface ExportConvertApi {
  toPdf(fileUri: string, fileName: string): Promise<ArrayBuffer>
  fromPdf(fileUri: string, fileName: string): Promise<ArrayBuffer>
  ofdToWord(fileUri: string, fileName: string): Promise<ArrayBuffer>
  pdfToWord(fileUri: string, fileName: string): Promise<ArrayBuffer>
  ofdToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer>
  pdfToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer>
  ofdToHtml(fileUri: string, fileName: string): Promise<ArrayBuffer>
  ofdToText(fileUri: string, fileName: string): Promise<ArrayBuffer>
}

export class ExportConvertRequest {
  fileUri: string
  fileName: string
  sourceFormat: ConvertibleDocumentFormat
  targetFormat: ConvertibleDocumentFormat

  constructor(fileUri: string, fileName: string, sourceFormat: ConvertibleDocumentFormat,
    targetFormat: ConvertibleDocumentFormat) {
    this.fileUri = fileUri
    this.fileName = fileName
    this.sourceFormat = sourceFormat
    this.targetFormat = targetFormat
  }
}

export class ExportConvertResult {
  data: ArrayBuffer
  fileName: string
  mimeType: string
  format: ConvertibleDocumentFormat

  constructor(data: ArrayBuffer, fileName: string, mimeType: string,
    format: ConvertibleDocumentFormat) {
    this.data = data
    this.fileName = fileName
    this.mimeType = mimeType
    this.format = format
  }
}

export class ExportConvertOptions {
  static extension(format: ConvertibleDocumentFormat): string {
    switch (format) {
      case 'OFD': return '.ofd'
      case 'PDF': return '.pdf'
      case 'WORD': return '.docx'
      case 'PPT': return '.pptx'
      case 'HTML': return '.html'
      case 'TEXT': return '.txt'
      default: return ''
    }
  }

  static mimeType(format: ConvertibleDocumentFormat): string {
    switch (format) {
      case 'OFD': return 'application/ofd'
      case 'PDF': return 'application/pdf'
      case 'WORD': return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
      case 'PPT': return 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
      case 'HTML': return 'text/html'
      case 'TEXT': return 'text/plain'
      default: return 'application/octet-stream'
    }
  }
}
