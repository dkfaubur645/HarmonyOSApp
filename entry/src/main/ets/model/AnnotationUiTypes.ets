import { AnnotationType as OfdAnnotationType } from './OfdTypes'
import { AnnotationType } from './AnnotationTypes'

export class AnnotationToolConfig {
  type: OfdAnnotationType
  color: string
  lineWidth: number
  opacity: number

  constructor(type: OfdAnnotationType = AnnotationType.HIGHLIGHT,
    color: string = '#FFF59D', lineWidth: number = 0.5, opacity: number = 0.45) {
    this.type = type
    this.color = color
    this.lineWidth = lineWidth
    this.opacity = opacity
  }

  copy(): AnnotationToolConfig {
    return new AnnotationToolConfig(this.type, this.color, this.lineWidth, this.opacity)
  }
}
  
export class AnnotationToolItem {
  type: OfdAnnotationType
  label: string

  constructor(type: OfdAnnotationType, label: string) {
    this.type = type
    this.label = label
  }
}

export class AnnotationUiOptions {
  static readonly COLORS: string[] = [
    '#FFF59D', '#E53935', '#1976D2', '#43A047', '#333333'
  ]

  static readonly LINE_WIDTHS: number[] = [0.25, 0.5, 1.0, 1.5, 2.0]

  static toolItems(): AnnotationToolItem[] {
    return [
      new AnnotationToolItem(AnnotationType.HIGHLIGHT, '高亮'),
      new AnnotationToolItem(AnnotationType.UNDERLINE, '下划线'),
      new AnnotationToolItem(AnnotationType.SQUIGGLY, '波浪线'),
      new AnnotationToolItem(AnnotationType.STRIKEOUT, '删除线'),
      new AnnotationToolItem(AnnotationType.REPLACE, '替换'),
      new AnnotationToolItem(AnnotationType.TEXTBOX, '文本框'),
      new AnnotationToolItem(AnnotationType.STICKYNOTE, '便签'),
      new AnnotationToolItem(AnnotationType.ARROW, '箭头'),
      new AnnotationToolItem(AnnotationType.CIRCLE, '椭圆'),
      new AnnotationToolItem(AnnotationType.RECTANGLE, '矩形'),
      new AnnotationToolItem(AnnotationType.FREEHAND, '手绘'),
      new AnnotationToolItem(AnnotationType.STAMP, '图章'),
      new AnnotationToolItem(AnnotationType.LINK, '链接')
    ]
  }

  static typeLabel(type: OfdAnnotationType): string {
    const items: AnnotationToolItem[] = AnnotationUiOptions.toolItems()
    const matched: AnnotationToolItem | undefined = items.find(
      (item: AnnotationToolItem) => item.type === type)
    return matched === undefined ? type : matched.label
  }
}
