// components/ElementEditToolbar.ets

import { ElementDTO } from '../model/OfdTypes'
import { AnnotationUiOptions } from '../model/AnnotationUiTypes'

/** 属性栏回传的增量（不要直接改 @Prop 副本，否则画布读不到） */
export interface ElementPropertyUpdates {
  x?: number
  y?: number
  width?: number
  height?: number
  strokeWidth?: number
  fontSize?: number
  letterSpacingMm?: number
  lineSpacingMm?: number
  strokeColor?: string
  fillColor?: string
  fontColor?: string
  color?: string
  fontFamily?: string
  textContent?: string
  content?: string
  strokeStyle?: 'solid' | 'dashed' | 'dotted'
  fontWeight?: 'normal' | 'bold'
  fontStyle?: 'normal' | 'italic'
  textAlign?: 'left' | 'center' | 'right'
  bold?: boolean
  italic?: boolean
}

@Component
export struct ElementEditToolbar {
  @Prop @Watch('onElementOrVersionChange') element?: ElementDTO
  /** 父组件每次成功写回后递增，驱动输入框与最新数据对齐 */
  @Prop @Watch('onElementOrVersionChange') dataVersion: number = 0

  onElementPropertyChange?: (elementId: string, updates: ElementPropertyUpdates) => void

  @State private boundId: string = ''
  @State private fieldX: string = '0'
  @State private fieldY: string = '0'
  @State private fieldW: string = '0'
  @State private fieldH: string = '0'
  @State private fieldStrokeWidth: string = '1'
  @State private fieldFontSize: string = '4'
  @State private fieldLetterSpacing: string = '0'
  @State private fieldLineSpacing: string = '0'
  @State private fieldStrokeColor: string = '#333333'
  @State private fieldFillColor: string = 'transparent'
  @State private fieldTextContent: string = ''
  @State private fieldFontColor: string = '#333333'
  @State private fieldFontFamily: string = '宋体'
  @State private fieldStrokeStyle: string = 'solid'
  @State private fieldFontWeight: string = 'normal'
  @State private fieldFontStyle: string = 'normal'
  @State private fieldTextAlign: string = 'left'

  // 防止初始化时触发 onChange 事件
  private isSyncing: boolean = false

  aboutToAppear(): void {
    this.syncFieldsFromElement(true)
  }

  private onElementOrVersionChange(): void {
    this.syncFieldsFromElement(false)
  }

  private syncFieldsFromElement(_force: boolean): void {
    if (!this.element) {
      this.isSyncing = true
      this.boundId = ''
      this.fieldX = '0'
      this.fieldY = '0'
      this.fieldW = '0'
      this.fieldH = '0'
      this.fieldStrokeWidth = '1'
      this.fieldFontSize = '4'
      this.fieldLetterSpacing = '0'
      this.fieldLineSpacing = '0'
      this.fieldStrokeColor = '#333333'
      this.fieldFillColor = 'transparent'
      this.fieldTextContent = ''
      this.fieldFontColor = '#333333'
      this.fieldFontFamily = '宋体'
      this.fieldStrokeStyle = 'solid'
      this.fieldFontWeight = 'normal'
      this.fieldFontStyle = 'normal'
      this.fieldTextAlign = 'left'
      setTimeout(() => {
        this.isSyncing = false
      }, 150)
      return
    }
    this.isSyncing = true
    this.boundId = this.element.id
    this.fieldX = (this.element.x * 0.01).toFixed(2)
    this.fieldY = (this.element.y * 0.01).toFixed(2)
    this.fieldW = (this.element.width * 0.01).toFixed(2)
    this.fieldH = (this.element.height * 0.01).toFixed(2)
    this.fieldStrokeWidth = (this.element.strokeWidth ?? this.element.lineWidth ?? 1).toFixed(2)
    this.fieldFontSize = (this.element.fontSize ?? 4).toFixed(2)
    this.fieldLetterSpacing = (this.element.letterSpacingMm ?? 0).toFixed(2)
    this.fieldLineSpacing = (this.element.lineSpacingMm ?? 0).toFixed(2)
    this.fieldStrokeColor = this.element.strokeColor ?? '#333333'
    this.fieldFillColor = this.element.fillColor ?? 'transparent'
    this.fieldTextContent = this.element.textContent ?? this.element.content ?? ''
    this.fieldFontColor = this.element.fontColor ?? this.element.color ?? '#333333'
    this.fieldFontFamily = this.element.fontFamily ?? '宋体'
    this.fieldStrokeStyle = this.element.strokeStyle ?? 'solid'
    this.fieldFontWeight = this.element.fontWeight ?? (this.element.bold ? 'bold' : 'normal')
    this.fieldFontStyle = this.element.fontStyle ?? (this.element.italic ? 'italic' : 'normal')
    this.fieldTextAlign = this.element.textAlign ?? 'left'
    setTimeout(() => {
      this.isSyncing = false
    }, 150)
  }

  private isShapeElement(el?: ElementDTO): boolean {
    if (!el) return false
    const t: string = el.type
    return t === 'rect' || t === 'ellipse' || t === 'circle' ||
      t === 'polygon' || t === 'polyline' || t === 'path' || t === 'PATH' ||
      t === 'line' || t === 'arc'
  }

  private isTextElement(el?: ElementDTO): boolean {
    if (!el) return false
    const t: string = el.type
    return t === 'text' || t === 'TEXT'
  }

  private getTypeName(type: string): string {
    switch (type) {
      case 'rect': return '矩形'
      case 'ellipse': return '椭圆'
      case 'circle': return '圆形'
      case 'polygon': return '多边形'
      case 'polyline': return '折线'
      case 'path':
      case 'PATH': return '路径'
      case 'line': return '直线'
      case 'arc': return '弧线'
      case 'text':
      case 'TEXT': return '文本'
      case 'IMAGE': return '图片'
      case 'SEAL': return '签章'
      default: return '元素'
    }
  }

  private emit(updates: ElementPropertyUpdates): void {
    if (this.isSyncing) {
      return
    }
    if (!this.element || !this.element.id) {
      return
    }
    if (this.boundId !== this.element.id) {
      return
    }
    if (!this.onElementPropertyChange) {
      return
    }
    this.onElementPropertyChange(this.element.id, updates)
  }

  private updateNumberField(
    key: 'x' | 'y' | 'width' | 'height' | 'strokeWidth' | 'fontSize' | 'letterSpacingMm' | 'lineSpacingMm',
    value: string
  ): void {
    const num: number = parseFloat(value)
    if (isNaN(num)) return
    if (key === 'width' || key === 'height' || key === 'fontSize') {
      if (num <= 0) return
    }
    if (key === 'strokeWidth' || key === 'letterSpacingMm' || key === 'lineSpacingMm') {
      if (num < 0) return
    }
    const updates: ElementPropertyUpdates = {}
    switch (key) {
      case 'x':
        this.fieldX = value
        updates.x = num
        break
      case 'y':
        this.fieldY = value
        updates.y = num
        break
      case 'width':
        this.fieldW = value
        updates.width = num
        break
      case 'height':
        this.fieldH = value
        updates.height = num
        break
      case 'strokeWidth':
        this.fieldStrokeWidth = value
        updates.strokeWidth = num
        break
      case 'fontSize':
        this.fieldFontSize = value
        updates.fontSize = num
        break
      case 'letterSpacingMm':
        this.fieldLetterSpacing = value
        updates.letterSpacingMm = num
        break
      case 'lineSpacingMm':
        this.fieldLineSpacing = value
        updates.lineSpacingMm = num
        break
    }
    this.emit(updates)
  }

  private updateTextField(
    key: 'strokeColor' | 'fillColor' | 'fontColor' | 'fontFamily' | 'textContent',
    value: string
  ): void {
    const updates: ElementPropertyUpdates = {}
    switch (key) {
      case 'strokeColor':
        this.fieldStrokeColor = value
        updates.strokeColor = value
        break
      case 'fillColor':
        this.fieldFillColor = value
        updates.fillColor = value
        break
      case 'fontColor':
        this.fieldFontColor = value
        updates.fontColor = value
        updates.color = value
        break
      case 'fontFamily':
        this.fieldFontFamily = value
        updates.fontFamily = value
        break
      case 'textContent':
        this.fieldTextContent = value
        updates.textContent = value
        updates.content = value
        break
    }
    this.emit(updates)
  }

  build() {
    Column() {
      this.buildHeader()
      if (this.element) {
        this.buildContent()
      } else {
        this.buildEmptyState()
      }
    }
    .width('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius({ topLeft: 16, topRight: 16 })
  }

  @Builder
  private buildHeader() {
    Row() {
      Text('属性')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#1F2329')
        .layoutWeight(1)
      if (this.element) {
        Text(this.getTypeName(this.element.type))
          .fontSize(12)
          .fontColor('#86909C')
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .backgroundColor('#F2F3F5')
          .borderRadius(4)
      }
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private buildEmptyState() {
    Column() {
      Text('请选择一个元素进行编辑')
        .fontSize(14)
        .fontColor('#86909C')
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 24, bottom: 24 })
  }

  @Builder
  private buildContent() {
    Scroll() {
      Column() {
        this.buildSectionTitle('位置与尺寸')

        this.buildNumberRow('X (mm)', this.fieldX, (v: string) => {
          this.updateNumberField('x', v)
        })
        this.buildNumberRow('Y (mm)', this.fieldY, (v: string) => {
          this.updateNumberField('y', v)
        })
        this.buildNumberRow('宽 (mm)', this.fieldW, (v: string) => {
          this.updateNumberField('width', v)
        })
        this.buildNumberRow('高 (mm)', this.fieldH, (v: string) => {
          this.updateNumberField('height', v)
        })

        if (this.isShapeElement(this.element)) {
          this.buildShapeSection()
        }
        if (this.isTextElement(this.element)) {
          this.buildTextSection()
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 16 })
    }
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
  }

  @Builder
  private buildShapeSection() {
    this.buildSectionTitle('描边')
    this.buildColorRow('描边颜色', this.fieldStrokeColor, (v: string) => {
      this.updateTextField('strokeColor', v)
    }, false)
    this.buildNumberRow('描边宽度 (mm)', this.fieldStrokeWidth, (v: string) => {
      this.updateNumberField('strokeWidth', v)
    })
    this.buildStrokeStyleRow()
    this.buildSectionTitle('填充')
    this.buildColorRow('填充颜色', this.fieldFillColor, (v: string) => {
      this.updateTextField('fillColor', v)
    }, true)
  }

  @Builder
  private buildTextSection() {
    this.buildSectionTitle('文本')
    this.buildTextRow('文本内容', this.fieldTextContent, (v: string) => {
      this.updateTextField('textContent', v)
    })
    this.buildNumberRow('字号 (mm)', this.fieldFontSize, (v: string) => {
      this.updateNumberField('fontSize', v)
    })
    this.buildColorRow('字体颜色', this.fieldFontColor, (v: string) => {
      this.updateTextField('fontColor', v)
    }, false)
    this.buildTextRow('字体', this.fieldFontFamily, (v: string) => {
      this.updateTextField('fontFamily', v)
    })
    this.buildFontWeightRow()
    this.buildFontStyleRow()
    this.buildTextAlignRow()
    this.buildNumberRow('字间距 (mm)', this.fieldLetterSpacing, (v: string) => {
      this.updateNumberField('letterSpacingMm', v)
    })
    this.buildNumberRow('行距 (mm)', this.fieldLineSpacing, (v: string) => {
      this.updateNumberField('lineSpacingMm', v)
    })
  }

  @Builder
  private buildSectionTitle(title: string) {
    Text(title)
      .fontSize(13)
      .fontColor('#86909C')
      .padding({ top: 12, bottom: 8 })
      .width('100%')
  }

  @Builder
  private buildNumberRow(label: string, value: string, onChange: (v: string) => void) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      TextInput({ text: value })
        .type(InputType.Number)
        .layoutWeight(1)
        .height(36)
        .fontSize(14)
        .fontColor('#1F2329')
        .backgroundColor('#F7F8FA')
        .borderRadius(6)
        .padding({ left: 10, right: 10 })
        .onChange((v: string) => {
          onChange(v)
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildTextRow(label: string, value: string, onChange: (v: string) => void) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      TextInput({ text: value })
        .type(InputType.Normal)
        .layoutWeight(1)
        .height(36)
        .fontSize(14)
        .fontColor('#1F2329')
        .backgroundColor('#F7F8FA')
        .borderRadius(6)
        .padding({ left: 10, right: 10 })
        .onChange((v: string) => {
          onChange(v)
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildColorRow(label: string, value: string, onChange: (v: string) => void, allowTransparent: boolean) {
    Column() {
      Row() {
        Text(label)
          .fontSize(14)
          .fontColor('#4E5969')
          .width(110)
        TextInput({ text: value })
          .type(InputType.Normal)
          .layoutWeight(1)
          .height(36)
          .fontSize(14)
          .fontColor('#1F2329')
          .backgroundColor('#F7F8FA')
          .borderRadius(6)
          .padding({ left: 10, right: 10 })
          .onChange((v: string) => {
            onChange(v)
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ top: 4, bottom: 4 })

      // 预设色板（复用批注工具栏配色）
      Row({ space: 8 }) {
        if (allowTransparent) {
          Button('无')
            .type(ButtonType.Normal)
            .fontSize(11)
            .fontColor('#86909C')
            .width(28)
            .height(28)
            .borderRadius(14)
            .backgroundColor('#FFFFFF')
            .border({
              width: value === 'transparent' ? 3 : 1,
              color: value === 'transparent' ? '#E86F17' : '#DDDDDD'
            })
            .onClick(() => {
              onChange('transparent')
            })
        }
        ForEach(AnnotationUiOptions.COLORS, (color: string) => {
          Button()
            .width(28)
            .height(28)
            .borderRadius(14)
            .backgroundColor(color)
            .border({
              width: value === color ? 3 : 1,
              color: value === color ? '#E86F17' : '#DDDDDD'
            })
            .onClick(() => {
              onChange(color)
            })
        }, (color: string) => color)
      }
      .width('100%')
      .padding({ left: 110, top: 6, bottom: 6 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
  }

  @Builder
  private buildStrokeStyleRow() {
    Row() {
      Text('描边样式')
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      Row({ space: 8 }) {
        this.buildStrokeButton('实线', 'solid')
        this.buildStrokeButton('虚线', 'dashed')
        this.buildStrokeButton('点线', 'dotted')
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildStrokeButton(label: string, value: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.fieldStrokeStyle === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.fieldStrokeStyle === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.fieldStrokeStyle === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        this.fieldStrokeStyle = value
        this.emit({ strokeStyle: value as 'solid' | 'dashed' | 'dotted' })
      })
  }

  @Builder
  private buildFontWeightRow() {
    Row() {
      Text('字重')
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      Row({ space: 8 }) {
        this.buildWeightButton('常规', 'normal')
        this.buildWeightButton('加粗', 'bold')
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildWeightButton(label: string, value: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.fieldFontWeight === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.fieldFontWeight === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.fieldFontWeight === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        this.fieldFontWeight = value
        this.emit({
          fontWeight: value as 'normal' | 'bold',
          bold: value === 'bold'
        })
      })
  }

  @Builder
  private buildFontStyleRow() {
    Row() {
      Text('字形')
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      Row({ space: 8 }) {
        this.buildStyleButton2('正常', 'normal')
        this.buildStyleButton2('斜体', 'italic')
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildStyleButton2(label: string, value: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.fieldFontStyle === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.fieldFontStyle === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.fieldFontStyle === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        this.fieldFontStyle = value
        this.emit({
          fontStyle: value as 'normal' | 'italic',
          italic: value === 'italic'
        })
      })
  }

  @Builder
  private buildTextAlignRow() {
    Row() {
      Text('对齐')
        .fontSize(14)
        .fontColor('#4E5969')
        .width(110)
      Row({ space: 8 }) {
        this.buildAlignButton('左', 'left')
        this.buildAlignButton('中', 'center')
        this.buildAlignButton('右', 'right')
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private buildAlignButton(label: string, value: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.fieldTextAlign === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.fieldTextAlign === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.fieldTextAlign === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        this.fieldTextAlign = value
        this.emit({ textAlign: value as 'left' | 'center' | 'right' })
      })
  }
}
