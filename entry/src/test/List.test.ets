import localUnitTest from './LocalUnit.test';
import annotationManagerTest from './AnnotationManager.test';
import annotationUiControllerTest from './AnnotationUiController.test';

export default function testsuite() {
  localUnitTest();
  annotationManagerTest();
  annotationUiControllerTest();
}
