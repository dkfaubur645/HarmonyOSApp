import { describe, expect, it } from '@ohos/hypium'
import { SignWatermarkManager } from '../main/ets/business/SignWatermarkManager'
import { SignatureVerifyResult } from '../main/ets/model/OfdTypes'
import {
  OfdWatermarkRequest,
  ProtectedDocumentInput,
  ProtectedDocumentResult,
  SignGmRequest
} from '../main/ets/model/SignWatermarkTypes'
import { MemorySignWatermarkApi } from './MemorySignWatermarkApi'

export default function signWatermarkManagerTest() {
  describe('SignWatermarkManager', () => {
    it('verifiesSignature', 0, async () => {
      const manager: SignWatermarkManager = new SignWatermarkManager(new MemorySignWatermarkApi())
      const result: SignatureVerifyResult = await manager.verify(
        new ProtectedDocumentInput('file://signed.ofd', 'signed.ofd'))
      expect(result.signed).assertTrue()
      expect(result.valid).assertTrue()
      expect(result.signatures.length).assertEqual(1)
    })

    it('signsDocument', 0, async () => {
      const api: MemorySignWatermarkApi = new MemorySignWatermarkApi()
      const manager: SignWatermarkManager = new SignWatermarkManager(api)
      const request: SignGmRequest = new SignGmRequest(
        'file://input.ofd', 'input.ofd', 'file://seal.png')
      request.page = 1
      request.x = 10
      request.y = 20
      request.width = 30
      request.height = 30
      const result: ProtectedDocumentResult = await manager.sign(request)
      expect(result.fileName).assertEqual('input-signed.ofd')
      expect(api.lastMethod).assertEqual('signGm')
    })

    it('addsWatermark', 0, async () => {
      const api: MemorySignWatermarkApi = new MemorySignWatermarkApi()
      const manager: SignWatermarkManager = new SignWatermarkManager(api)
      const request: OfdWatermarkRequest = new OfdWatermarkRequest(
        'file://input.ofd', 'input.ofd', '内部资料')
      request.fontSize = 24
      request.color = '#999999'
      request.opacity = 0.3
      request.angle = -30
      const result: ProtectedDocumentResult = await manager.addWatermark(request)
      expect(result.fileName).assertEqual('input-watermarked.ofd')
      expect(api.lastMethod).assertEqual('watermarkOfd')
    })

    it('rejectsInvalidSignPosition', 0, async () => {
      const manager: SignWatermarkManager = new SignWatermarkManager(new MemorySignWatermarkApi())
      const request: SignGmRequest = new SignGmRequest('file://input.ofd', 'input.ofd', 'file://seal.png')
      request.width = 0
      let rejected: boolean = false
      try {
        await manager.sign(request)
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })

    it('rejectsInvalidWatermarkStyle', 0, async () => {
      const manager: SignWatermarkManager = new SignWatermarkManager(new MemorySignWatermarkApi())
      const request: OfdWatermarkRequest = new OfdWatermarkRequest('file://input.ofd', 'input.ofd', '水印')
      request.color = 'gray'
      request.opacity = 2
      let rejected: boolean = false
      try {
        await manager.addWatermark(request)
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })
  })
}
