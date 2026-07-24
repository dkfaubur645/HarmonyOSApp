import { describe, expect, it } from '@ohos/hypium'
import { AnnotationRenderEngine } from '../main/ets/business/AnnotationRenderEngine'
import { AnnotationCanvasRenderer } from '../main/ets/components/AnnotationCanvasRenderer'
import { AnnotationDTO, AnnotationType as OfdAnnotationType } from '../main/ets/model/OfdTypes'
import { AnnotationType } from '../main/ets/model/AnnotationTypes'
import { AnnotationRenderCommand, AnnotationRenderViewport } from '../main/ets/model/AnnotationRenderTypes'

function annotation(type: OfdAnnotationType, id: string, hidden: boolean = false): AnnotationDTO {
  return {
    id: id, type: type, pageIndex: 0, x: 10, y: 20, width: 30, height: 10,
    color: '#E53935', opacity: 0.8, lineWidth: 0.5, content: '内容', hidden: hidden,
    pathPoints: type === AnnotationType.FREEHAND ? '[[10,20],[15,25],[20,22]]' : undefined,
    stampBase64: type === AnnotationType.STAMP ? 'dGVzdA==' : undefined,
    actionType: type === AnnotationType.LINK ? 'URI' : undefined,
    uri: type === AnnotationType.LINK ? 'https://example.com' : undefined
  }
}

export default function annotationRenderEngineTest() {
  describe('AnnotationRenderEngine', () => {
    it('rendersAllThirteenTypes', 0, () => {
      const renderer: AnnotationCanvasRenderer = new AnnotationCanvasRenderer()
      expect(renderer instanceof AnnotationCanvasRenderer).assertTrue()
      const types: OfdAnnotationType[] = [
        AnnotationType.HIGHLIGHT, AnnotationType.UNDERLINE, AnnotationType.SQUIGGLY,
        AnnotationType.STRIKEOUT, AnnotationType.REPLACE, AnnotationType.TEXTBOX,
        AnnotationType.STICKYNOTE, AnnotationType.ARROW, AnnotationType.CIRCLE,
        AnnotationType.RECTANGLE, AnnotationType.FREEHAND, AnnotationType.STAMP,
        AnnotationType.LINK
      ]
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      types.forEach((type: OfdAnnotationType, index: number) => {
        const commands: AnnotationRenderCommand[] = engine.buildPageCommands(
          [annotation(type, 'a-' + String(index))], 0)
        expect(commands.length > 0).assertTrue()
      })
    })

    it('convertsMillimetersWithScaleAndOffset', 0, () => {
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      const commands: AnnotationRenderCommand[] = engine.buildPageCommands(
        [annotation(AnnotationType.RECTANGLE, 'rect')], 0,
        new AnnotationRenderViewport(2, 5, 7))
      expect(commands[0].x).assertEqual(80.6)
      expect(commands[0].y).assertEqual(158.2)
      expect(commands[0].width).assertEqual(226.79999999999998)
    })

    it('skipsHiddenAndOtherPages', 0, () => {
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      const otherPage: AnnotationDTO = annotation(AnnotationType.CIRCLE, 'other')
      otherPage.pageIndex = 1
      expect(engine.buildPageCommands([
        annotation(AnnotationType.RECTANGLE, 'hidden', true), otherPage
      ], 0).length).assertEqual(0)
    })

    it('addsSelectionOutline', 0, () => {
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      const commands: AnnotationRenderCommand[] = engine.buildPageCommands(
        [annotation(AnnotationType.RECTANGLE, 'selected')], 0,
        new AnnotationRenderViewport(), 'selected')
      expect(commands.length).assertEqual(2)
      expect(commands[1].type).assertEqual('SELECTION')
    })

    it('handlesInvalidFreehandPath', 0, () => {
      const invalid: AnnotationDTO = annotation(AnnotationType.FREEHAND, 'invalid')
      invalid.pathPoints = 'invalid-json'
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      const commands: AnnotationRenderCommand[] = engine.buildPageCommands([invalid], 0)
      expect(commands[0].points.length).assertEqual(0)
    })

    it('handlesNullSquigglyPathFromServer', 0, () => {
      const squiggly: AnnotationDTO = annotation(AnnotationType.SQUIGGLY, 'null-path')
      squiggly.pathPoints = null as unknown as string
      const engine: AnnotationRenderEngine = new AnnotationRenderEngine()
      const commands: AnnotationRenderCommand[] = engine.buildPageCommands([squiggly], 0)
      expect(commands.length).assertEqual(1)
      expect(commands[0].points.length > 1).assertTrue()
    })
  })
}
