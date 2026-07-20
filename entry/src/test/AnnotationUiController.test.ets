import { describe, expect, it } from '@ohos/hypium'
import { AnnotationPanel } from '../main/ets/components/AnnotationPanel'
import { AnnotationToolbar } from '../main/ets/components/AnnotationToolbar'
import { AnnotationUiController } from '../main/ets/business/AnnotationUiController'
import { AnnotationDTO } from '../main/ets/model/OfdTypes'
import { AnnotationType } from '../main/ets/model/AnnotationTypes'
import { AnnotationUiOptions } from '../main/ets/model/AnnotationUiTypes'

function sampleAnnotations(): AnnotationDTO[] {
  return [
    { id: 'a1', type: AnnotationType.HIGHLIGHT, pageIndex: 0,
      x: 1, y: 1, width: 10, height: 2, content: '第一条' },
    { id: 'a2', type: AnnotationType.STICKYNOTE, pageIndex: 1,
      x: 2, y: 2, width: 10, height: 10, content: '第二条', hidden: true },
    { id: 'a3', type: AnnotationType.RECTANGLE, pageIndex: 0,
      x: 3, y: 3, width: 20, height: 10 }
  ]
}

export default function annotationUiControllerTest() {
  describe('AnnotationUiController', () => {
    it('containsThirteenToolbarTypes', 0, () => {
      expect(AnnotationPanel !== undefined).assertTrue()
      expect(AnnotationToolbar !== undefined).assertTrue()
      expect(AnnotationUiOptions.toolItems().length).assertEqual(13)
    })

    it('updatesToolConfiguration', 0, () => {
      const controller: AnnotationUiController = new AnnotationUiController()
      controller.setType(AnnotationType.FREEHAND)
      controller.setColor('#1976D2')
      controller.setLineWidth(1.5)
      controller.setOpacity(0.75)
      expect(controller.getConfig().type).assertEqual(AnnotationType.FREEHAND)
      expect(controller.getConfig().color).assertEqual('#1976D2')
      expect(controller.getConfig().lineWidth).assertEqual(1.5)
      expect(controller.getConfig().opacity).assertEqual(0.75)
    })

    it('rejectsInvalidLineWidthAndOpacity', 0, () => {
      const controller: AnnotationUiController = new AnnotationUiController()
      let rejectedWidth: boolean = false
      let rejectedOpacity: boolean = false
      let rejectedColor: boolean = false
      try {
        controller.setLineWidth(0)
      } catch (error) {
        rejectedWidth = true
      }
      try {
        controller.setOpacity(1.5)
      } catch (error) {
        rejectedOpacity = true
      }
      try {
        controller.setColor('red')
      } catch (error) {
        rejectedColor = true
      }
      expect(rejectedWidth).assertTrue()
      expect(rejectedOpacity).assertTrue()
      expect(rejectedColor).assertTrue()

      controller.setOpacity(0)
      expect(controller.getConfig().opacity).assertEqual(0)
      controller.setOpacity(1)
      expect(controller.getConfig().opacity).assertEqual(1)
    })

    it('filtersByPageTypeKeywordAndVisibility', 0, () => {
      const controller: AnnotationUiController = new AnnotationUiController()
      const source: AnnotationDTO[] = sampleAnnotations()
      expect(controller.filterAnnotations(source).length).assertEqual(2)
      expect(controller.filterAnnotations(source, 0).length).assertEqual(2)
      expect(controller.filterAnnotations(source, undefined, AnnotationType.HIGHLIGHT).length).assertEqual(1)
      expect(controller.filterAnnotations(source, undefined, undefined, '第一').length).assertEqual(1)
      controller.setShowHidden(true)
      expect(controller.filterAnnotations(source).length).assertEqual(3)
      expect(controller.isShowHidden()).assertTrue()
    })

    it('tracksSelectedAnnotation', 0, () => {
      const controller: AnnotationUiController = new AnnotationUiController()
      controller.selectAnnotation('a1')
      expect(controller.getSelectedAnnotationId()).assertEqual('a1')
      controller.clearSelection()
      expect(controller.getSelectedAnnotationId()).assertEqual('')
    })
  })
}
