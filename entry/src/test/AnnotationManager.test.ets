import { describe, expect, it } from '@ohos/hypium'
import { OfdApi } from '../main/ets/api/OfdApi'
import { OfdAnnotationApiAdapter } from '../main/ets/api/OfdAnnotationApiAdapter'
import { AnnotationFactory } from '../main/ets/business/AnnotationFactory'
import { AnnotationManager } from '../main/ets/business/AnnotationManager'
import { AnnotationValidator } from '../main/ets/business/AnnotationValidator'
import { AnnotationDTO, AnnotationReplyDTO, AnnotationType as OfdAnnotationType } from '../main/ets/model/OfdTypes'
import { AnnotationDraftOptions, AnnotationLinkType, AnnotationType } from '../main/ets/model/AnnotationTypes'
import { AppState } from '../main/ets/store/AppState'
import { MemoryAnnotationApi } from './MemoryAnnotationApi'

class GroupedAnnotationOfdApi extends OfdApi {
  async getAllAnnotations(fileId: string): Promise<Record<number, AnnotationDTO[]>> {
    const grouped: Record<number, AnnotationDTO[]> = {}
    grouped[0] = [
      AnnotationFactory.create(AnnotationType.HIGHLIGHT, 0, 1, 1, 10, 2)
    ]
    const annotationWithoutReliablePageIndex: AnnotationDTO =
      AnnotationFactory.create(AnnotationType.RECTANGLE, 99, 3, 4, 20, 10)
    annotationWithoutReliablePageIndex.fontSize = 0
    annotationWithoutReliablePageIndex.lineWidth = 0
    annotationWithoutReliablePageIndex.color = ''
    annotationWithoutReliablePageIndex.strokeColor = ''
    annotationWithoutReliablePageIndex.fontColor = ''
    annotationWithoutReliablePageIndex.opacity = 2
    grouped[2] = [annotationWithoutReliablePageIndex]
    return grouped
  }

  async postAnnotation(fileId: string, annotation: AnnotationDTO): Promise<AnnotationDTO> {
    const created: AnnotationDTO = annotation
    created.id = 'server-created-annotation'
    created.pageIndex = -1
    return created
  }
}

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
    it('adaptsGroupedAnnotationsFromOfdApi', 0, async () => {
      const adapter: OfdAnnotationApiAdapter =
        new OfdAnnotationApiAdapter(new GroupedAnnotationOfdApi())
      const annotations: AnnotationDTO[] = await adapter.getAllAnnotations('test-file')
      expect(annotations.length).assertEqual(2)
      expect(annotations[0].pageIndex).assertEqual(0)
      expect(annotations[1].pageIndex).assertEqual(2)
      expect(annotations[1].fontSize).assertUndefined()
      expect(annotations[1].lineWidth).assertUndefined()
      expect(annotations[1].color).assertUndefined()
      expect(annotations[1].strokeColor).assertUndefined()
      expect(annotations[1].fontColor).assertUndefined()
      expect(annotations[1].opacity).assertUndefined()
    })

    it('createsAnnotationThroughOfdApiAdapter', 0, async () => {
      const adapter: OfdAnnotationApiAdapter =
        new OfdAnnotationApiAdapter(new GroupedAnnotationOfdApi())
      const manager: AnnotationManager = new AnnotationManager(adapter, 'test-file')
      const request: AnnotationDTO = AnnotationFactory.create(
        AnnotationType.RECTANGLE, 0, 10, 10, 20, 15)
      const created: AnnotationDTO = await manager.createAnnotation(request)
      expect(created.id).assertEqual('server-created-annotation')
      expect(created.pageIndex).assertEqual(0)
      expect(manager.getAnnotations().length).assertEqual(1)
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

      const textBox: AnnotationDTO = AnnotationFactory.create(
        AnnotationType.TEXTBOX, 0, 1, 1, 20, 10, { content: '文本框内容' })
      expect(textBox.content).assertEqual('文本框内容')

      const stamp: AnnotationDTO = AnnotationFactory.create(
        AnnotationType.STAMP, 0, 1, 1, 20, 20, { stampBase64: 'dGVzdA==' })
      expect(stamp.stampBase64).assertEqual('dGVzdA==')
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
      updated.hidden = true
      const hidden: AnnotationDTO = await manager.updateAnnotation(pageZeroId, updated)
      expect(hidden.hidden).assertTrue()
      expect(manager.getPageAnnotationsFromCache(0).length).assertEqual(0)
      expect(manager.getPageAnnotationsFromCache(0, true).length).assertEqual(1)

      await manager.clearPageAnnotations(0)
      expect(manager.getAnnotations().length).assertEqual(1)
      expect(state.getAnnotations(0).length).assertEqual(0)
    })

    it('reloadsCreatedAnnotationsFromApi', 0, async () => {
      const api: MemoryAnnotationApi = new MemoryAnnotationApi()
      const creator = new AnnotationManager(api, 'file-reload')
      const created: AnnotationDTO = await creator.createAnnotation(
        AnnotationFactory.create(AnnotationType.RECTANGLE, 0, 5, 6, 20, 10))
      const reader = new AnnotationManager(api, 'file-reload')
      const reloaded: AnnotationDTO[] = await reader.loadAllAnnotations()
      expect(reloaded.length).assertEqual(1)
      expect(reloaded[0].id).assertEqual(created.id)
    })

    it('deletesOneAnnotationAndUpdatesState', 0, async () => {
      const state: AppState = AppState.getInstance()
      state.resetDocument()
      state.fileId = 'file-delete'
      const manager = new AnnotationManager(new MemoryAnnotationApi(), state.fileId, state)
      const first: AnnotationDTO = await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.RECTANGLE, 0, 1, 1, 10, 10))
      await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.CIRCLE, 0, 20, 20, 10, 10))
      await manager.deleteAnnotation(first.id || '')
      expect(manager.getAnnotations().length).assertEqual(1)
      expect(state.getAnnotations(0).length).assertEqual(1)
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
      const loadedReplies: AnnotationReplyDTO[] = await manager.loadReplies(annotationId)
      expect(loadedReplies.length).assertEqual(1)
      expect(loadedReplies[0].id).assertEqual(replyId)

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
