import { SignatureVerifyResult } from '../model/OfdTypes'
import {
  OfdWatermarkRequest,
  ProtectedDocumentInput,
  ProtectedDocumentResult,
  SignGmRequest,
  SignWatermarkApi
} from '../model/SignWatermarkTypes'

/** 验签、国密签章和 OFD 水印业务层，网络实现由OfdApi 提供。 */
export class SignWatermarkManager {
  private readonly api: SignWatermarkApi

  constructor(api: SignWatermarkApi) {
    this.api = api
  }

  async verify(input: ProtectedDocumentInput): Promise<SignatureVerifyResult> {
    this.validateInput(input)
    const result: SignatureVerifyResult = await this.api.verifySignature(input.fileUri, input.fileName)
    if (!Number.isInteger(result.count) || result.count < 0) {
      throw new Error('验签接口返回了无效的签名数量')
    }
    if (result.signatures === undefined) {
      throw new Error('验签接口缺少签名详情')
    }
    return result
  }

  async sign(request: SignGmRequest): Promise<ProtectedDocumentResult> {
    this.validateSignRequest(request)
    const data: ArrayBuffer = await this.api.signGm(request)
    return this.createResult(data, this.baseName(request.fileName || 'signed') + '-signed.ofd')
  }

  async addWatermark(request: OfdWatermarkRequest): Promise<ProtectedDocumentResult> {
    this.validateWatermarkRequest(request)
    const data: ArrayBuffer = await this.api.watermarkOfd(request)
    return this.createResult(data, this.baseName(request.fileName || 'watermarked') + '-watermarked.ofd')
  }

  private validateSignRequest(request: SignGmRequest): void {
    this.validateText(request.fileUri, 'fileUri')
    this.validateText(request.fileName, 'fileName')
    this.validateText(request.sealImageUri, 'sealImageUri')
    if (request.page !== undefined && (!Number.isInteger(request.page) || request.page < 1)) {
      throw new Error('签章页码必须是从 1 开始的整数')
    }
    this.validateOptionalNonNegative(request.x, 'x')
    this.validateOptionalNonNegative(request.y, 'y')
    this.validateOptionalPositive(request.width, 'width')
    this.validateOptionalPositive(request.height, 'height')
  }

  private validateWatermarkRequest(request: OfdWatermarkRequest): void {
    this.validateText(request.fileUri, 'fileUri')
    this.validateText(request.fileName, 'fileName')
    this.validateText(request.text, '水印文字')
    this.validateOptionalPositive(request.fontSize, 'fontSize')
    if (request.color !== undefined && !/^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(request.color)) {
      throw new Error('水印颜色必须是 #RRGGBB 或 #AARRGGBB 格式')
    }
    if (request.opacity !== undefined &&
      (!Number.isFinite(request.opacity) || request.opacity < 0 || request.opacity > 1)) {
      throw new Error('水印透明度必须在 0 到 1 之间')
    }
    if (request.angle !== undefined && !Number.isFinite(request.angle)) {
      throw new Error('水印角度必须是有限数字')
    }
  }

  private validateInput(input: ProtectedDocumentInput): void {
    this.validateText(input.fileUri, 'fileUri')
    this.validateText(input.fileName, 'fileName')
  }

  private validateOptionalNonNegative(value: number | undefined, name: string): void {
    if (value !== undefined && (!Number.isFinite(value) || value < 0)) {
      throw new Error(name + ' 不能小于 0')
    }
  }

  private validateOptionalPositive(value: number | undefined, name: string): void {
    if (value !== undefined && (!Number.isFinite(value) || value <= 0)) {
      throw new Error(name + ' 必须大于 0')
    }
  }

  private validateText(value: string | undefined, name: string): void {
    if (value === undefined || value.trim().length === 0) {
      throw new Error(name + ' 不能为空')
    }
  }

  private createResult(data: ArrayBuffer, fileName: string): ProtectedDocumentResult {
    if (data.byteLength === 0) {
      throw new Error('保护文档接口返回了空文件')
    }
    return new ProtectedDocumentResult(data, fileName)
  }

  private baseName(fileName: string): string {
    const dotIndex: number = fileName.lastIndexOf('.')
    return dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName
  }
}
