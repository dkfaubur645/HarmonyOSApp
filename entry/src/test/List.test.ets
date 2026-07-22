import localUnitTest from './LocalUnit.test';
import annotationManagerTest from './AnnotationManager.test';
import annotationUiControllerTest from './AnnotationUiController.test';
import annotationRenderEngineTest from './AnnotationRenderEngine.test';
import exportConvertManagerTest from './ExportConvertManager.test';
import documentToolsManagerTest from './DocumentToolsManager.test';
import signWatermarkManagerTest from './SignWatermarkManager.test';
import cFrameworkEntryTest from './CFrameworkEntry.test';

export default function testsuite() {
  localUnitTest();
  annotationManagerTest();
  annotationUiControllerTest();
  annotationRenderEngineTest();
  exportConvertManagerTest();
  documentToolsManagerTest();
  signWatermarkManagerTest();
  cFrameworkEntryTest();
}
