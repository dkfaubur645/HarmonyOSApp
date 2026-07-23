import { SignatureVerifyResult } from './OfdTypes'

export interface SignWatermarkApi {
  verifySignature(fileUri: string, fileName: string): Promise<SignatureVerifyResult>
  signGm(params: SignGmRequest): Promise<ArrayBuffer>
  watermarkOfd(params: OfdWatermarkRequest): Promise<ArrayBuffer>
}

export class ProtectedDocumentInput {
  fileUri: string
  fileName: string

  constructor(fileUri: string, fileName: string) {
    this.fileUri = fileUri
    this.fileName = fileName
  }
}

export class SignGmRequest {
  fileUri: string
  fileName?: string
  sealImageUri?: string
  name?: string
  page?: number
  x?: number
  y?: number
  width?: number
  height?: number

  constructor(fileUri: string, fileName: string, sealImageUri: string) {
    this.fileUri = fileUri
    this.fileName = fileName
    this.sealImageUri = sealImageUri
  }
}

export class OfdWatermarkRequest {
  fileUri: string
  fileName?: string
  text: string
  fontSize?: number
  color?: string
  opacity?: number
  angle?: number
  bold?: boolean

  constructor(fileUri: string, fileName: string, text: string) {
    this.fileUri = fileUri
    this.fileName = fileName
    this.text = text
  }
}

export class ProtectedDocumentResult {
  data: ArrayBuffer
  fileName: string
  mimeType: string = 'application/ofd'

  constructor(data: ArrayBuffer, fileName: string) {
    this.data = data
    this.fileName = fileName
  }
}
