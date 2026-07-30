// components/ElementEditToolbar.ets

import { ElementDTO } from '../model/OfdTypes'

@Component
export struct ElementEditToolbar {
  @Prop element?: ElementDTO

  onElementPropertyChange?: (elementId: string) => void

  // ============================================================
  // 辅助方法
  // ============================================================

  private isShapeElement(el?: ElementDTO): boolean {
    if (!el) return false
    const t: string = el.type
    return t === 'rect' || t === 'ellipse' || t === 'circle' ||
      t === 'polygon' || t === 'polyline' || t === 'path' ||
      t === 'line' || t === 'arc'
  }

  private isTextElement(el?: ElementDTO): boolean {
    if (!el) return false
    const t: string = el.type
    return t === 'text' || t === 'TEXT'
  }

  private getTextAlign(el?: ElementDTO): string {
    if (!el) return 'left'
    return el.textAlign || 'left'
  }

  private getTypeName(type: string): string {
    switch (type) {
      case 'rect': return '矩形'
      case 'ellipse': return '椭圆'
      case 'circle': return '圆形'
      case 'polygon': return '多边形'
      case 'polyline': return '折线'
      case 'path': return '路径'
      case 'line': return '直线'
      case 'arc': return '弧线'
      case 'text':
      case 'TEXT': return '文本'
      case 'IMAGE': return '图片'
      case 'SEAL': return '签章'
      default: return '元素'
    }
  }

  private getStrokeStyle(el?: ElementDTO): string {
    return el?.strokeStyle || 'solid'
  }

  private getFontWeight(el?: ElementDTO): string {
    return el?.fontWeight || 'normal'
  }

  private getFontStyle(el?: ElementDTO): string {
    return el?.fontStyle || 'normal'
  }

  private notifyChange(): void {
    if (this.element && this.onElementPropertyChange) {
      this.onElementPropertyChange(this.element.id)
    }
  }

  // ✅ 使用具体类型替代 any
  private updateNumberField(key: 'x' | 'y' | 'width' | 'height' | 'strokeWidth' | 'fontSize' | 'letterSpacingMm' | 'lineSpacingMm', value: string): void {
    if (!this.element) return
    const num: number = parseFloat(value)
    if (isNaN(num)) return
    if (key === 'width' || key === 'height' || key === 'fontSize') {
      if (num <= 0) return
    }
    if (key === 'strokeWidth' || key === 'letterSpacingMm' || key === 'lineSpacingMm') {
      if (num < 0) return
    }
    // ✅ 直接赋值，不使用索引访问
    switch (key) {
      case 'x':
        this.element.x = num
        break
      case 'y':
        this.element.y = num
        break
      case 'width':
        this.element.width = num
        break
      case 'height':
        this.element.height = num
        break
      case 'strokeWidth':
        this.element.strokeWidth = num
        break
      case 'fontSize':
        this.element.fontSize = num
        break
      case 'letterSpacingMm':
        this.element.letterSpacingMm = num
        break
      case 'lineSpacingMm':
        this.element.lineSpacingMm = num
        break
    }
    this.notifyChange()
  }

  private updateTextField(key: 'strokeColor' | 'fillColor' | 'fontColor' | 'color' | 'fontFamily' | 'textContent' | 'content', value: string): void {
    if (!this.element) return
    switch (key) {
      case 'strokeColor':
        this.element.strokeColor = value
        break
      case 'fillColor':
        this.element.fillColor = value
        break
      case 'fontColor':
        this.element.fontColor = value
        break
      case 'color':
        this.element.color = value
        break
      case 'fontFamily':
        this.element.fontFamily = value
        break
      case 'textContent':
        this.element.textContent = value
        break
      case 'content':
        this.element.content = value
        break
    }
    this.notifyChange()
  }

  // ============================================================
  // Build
  // ============================================================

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
        // ---- 位置与尺寸 ----
        this.buildSectionTitle('位置与尺寸')

        this.buildNumberRow(
          'X (mm)',
          this.element ? this.element.x.toFixed(2) : '0',
          (v: string) => { this.updateNumberField('x', v) }
        )

        this.buildNumberRow(
          'Y (mm)',
          this.element ? this.element.y.toFixed(2) : '0',
          (v: string) => { this.updateNumberField('y', v) }
        )

        this.buildNumberRow(
          '宽 (mm)',
          this.element ? this.element.width.toFixed(2) : '0',
          (v: string) => { this.updateNumberField('width', v) }
        )

        this.buildNumberRow(
          '高 (mm)',
          this.element ? this.element.height.toFixed(2) : '0',
          (v: string) => { this.updateNumberField('height', v) }
        )

        // ---- 形状元素 ----
        // ✅ 使用 if 语句但要放在 @Builder 外部或使用条件渲染
        if (this.isShapeElement(this.element)) {
          this.buildShapeSection()
        }

        // ---- 文本元素 ----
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

  // ============================================================
  // ✅ 拆分为独立的 @Builder，避免 if 语句在 @Builder 中
  // ============================================================

  @Builder
  private buildShapeSection() {
    this.buildSectionTitle('描边')

    this.buildTextRow(
      '描边颜色',
      this.element && this.element.strokeColor ? this.element.strokeColor : '#333333',
      (v: string) => { this.updateTextField('strokeColor', v) }
    )

    this.buildNumberRow(
      '描边宽度 (mm)',
      this.element && this.element.strokeWidth ? this.element.strokeWidth.toFixed(2) : '1',
      (v: string) => { this.updateNumberField('strokeWidth', v) }
    )

    this.buildStrokeStyleRow()

    this.buildSectionTitle('填充')
    this.buildTextRow(
      '填充颜色',
      this.element && this.element.fillColor ? this.element.fillColor : 'transparent',
      (v: string) => { this.updateTextField('fillColor', v) }
    )
  }

  @Builder
  private buildTextSection() {
    this.buildSectionTitle('文本')

    this.buildTextRow(
      '文本内容',
      this.element && this.element.textContent ? this.element.textContent :
        (this.element && this.element.content ? this.element.content : ''),
      (v: string) => {
        this.updateTextField('textContent', v)
        this.updateTextField('content', v)
      }
    )

    this.buildNumberRow(
      '字号 (mm)',
      this.element && this.element.fontSize ? this.element.fontSize.toFixed(2) : '4',
      (v: string) => { this.updateNumberField('fontSize', v) }
    )

    this.buildTextRow(
      '字体颜色',
      this.element && this.element.fontColor ? this.element.fontColor :
        (this.element && this.element.color ? this.element.color : '#333333'),
      (v: string) => {
        this.updateTextField('fontColor', v)
        this.updateTextField('color', v)
      }
    )

    this.buildTextRow(
      '字体',
      this.element && this.element.fontFamily ? this.element.fontFamily : '宋体',
      (v: string) => { this.updateTextField('fontFamily', v) }
    )

    this.buildFontWeightRow()
    this.buildFontStyleRow()
    this.buildTextAlignRow()

    this.buildNumberRow(
      '字间距 (mm)',
      this.element && this.element.letterSpacingMm ? this.element.letterSpacingMm.toFixed(2) : '0',
      (v: string) => { this.updateNumberField('letterSpacingMm', v) }
    )

    this.buildNumberRow(
      '行距 (mm)',
      this.element && this.element.lineSpacingMm ? this.element.lineSpacingMm.toFixed(2) : '0',
      (v: string) => { this.updateNumberField('lineSpacingMm', v) }
    )
  }

  // ============================================================
  // @Builder: 辅助组件
  // ============================================================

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
      .fontColor(this.getStrokeStyle(this.element) === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.getStrokeStyle(this.element) === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.getStrokeStyle(this.element) === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        if (this.element) {
          this.element.strokeStyle = value as 'solid' | 'dashed' | 'dotted'
          this.notifyChange()
        }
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
      .fontColor(this.getFontWeight(this.element) === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.getFontWeight(this.element) === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.getFontWeight(this.element) === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        if (this.element) {
          this.element.fontWeight = value as 'normal' | 'bold'
          this.notifyChange()
        }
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
      .fontColor(this.getFontStyle(this.element) === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.getFontStyle(this.element) === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.getFontStyle(this.element) === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        if (this.element) {
          this.element.fontStyle = value as 'normal' | 'italic'
          this.notifyChange()
        }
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
      .fontColor(this.getTextAlign(this.element) === value ? '#E86F17' : '#4E5969')
      .fontWeight(this.getTextAlign(this.element) === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(this.getTextAlign(this.element) === value ? '#FFF3E8' : '#F7F8FA')
      .borderRadius(6)
      .onClick(() => {
        if (this.element) {
          this.element.textAlign = value as 'left' | 'center' | 'right'
          this.notifyChange()
        }
      })
  }
}