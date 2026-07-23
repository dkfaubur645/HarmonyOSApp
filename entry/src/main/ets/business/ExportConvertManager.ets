import {
  ConvertibleDocumentFormat,
  ExportConvertApi,
  ExportConvertOptions,
  ExportConvertRequest,
  ExportConvertResult
} from '../model/ExportConvertTypes'

/** C 的格式转换业务入口，网络请求由 A 的 OfdApi 实现。 */
export class ExportConvertManager {
  private readonly api: ExportConvertApi

  constructor(api: ExportConvertApi) {
    this.api = api
  }

  async convert(request: ExportConvertRequest): Promise<ExportConvertResult> {
    this.validateRequest(request)
    const data: ArrayBuffer = await this.execute(request)
    if (data.byteLength === 0) {
      throw new Error('格式转换返回了空文件')
    }
    return new ExportConvertResult(
      data,
      this.outputFileName(request.fileName, request.targetFormat),
      ExportConvertOptions.mimeType(request.targetFormat),
      request.targetFormat)
  }

  supports(source: ConvertibleDocumentFormat, target: ConvertibleDocumentFormat): boolean {
    if (source === 'OFD') {
      return target === 'PDF' || target === 'WORD' || target === 'PPT' ||
        target === 'HTML' || target === 'TEXT'
    }
    if (source === 'PDF') {
      return target === 'OFD' || target === 'WORD' || target === 'PPT'
    }
    return false
  }

  private async execute(request: ExportConvertRequest): Promise<ArrayBuffer> {
    if (request.sourceFormat === 'OFD') {
      switch (request.targetFormat) {
        case 'PDF': return this.api.toPdf(request.fileUri, request.fileName)
        case 'WORD': return this.api.ofdToWord(request.fileUri, request.fileName)
        case 'PPT': return this.api.ofdToPpt(request.fileUri, request.fileName)
        case 'HTML': return this.api.ofdToHtml(request.fileUri, request.fileName)
        case 'TEXT': return this.api.ofdToText(request.fileUri, request.fileName)
        default: break
      }
    }
    if (request.sourceFormat === 'PDF') {
      switch (request.targetFormat) {
        case 'OFD': return this.api.fromPdf(request.fileUri, request.fileName)
        case 'WORD': return this.api.pdfToWord(request.fileUri, request.fileName)
        case 'PPT': return this.api.pdfToPpt(request.fileUri, request.fileName)
        default: break
      }
    }
    throw new Error('暂不支持 ' + request.sourceFormat + ' 转换为 ' + request.targetFormat)
  }

  private validateRequest(request: ExportConvertRequest): void {
    if (request.fileUri.trim().length === 0) {
      throw new Error('fileUri 不能为空')
    }
    if (request.fileName.trim().length === 0) {
      throw new Error('fileName 不能为空')
    }
    if (!this.supports(request.sourceFormat, request.targetFormat)) {
      throw new Error('暂不支持 ' + request.sourceFormat + ' 转换为 ' + request.targetFormat)
    }
  }

  private outputFileName(sourceFileName: string, target: ConvertibleDocumentFormat): string {
    const separatorIndex: number = Math.max(sourceFileName.lastIndexOf('/'), sourceFileName.lastIndexOf('\\'))
    const simpleName: string = separatorIndex >= 0 ? sourceFileName.substring(separatorIndex + 1) : sourceFileName
    const dotIndex: number = simpleName.lastIndexOf('.')
    const baseName: string = dotIndex > 0 ? simpleName.substring(0, dotIndex) : simpleName
    return baseName + ExportConvertOptions.extension(target)
  }
}
