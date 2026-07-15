import localUnitTest from './LocalUnit.test';
import annotationManagerTest from './AnnotationManager.test';

export default function testsuite() {
  localUnitTest();
  annotationManagerTest();
}
