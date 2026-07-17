import { describe, expect, it } from '@ohos/hypium'
import { AnnotationApiClient } from '../main/ets/api/AnnotationApiClient'
import { AnnotationFactory } from '../main/ets/business/AnnotationFactory'
import { AnnotationManager } from '../main/ets/business/AnnotationManager'
import { AnnotationValidator } from '../main/ets/business/AnnotationValidator'
import { AnnotationDTO, AnnotationReplyDTO, AnnotationType as OfdAnnotationType } from '../main/ets/model/OfdTypes'
import { AnnotationDraftOptions, AnnotationLinkType, AnnotationType } from '../main/ets/model/AnnotationTypes'
import { AppState } from '../main/ets/store/AppState'
import { MemoryAnnotationApi } from './MemoryAnnotationApi'

function optionsFor(type: OfdAnnotationType): AnnotationDraftOptions {
  switch (type) {
    case AnnotationType.TEXTBOX:
    case AnnotationType.STICKYNOTE:
    case AnnotationType.REPLACE:
      return { content: '批注内容' }
    case AnnotationType.FREEHAND:
      return { points: [{ x: 10, y: 10 }, { x: 20, y: 20 }] }
    case AnnotationType.STAMP:
      return { stampBase64: 'dGVzdA==' }
    case AnnotationType.LINK:
      return { actionType: AnnotationLinkType.URI, uri: 'https://example.com' }
    default:
      return {}
  }
}

export default function annotationManagerTest() {
  describe('AnnotationCore', () => {
    it('normalizesAnnotationApiBaseUrl', 0, () => {
      const api: AnnotationApiClient = new AnnotationApiClient('http://127.0.0.1:8080/api/ofd/')
      expect(api.getBaseUrl()).assertEqual('http://127.0.0.1:8080/api/ofd')
    })

    it('supportsAllThirteenAnnotationTypes', 0, () => {
      const types: OfdAnnotationType[] = [
        AnnotationType.HIGHLIGHT, AnnotationType.UNDERLINE, AnnotationType.SQUIGGLY,
        AnnotationType.STRIKEOUT, AnnotationType.REPLACE, AnnotationType.TEXTBOX,
        AnnotationType.STICKYNOTE, AnnotationType.ARROW, AnnotationType.CIRCLE,
        AnnotationType.RECTANGLE, AnnotationType.FREEHAND, AnnotationType.STAMP,
        AnnotationType.LINK
      ]
      types.forEach((type: OfdAnnotationType) => {
        const request: AnnotationDTO = AnnotationFactory.create(type, 0, 10, 10, 20, 10, optionsFor(type))
        expect(request.type).assertEqual(type)
      })
      expect(types.length).assertEqual(13)
    })

    it('usesFieldsFromOfdTypes', 0, () => {
      const freehand: AnnotationDTO = AnnotationFactory.create(
        AnnotationType.FREEHAND, 0, 1, 1, 10, 10,
        { points: [{ x: 1, y: 2 }, { x: 3, y: 4 }] })
      expect(freehand.pathPoints).assertEqual('[[1,2],[3,4]]')

      const link: AnnotationDTO = AnnotationFactory.create(
        AnnotationType.LINK, 0, 1, 1, 10, 10,
        { actionType: AnnotationLinkType.GOTO_PAGE, targetPageIndex: 2 })
      expect(link.targetPageIndex).assertEqual(2)
    })

    it('rejectsReplaceWithoutContent', 0, () => {
      let rejected: boolean = false
      try {
        AnnotationFactory.create(AnnotationType.REPLACE, 0, 1, 1, 10, 2)
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })

    it('rejectsInvalidCommonFields', 0, () => {
      let rejected: boolean = false
      try {
        AnnotationValidator.validateAnnotation({
          type: AnnotationType.HIGHLIGHT,
          pageIndex: -1,
          x: 0,
          y: 0,
          width: 10,
          height: 10,
          opacity: 2
        })
      } catch (error) {
        rejected = true
      }
      expect(rejected).assertTrue()
    })

    it('runsAnnotationCrudAndSyncsAppState', 0, async () => {
      const state: AppState = AppState.getInstance()
      state.resetDocument()
      state.fileId = 'file-1'
      const manager = new AnnotationManager(new MemoryAnnotationApi(), state.fileId, state)
      const pageZero: AnnotationDTO = await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.HIGHLIGHT, 0, 1, 1, 10, 5))
      const pageZeroId: string = pageZero.id || ''
      await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.STICKYNOTE, 1, 2, 2, 20, 15, { content: '备注' }))

      expect(manager.getAnnotations().length).assertEqual(2)
      expect(state.getAnnotations(0).length).assertEqual(1)

      const updated: AnnotationDTO = await manager.updateAnnotation(pageZeroId,
        AnnotationFactory.create(AnnotationType.HIGHLIGHT, 0, 1, 1, 12, 6, { opacity: 0.8 }))
      expect(updated.width).assertEqual(12)

      await manager.clearPageAnnotations(0)
      expect(manager.getAnnotations().length).assertEqual(1)
      expect(state.getAnnotations(0).length).assertEqual(0)
    })

    it('runsReplyCrudAndSync', 0, async () => {
      const manager = new AnnotationManager(new MemoryAnnotationApi(), 'file-1')
      const annotation: AnnotationDTO = await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.TEXTBOX, 0, 1, 1, 20, 10, { content: '文本框' }))
      const annotationId: string = annotation.id || ''
      const reply: AnnotationReplyDTO = await manager.createReply(
        annotationId, { content: '第一条回复', author: '用户A' })
      const replyId: string = reply.id || ''
      expect(manager.getRepliesFromCache(annotationId).length).assertEqual(1)

      await manager.updateReply(annotationId, replyId, { content: '修改后的回复' })
      expect(manager.getRepliesFromCache(annotationId)[0].content).assertEqual('修改后的回复')

      const synced: AnnotationReplyDTO[] = [{
        id: 'reply-sync', annotationId: annotationId, content: '同步回复'
      }]
      await manager.syncReplies(synced)
      expect(manager.getReplies()[0].id).assertEqual('reply-sync')
      await manager.deleteReply(annotationId, 'reply-sync')
      expect(manager.getReplies().length).assertEqual(0)
    })

    it('clearsCacheWhenDocumentChanges', 0, async () => {
      const manager = new AnnotationManager(new MemoryAnnotationApi(), 'file-1')
      await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.CIRCLE, 0, 1, 1, 10, 10))
      manager.setFileId('file-2')
      expect(manager.getAnnotations().length).assertEqual(0)
      expect(manager.getReplies().length).assertEqual(0)
    })
  })
}
