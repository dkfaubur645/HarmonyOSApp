import { OfdApi, SignGmParams, WatermarkParams } from '../api/OfdApi'
import { DocumentToolsManager } from './DocumentToolsManager'
import { ExportConvertManager } from './ExportConvertManager'
import { SignWatermarkManager } from './SignWatermarkManager'
import { OfdDocumentDTO, SignatureVerifyResult } from '../model/OfdTypes'
import { DocumentBinaryResult, DocumentFileInput, DocumentToolsApi } from '../model/DocumentToolTypes'
import {
  ConvertibleDocumentFormat,
  ExportConvertApi,
  ExportConvertRequest,
  ExportConvertResult
} from '../model/ExportConvertTypes'
import {
  OfdWatermarkRequest,
  ProtectedDocumentInput,
  ProtectedDocumentResult,
  SignGmRequest
} from '../model/SignWatermarkTypes'
import { SignWatermarkApi } from '../model/SignWatermarkTypes'

class OfdExportConvertAdapter implements ExportConvertApi {
  private readonly api: OfdApi

  constructor(api: OfdApi) {
    this.api = api
  }

  toPdf(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.toPdf(fileUri, fileName)
  }

  fromPdf(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.fromPdf(fileUri, fileName)
  }

  ofdToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.ofdToWord(fileUri, fileName)
  }

  pdfToWord(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.pdfToWord(fileUri, fileName)
  }

  ofdToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.ofdToPpt(fileUri, fileName)
  }

  pdfToPpt(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.pdfToPpt(fileUri, fileName)
  }

  ofdToHtml(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.ofdToHtml(fileUri, fileName)
  }

  ofdToText(fileUri: string, fileName: string): Promise<ArrayBuffer> {
    return this.api.ofdToText(fileUri, fileName)
  }
}

class OfdDocumentToolsAdapter implements DocumentToolsApi {
  private readonly api: OfdApi

  constructor(api: OfdApi) {
    this.api = api
  }

  mergeOfd(fileUris: string[], fileNames: string[]): Promise<OfdDocumentDTO> {
    return this.api.mergeOfd(fileUris, fileNames)
  }

  mergePdf(fileUris: string[], fileNames: string[]): Promise<ArrayBuffer> {
    return this.api.mergePdf(fileUris, fileNames)
  }

  splitOfd(fileId: string, splitAfterPage: number, title?: string): Promise<ArrayBuffer> {
    return this.api.splitOfd(fileId, splitAfterPage, title)
  }

  splitPdf(fileUri: string, fileName: string, splitAfterPage: number): Promise<ArrayBuffer> {
    return this.api.splitPdf(fileUri, fileName, splitAfterPage)
  }

  getPdfPageCount(fileUri: string, fileName: string): Promise<number> {
    return this.api.getPdfPageCount(fileUri, fileName)
  }

  extractPdf(fileUri: string, fileName: string, pages: number[]): Promise<ArrayBuffer> {
    return this.api.extractPdf(fileUri, fileName, pages)
  }
}

class OfdSignWatermarkAdapter implements SignWatermarkApi {
  private readonly api: OfdApi

  constructor(api: OfdApi) {
    this.api = api
  }

  verifySignature(fileUri: string, fileName: string): Promise<SignatureVerifyResult> {
    return this.api.verifySignature(fileUri, fileName)
  }

  signGm(request: SignGmRequest): Promise<ArrayBuffer> {
    const params: SignGmParams = {
      fileUri: request.fileUri,
      fileName: request.fileName,
      sealImageUri: request.sealImageUri,
      name: request.name,
      page: request.page,
      x: request.x,
      y: request.y,
      width: request.width,
      height: request.height
    }
    return this.api.signGm(params)
  }

  watermarkOfd(request: OfdWatermarkRequest): Promise<ArrayBuffer> {
    const params: WatermarkParams = {
      fileUri: request.fileUri,
      fileName: request.fileName,
      text: request.text,
      fontSize: request.fontSize,
      color: request.color,
      opacity: request.opacity,
      angle: request.angle,
      bold: request.bold
    }
    return this.api.watermarkOfd(params)
  }
}

/**
 * 导出、转换与安全功能统一入口。
 * 实际网络请求统一使用的 OfdApi。
 */
export class ExportManager {
  private readonly api: OfdApi
  private readonly convertManager: ExportConvertManager
  private readonly documentToolsManager: DocumentToolsManager
  private readonly signWatermarkManager: SignWatermarkManager

  constructor(api: OfdApi) {
    this.api = api
    this.convertManager = new ExportConvertManager(new OfdExportConvertAdapter(api))
    this.documentToolsManager = new DocumentToolsManager(new OfdDocumentToolsAdapter(api))
    this.signWatermarkManager = new SignWatermarkManager(new OfdSignWatermarkAdapter(api))
  }

  convert(request: ExportConvertRequest): Promise<ExportConvertResult> {
    return this.convertManager.convert(request)
  }

  supportsConversion(source: ConvertibleDocumentFormat, target: ConvertibleDocumentFormat): boolean {
    return this.convertManager.supports(source, target)
  }

  async exportWithAnnotations(fileId: string): Promise<ArrayBuffer> {
    if (fileId.trim().length === 0) {
      throw new Error('缺少文档 fileId，无法保存批注')
    }
    const data: ArrayBuffer = await this.api.exportWithAnnotations(fileId)
    if (data.byteLength === 0) {
      throw new Error('服务器返回了空的 OFD 文件')
    }
    return data
  }

  mergeOfd(files: DocumentFileInput[]): Promise<OfdDocumentDTO> {
    return this.documentToolsManager.mergeOfd(files)
  }

  mergePdf(files: DocumentFileInput[]): Promise<DocumentBinaryResult> {
    return this.documentToolsManager.mergePdf(files)
  }

  splitOfd(fileId: string, splitAfterPage: number,
    pageCount?: number, title?: string): Promise<DocumentBinaryResult> {
    return this.documentToolsManager.splitOfd(fileId, splitAfterPage, pageCount, title)
  }

  splitPdf(file: DocumentFileInput, splitAfterPage: number,
    pageCount?: number): Promise<DocumentBinaryResult> {
    return this.documentToolsManager.splitPdf(file, splitAfterPage, pageCount)
  }

  getPdfPageCount(file: DocumentFileInput): Promise<number> {
    return this.documentToolsManager.getPdfPageCount(file)
  }

  getOfdPageCount(document: OfdDocumentDTO): number {
    return this.documentToolsManager.getOfdPageCount(document)
  }

  extractPdf(file: DocumentFileInput, pages: number[],
    pageCount?: number): Promise<DocumentBinaryResult> {
    return this.documentToolsManager.extractPdf(file, pages, pageCount)
  }

  verifySignature(input: ProtectedDocumentInput): Promise<SignatureVerifyResult> {
    return this.signWatermarkManager.verify(input)
  }

  sign(request: SignGmRequest): Promise<ProtectedDocumentResult> {
    return this.signWatermarkManager.sign(request)
  }

  addWatermark(request: OfdWatermarkRequest): Promise<ProtectedDocumentResult> {
    return this.signWatermarkManager.addWatermark(request)
  }
}
