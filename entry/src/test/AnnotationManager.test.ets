//13种批注、CRUD、回复和校验测试

import { describe, expect, it } from '@ohos/hypium';
import { AnnotationDraftOptions, AnnotationFactory } from '../main/ets/business/AnnotationFactory';
import { AnnotationManager } from '../main/ets/business/AnnotationManager';
import { AnnotationValidator } from '../main/ets/business/AnnotationValidator';
import {
  Annotation,
  AnnotationLinkType,
  AnnotationReply,
  AnnotationType
} from '../main/ets/model/AnnotationTypes';
import { MemoryAnnotationApi } from './MemoryAnnotationApi';

function optionsFor(type: AnnotationType): AnnotationDraftOptions {
  switch (type) {
    case AnnotationType.TEXTBOX:
    case AnnotationType.STICKYNOTE:
      return { content: '批注内容' };
    case AnnotationType.REPLACE:
      return { replacementText: '替换文本' };
    case AnnotationType.ARROW:
      return { endX: 30, endY: 40 };
    case AnnotationType.FREEHAND:
      return { points: [{ x: 10, y: 10 }, { x: 20, y: 20 }] };
    case AnnotationType.STAMP:
      return { stampName: '已审核' };
    case AnnotationType.LINK:
      return { link: { type: AnnotationLinkType.URI, uri: 'https://example.com' } };
    default:
      return {};
  }
}

export default function annotationManagerTest() {
  describe('AnnotationCore', () => {
    it('supportsAllThirteenAnnotationTypes', 0, () => {
      const types: AnnotationType[] = [
        AnnotationType.HIGHLIGHT,
        AnnotationType.UNDERLINE,
        AnnotationType.SQUIGGLY,
        AnnotationType.STRIKEOUT,
        AnnotationType.REPLACE,
        AnnotationType.TEXTBOX,
        AnnotationType.STICKYNOTE,
        AnnotationType.ARROW,
        AnnotationType.CIRCLE,
        AnnotationType.RECTANGLE,
        AnnotationType.FREEHAND,
        AnnotationType.STAMP,
        AnnotationType.LINK
      ];
      types.forEach((type) => {
        const request = AnnotationFactory.create(type, 0, 10, 10, 20, 10, optionsFor(type));
        expect(request.type).assertEqual(type);
      });
      expect(types.length).assertEqual(13);
    });

    it('validatesSquigglyAndReplace', 0, () => {
      const squiggly = AnnotationFactory.create(AnnotationType.SQUIGGLY, 0, 1, 1, 10, 2);
      expect(squiggly.type).assertEqual(AnnotationType.SQUIGGLY);

      let rejected: boolean = false;
      try {
        AnnotationFactory.create(AnnotationType.REPLACE, 0, 1, 1, 10, 2);
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });

    it('rejectsInvalidCommonFields', 0, () => {
      let rejected: boolean = false;
      try {
        AnnotationValidator.validateAnnotation({
          type: AnnotationType.HIGHLIGHT,
          pageIndex: -1,
          x: 0,
          y: 0,
          width: 10,
          height: 10,
          opacity: 2
        });
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });

    it('runsAnnotationCrudAndPageFiltering', 0, async () => {
      const manager = new AnnotationManager(new MemoryAnnotationApi(), 'file-1');
      const pageZero = await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.HIGHLIGHT, 0, 1, 1, 10, 5));
      await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.STICKYNOTE, 1, 2, 2, 20, 15, { content: '备注' }));

      expect(manager.getAnnotations().length).assertEqual(2);
      expect(manager.getPageAnnotationsFromCache(0).length).assertEqual(1);

      const updatedRequest = AnnotationFactory.create(
        AnnotationType.HIGHLIGHT, 0, 1, 1, 12, 6, { opacity: 0.8 });
      const updated: Annotation = await manager.updateAnnotation(pageZero.id, updatedRequest);
      expect(updated.width).assertEqual(12);
      expect(manager.getAnnotationById(pageZero.id)?.opacity).assertEqual(0.8);

      await manager.clearPageAnnotations(0);
      expect(manager.getAnnotations().length).assertEqual(1);
      expect(manager.getPageAnnotationsFromCache(0).length).assertEqual(0);
    });

    it('runsReplyCrudAndSync', 0, async () => {
      const manager = new AnnotationManager(new MemoryAnnotationApi(), 'file-1');
      const annotation = await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.TEXTBOX, 0, 1, 1, 20, 10, { content: '文本框' }));
      const reply = await manager.createReply(annotation.id, { content: '第一条回复', author: '用户A' });
      expect(manager.getRepliesFromCache(annotation.id).length).assertEqual(1);

      await manager.updateReply(annotation.id, reply.id, { content: '修改后的回复' });
      expect(manager.getRepliesFromCache(annotation.id)[0].content).assertEqual('修改后的回复');

      const synced: AnnotationReply[] = [{
        id: 'reply-sync',
        annotationId: annotation.id,
        content: '同步回复'
      }];
      await manager.syncReplies(synced);
      expect(manager.getReplies().length).assertEqual(1);
      expect(manager.getReplies()[0].id).assertEqual('reply-sync');

      await manager.deleteReply(annotation.id, 'reply-sync');
      expect(manager.getReplies().length).assertEqual(0);
    });

    it('clearsCacheWhenDocumentChanges', 0, async () => {
      const manager = new AnnotationManager(new MemoryAnnotationApi(), 'file-1');
      await manager.createAnnotation(
        AnnotationFactory.create(AnnotationType.CIRCLE, 0, 1, 1, 10, 10));
      manager.setFileId('file-2');
      expect(manager.getAnnotations().length).assertEqual(0);
      expect(manager.getReplies().length).assertEqual(0);
    });
  });
}
