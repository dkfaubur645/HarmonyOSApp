import { describe, expect, it } from '@ohos/hypium'
import { OfdApi } from '../main/ets/api/OfdApi'
import { ExportManager } from '../main/ets/business/ExportManager'
import { AnnotationDTO } from '../main/ets/model/OfdTypes'
import { AnnotationType } from '../main/ets/model/AnnotationTypes'
import { AnnotationRenderCommand } from '../main/ets/model/AnnotationRenderTypes'
import { RenderUtil } from '../main/ets/utils/RenderUtil'

export default function cFrameworkEntryTest() {
  describe('CFrameworkEntry', () => {
    it('providesRenderUtilEntry', 0, () => {
      const annotation: AnnotationDTO = {
        id: 'highlight-1',
        type: AnnotationType.HIGHLIGHT,
        pageIndex: 0,
        x: 10,
        y: 20,
        width: 30,
        height: 5
      }
      const commands: AnnotationRenderCommand[] = new RenderUtil()
        .buildAnnotationCommands([annotation], 0)
      expect(commands.length).assertEqual(1)
      expect(commands[0].type).assertEqual('FILL_RECT')
    })

    it('providesExportManagerEntry', 0, () => {
      const manager: ExportManager = new ExportManager(new OfdApi())
      expect(manager.supportsConversion('OFD', 'PDF')).assertTrue()
      expect(manager.supportsConversion('WORD', 'PDF')).assertFalse()
      expect(manager.getOfdPageCount({ fileId: 'file-1', pageCount: 2, pages: [] })).assertEqual(2)
    })
  })
}
