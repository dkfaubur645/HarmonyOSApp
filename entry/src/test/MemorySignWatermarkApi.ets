import { SignatureVerifyResult } from '../main/ets/model/OfdTypes'
import {
  OfdWatermarkRequest,
  SignGmRequest,
  SignWatermarkApi
} from '../main/ets/model/SignWatermarkTypes'

export class MemorySignWatermarkApi implements SignWatermarkApi {
  lastMethod: string = ''

  async verifySignature(fileUri: string, fileName: string): Promise<SignatureVerifyResult> {
    this.lastMethod = 'verifySignature'
    return {
      signed: true,
      count: 1,
      valid: true,
      message: '签名有效',
      signatures: [{ id: 'sign-1', type: 'Seal', valid: true, sealName: '测试印章' }]
    }
  }

  async signGm(params: SignGmRequest): Promise<ArrayBuffer> {
    return this.result('signGm')
  }

  async watermarkOfd(params: OfdWatermarkRequest): Promise<ArrayBuffer> {
    return this.result('watermarkOfd')
  }

  private result(method: string): ArrayBuffer {
    this.lastMethod = method
    return new ArrayBuffer(8)
  }
}
