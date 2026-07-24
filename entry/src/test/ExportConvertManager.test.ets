import { describe, expect, it } from '@ohos/hypium'
import { ExportConvertManager } from '../main/ets/business/ExportConvertManager'
import {
  ConvertibleDocumentFormat,
  ExportConvertRequest,
  ExportConvertResult
} from '../main/ets/model/ExportConvertTypes'
import { MemoryExportConvertApi } from './MemoryExportConvertApi'
import { ExportManager } from '../main/ets/business/ExportManager'
import { OfdApi } from '../main/ets/api/OfdApi'

class AnnotationExportOfdApi extends OfdApi {
  async exportWithAnnotations(fileId: string): Promise<ArrayBuffer> {
    return new ArrayBuffer(16)
  }
}

class ConversionCase {
  source: ConvertibleDocumentFormat
  target: ConvertibleDocumentFormat
  expectedMethod: string

  constructor(source: ConvertibleDocumentFormat, target: ConvertibleDocumentFormat, expectedMethod: string) {
    this.source = source
    this.target = target
    this.expectedMethod = expectedMethod
  }
}

export default function exportConvertManagerTest() {
  describe('ExportConvertManager', () => {
    it('routesAllEightSupportedConversions', 0, async () => {
      const api: MemoryExportConvertApi = new MemoryExportConvertApi()
      const manager: ExportConvertManager = new ExportConvertManager(api)
      const cases: ConversionCase[] = [
        new ConversionCase('OFD', 'PDF', 'toPdf'),
        new ConversionCase('OFD', 'WORD', 'ofdToWord'),
        new ConversionCase('OFD', 'PPT', 'ofdToPpt'),
        new ConversionCase('OFD', 'HTML', 'ofdToHtml'),
        new ConversionCase('OFD', 'TEXT', 'ofdToText'),
        new ConversionCase('PDF', 'OFD', 'fromPdf'),
        new ConversionCase('PDF', 'WORD', 'pdfToWord'),
        new ConversionCase('PDF', 'PPT', 'pdfToPpt')
      ]
      for (let index: number = 0; index < cases.length; index++) {
        const item: ConversionCase = cases[index]
        await manager.convert(new ExportConvertRequest('file://input', 'document.ofd', item.source, item.target))
        expect(api.lastMethod).assertEqual(item.expectedMethod)
      }
    })

    it('createsOutputNameAndMimeType', 0, async () => {
      const manager: ExportConvertManager = new ExportConvertManager(new MemoryExportConvertApi())
      const result: ExportConvertResult = await manager.convert(
        new ExportConvertRequest('file://input', 'report.v2.ofd', 'OFD', 'WORD'))
      expect(result.fileName).assertEqual('report.v2.docx')
      expect(result.mimeType).assertEqual(
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document')
      expect(result.data.byteLength).assertEqual(8)
    })

    it('rejectsUnsupportedConversion', 0, async () => {
      const manager: ExportConvertManager = new ExportConvertManager(new MemoryExportConvertApi())
      let rejected: boolean = false
      try {
        await manager.convert(new ExportConvertRequest('file://input', 'input.docx', 'WORD', 'PDF'))
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })

    it('rejectsMissingFileInformation', 0, async () => {
      const manager: ExportConvertManager = new ExportConvertManager(new MemoryExportConvertApi())
      let rejected: boolean = false
      try {
        await manager.convert(new ExportConvertRequest('', '', 'OFD', 'PDF'))
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })

    it('exportsOfdWithAnnotations', 0, async () => {
      const manager: ExportManager = new ExportManager(new AnnotationExportOfdApi())
      const data: ArrayBuffer = await manager.exportWithAnnotations('test-file')
      expect(data.byteLength).assertEqual(16)
    })
  })
}
