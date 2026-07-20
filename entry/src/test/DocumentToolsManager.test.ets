import { describe, expect, it } from '@ohos/hypium'
import { DocumentToolsManager } from '../main/ets/business/DocumentToolsManager'
import { DocumentBinaryResult, DocumentFileInput } from '../main/ets/model/DocumentToolTypes'
import { MemoryDocumentToolsApi } from './MemoryDocumentToolsApi'

function input(name: string): DocumentFileInput {
  return new DocumentFileInput('file://' + name, name)
}

export default function documentToolsManagerTest() {
  describe('DocumentToolsManager', () => {
    it('mergesOfdAndPdfFiles', 0, async () => {
      const api: MemoryDocumentToolsApi = new MemoryDocumentToolsApi()
      const manager: DocumentToolsManager = new DocumentToolsManager(api)
      const files: DocumentFileInput[] = [input('one.ofd'), input('two.ofd')]
      expect((await manager.mergeOfd(files)).pageCount).assertEqual(4)
      const result: DocumentBinaryResult = await manager.mergePdf(files)
      expect(result.fileName).assertEqual('merged.pdf')
      expect(api.lastMethod).assertEqual('mergePdf')
    })

    it('splitsOfdAndPdf', 0, async () => {
      const api: MemoryDocumentToolsApi = new MemoryDocumentToolsApi()
      const manager: DocumentToolsManager = new DocumentToolsManager(api)
      expect((await manager.splitOfd('file-id', 2, 5)).mimeType).assertEqual('application/zip')
      expect((await manager.splitPdf(input('input.pdf'), 3, 6)).data.byteLength).assertEqual(8)
      expect(api.lastMethod).assertEqual('splitPdf')
    })

    it('getsPdfAndOfdPageCounts', 0, async () => {
      const manager: DocumentToolsManager = new DocumentToolsManager(new MemoryDocumentToolsApi())
      expect(await manager.getPdfPageCount(input('input.pdf'))).assertEqual(6)
      expect(manager.getOfdPageCount({ fileId: 'ofd', pageCount: 3, pages: [] })).assertEqual(3)
    })

    it('normalizesExtractedPages', 0, async () => {
      const api: MemoryDocumentToolsApi = new MemoryDocumentToolsApi()
      const manager: DocumentToolsManager = new DocumentToolsManager(api)
      const result: DocumentBinaryResult = await manager.extractPdf(input('report.pdf'), [3, 1, 3, 2], 5)
      expect(api.lastPages.join(',')).assertEqual('1,2,3')
      expect(result.fileName).assertEqual('report-pages.pdf')
    })

    it('rejectsInvalidMergeAndSplit', 0, async () => {
      const manager: DocumentToolsManager = new DocumentToolsManager(new MemoryDocumentToolsApi())
      let mergeRejected: boolean = false
      let splitRejected: boolean = false
      try {
        await manager.mergePdf([input('only.pdf')])
      } catch (error) {
        mergeRejected = true
      }
      try {
        await manager.splitPdf(input('input.pdf'), 5, 5)
      } catch (error) {
        splitRejected = true
      }
      expect(mergeRejected).assertTrue()
      expect(splitRejected).assertTrue()
    })

    it('rejectsOutOfRangeExtractPages', 0, async () => {
      const manager: DocumentToolsManager = new DocumentToolsManager(new MemoryDocumentToolsApi())
      let rejected: boolean = false
      try {
        await manager.extractPdf(input('input.pdf'), [0, 6], 5)
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })
  })
}
