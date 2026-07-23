import { AnnotationDTO, AnnotationType as OfdAnnotationType } from '../model/OfdTypes'
import { AnnotationToolConfig } from '../model/AnnotationUiTypes'

/** 不依赖 ArkUI 的批注 UI 状态控制器，便于组件复用和单元测试。 */
export class AnnotationUiController {
  private config: AnnotationToolConfig = new AnnotationToolConfig()
  private selectedAnnotationId: string = ''
  private showHidden: boolean = false

  getConfig(): AnnotationToolConfig {
    return this.config.copy()
  }

  setType(type: OfdAnnotationType): AnnotationToolConfig {
    this.config.type = type
    return this.getConfig()
  }

  setColor(color: string): AnnotationToolConfig {
    if (!/^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(color)) {
      throw new Error('颜色必须是 #RRGGBB 或 #AARRGGBB 格式')
    }
    this.config.color = color
    return this.getConfig()
  }

  setLineWidth(lineWidth: number): AnnotationToolConfig {
    if (!Number.isFinite(lineWidth) || lineWidth <= 0) {
      throw new Error('线宽必须大于 0')
    }
    this.config.lineWidth = lineWidth
    return this.getConfig()
  }

  setOpacity(opacity: number): AnnotationToolConfig {
    if (!Number.isFinite(opacity) || opacity < 0 || opacity > 1) {
      throw new Error('透明度必须在 0 到 1 之间')
    }
    this.config.opacity = opacity
    return this.getConfig()
  }

  selectAnnotation(annotationId: string): void {
    this.selectedAnnotationId = annotationId
  }

  clearSelection(): void {
    this.selectedAnnotationId = ''
  }

  getSelectedAnnotationId(): string {
    return this.selectedAnnotationId
  }

  setShowHidden(showHidden: boolean): void {
    this.showHidden = showHidden
  }

  isShowHidden(): boolean {
    return this.showHidden
  }

  filterAnnotations(annotations: AnnotationDTO[], pageIndex?: number,
    type?: OfdAnnotationType, keyword: string = ''): AnnotationDTO[] {
    const normalizedKeyword: string = keyword.trim().toLowerCase()
    return annotations.filter((annotation: AnnotationDTO) => {
      if (!this.showHidden && annotation.hidden === true) {
        return false
      }
      if (pageIndex !== undefined && annotation.pageIndex !== pageIndex) {
        return false
      }
      if (type !== undefined && annotation.type !== type) {
        return false
      }
      if (normalizedKeyword.length > 0) {
        const content: string = annotation.content === undefined ? '' : annotation.content.toLowerCase()
        if (content.indexOf(normalizedKeyword) < 0) {
          return false
        }
      }
      return true
    })
  }
}
