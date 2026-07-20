import localUnitTest from './LocalUnit.test';
import annotationManagerTest from './AnnotationManager.test';
import annotationUiControllerTest from './AnnotationUiController.test';
import annotationRenderEngineTest from './AnnotationRenderEngine.test';

export default function testsuite() {
  localUnitTest();
  annotationManagerTest();
  annotationUiControllerTest();
  annotationRenderEngineTest();
}
