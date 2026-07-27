// store/AppState.ets

import { OfdDocumentDTO, PageDTO, AnnotationDTO, OutlineItem, ElementDTO } from '../model/OfdTypes'
import { generateId } from '../utils/FileUtil'

export class AppState {
  private static instance: AppState

  // ===== 文档状态 =====
  fileId: string = ''
  title: string = '未命名'
  pages: PageDTO[] = []
  outlines: OutlineItem[] = []
  documentType: 'OFD' | 'PDF' = 'OFD'
  sourceFileUri: string = ''
  pdfBase64: string = ''

  // ===== 批注状态 =====
  annotations: Record<number, AnnotationDTO[]> = {}

  // ===== 阅读状态 =====
  currentPageIndex: number = 0
  currentOutlineIndex: number = -1

  // ===== UI 状态 =====
  isLoading: boolean = false
  errorMessage: string = ''

  private constructor() {
    // 私有构造函数，确保单例
  }

  public static getInstance(): AppState {
    if (!AppState.instance) {
      AppState.instance = new AppState()
    }
    return AppState.instance
  }

  // ===== 重置文档 =====
  resetDocument(): void {
    this.fileId = ''
    this.title = '未命名'
    this.pages = []
    this.outlines = []
    this.documentType = 'OFD'
    this.sourceFileUri = ''
    this.pdfBase64 = ''
    this.annotations = {}
    this.currentPageIndex = 0
    this.currentOutlineIndex = -1
    this.errorMessage = ''
  }

  // ===== 设置文档 =====
  // store/AppState.ets 中的 setDocument 方法

  setDocument(doc: OfdDocumentDTO): void {
    // ✅ 防御性检查
    if (!doc || typeof doc !== 'object') {
      console.error('[AppState] 无效的文档数据:', doc)
      return
    }

    this.fileId = doc.fileId || ''
    this.title = doc.title || '未命名'
    this.pages = doc.pages || []   // ✅ 确保 pages 至少是空数组
    this.outlines = doc.outlines || []

    // 确保每个元素都有 id
    this.pages.forEach(page => {
      if (page && page.elements) {
        page.elements.forEach(el => {
          if (!el.id) {
            el.id = generateId()
          }
        })
      }
    })
  }
  // ===== 页面操作 =====
  getCurrentPage(): PageDTO | undefined {
    if (this.pages.length === 0) {
      return undefined
    }
    if (this.currentPageIndex >= this.pages.length) {
      this.currentPageIndex = this.pages.length - 1
    }
    return this.pages[this.currentPageIndex]
  }

  goToPage(index: number): void {
    if (index >= 0 && index < this.pages.length) {
      this.currentPageIndex = index
      this.updateCurrentOutlineIndex(index)
    }
  }

  getPageCount(): number {
    return this.pages.length
  }

  reorderPages(from: number, to: number): void {
    if (from < 0 || from >= this.pages.length || to < 0 || to >= this.pages.length) {
      return
    }
    const movedPage: PageDTO = this.pages.splice(from, 1)[0]
    movedPage.sourcePageIndex = from
    this.pages.splice(to, 0, movedPage)

    for (let i = 0; i < this.pages.length; i++) {
      this.pages[i].pageIndex = i
    }

    if (this.currentPageIndex === from) {
      this.currentPageIndex = to
    } else if (from < this.currentPageIndex && to >= this.currentPageIndex) {
      this.currentPageIndex--
    } else if (from > this.currentPageIndex && to <= this.currentPageIndex) {
      this.currentPageIndex++
    }

    console.info('[AppState] 页面重排: 从', from, '到', to, ', 当前页:', this.currentPageIndex)
  }

  setPages(pages: PageDTO[]): void {
    this.pages = pages
  }

  addPage(insertIndex: number): PageDTO {
    const newPage: PageDTO = {
      pageIndex: insertIndex,
      width: 210,
      height: 297,
      elements: []
    }
    this.pages.splice(insertIndex, 0, newPage)
    for (let i = 0; i < this.pages.length; i++) {
      this.pages[i].pageIndex = i
    }
    console.info('[AppState] 添加空白页在位置:', insertIndex)
    return newPage
  }

  copyPage(index: number): PageDTO {
    const sourcePage: PageDTO = this.pages[index]
    const copyElements: ElementDTO[] = sourcePage.elements.map((el: ElementDTO): ElementDTO => {
      return AppState.cloneElement(el, el.id + '_copy_' + Date.now())
    })
    const copy: PageDTO = {
      pageIndex: index + 1,
      sourcePageIndex: index,
      width: sourcePage.width,
      height: sourcePage.height,
      elements: copyElements
    }
    this.pages.splice(index + 1, 0, copy)
    for (let i = 0; i < this.pages.length; i++) {
      this.pages[i].pageIndex = i
    }
    console.info('[AppState] 复制页面:', index)
    return copy
  }

  deletePages(indices: number[]): void {
    const sortedIndices: number[] = [...indices].sort((a: number, b: number) => b - a)
    for (const index of sortedIndices) {
      this.pages.splice(index, 1)
    }
    if (this.pages.length === 0) {
      this.pages.push({
        pageIndex: 0,
        width: 210,
        height: 297,
        elements: []
      })
    }
    for (let i = 0; i < this.pages.length; i++) {
      this.pages[i].pageIndex = i
    }
    if (this.currentPageIndex >= this.pages.length) {
      this.currentPageIndex = this.pages.length - 1
    }
    console.info('[AppState] 删除页面:', sortedIndices)
  }

  cloneElements(elements: ElementDTO[]): ElementDTO[] {
    return elements.map((el: ElementDTO): ElementDTO => {
      return AppState.cloneElement(el, el.id + '_copy_' + Date.now())
    })
  }

  static cloneElement(source: ElementDTO, newId: string): ElementDTO {
    const clone: ElementDTO = {
      id: newId,
      type: source.type,
      x: source.x,
      y: source.y,
      width: source.width,
      height: source.height
    }
    if (source.xmlObjId !== undefined) { clone.xmlObjId = source.xmlObjId }
    if (source.rotation !== undefined) { clone.rotation = source.rotation }
    if (source.scaleX !== undefined) { clone.scaleX = source.scaleX }
    if (source.scaleY !== undefined) { clone.scaleY = source.scaleY }
    if (source.isNew !== undefined) { clone.isNew = source.isNew }
    if (source.isDirty !== undefined) { clone.isDirty = source.isDirty }
    if (source.isDeleted !== undefined) { clone.isDeleted = source.isDeleted }

    // TEXT specific
    if (source.content !== undefined) { clone.content = source.content }
    if (source.fontSize !== undefined) { clone.fontSize = source.fontSize }
    if (source.color !== undefined) { clone.color = source.color }
    if (source.fontFamily !== undefined) { clone.fontFamily = source.fontFamily }
    if (source.bold !== undefined) { clone.bold = source.bold }
    if (source.italic !== undefined) { clone.italic = source.italic }
    if (source.textAlign !== undefined) { clone.textAlign = source.textAlign }
    if (source.letterSpacingMm !== undefined) { clone.letterSpacingMm = source.letterSpacingMm }
    if (source.lineSpacingMm !== undefined) { clone.lineSpacingMm = source.lineSpacingMm }
    if (source.verticalLayout !== undefined) { clone.verticalLayout = source.verticalLayout }

    // IMAGE specific
    if (source.resourceId !== undefined) { clone.resourceId = source.resourceId }
    if (source.imageBase64 !== undefined) { clone.imageBase64 = source.imageBase64 }
    if (source.imageUrl !== undefined) { clone.imageUrl = source.imageUrl }
    if (source.imageContentDirty !== undefined) { clone.imageContentDirty = source.imageContentDirty }

    // PATH specific
    if (source.pathData !== undefined) { clone.pathData = source.pathData }
    if (source.pathLocalCoords !== undefined) { clone.pathLocalCoords = source.pathLocalCoords }
    if (source.fillColor !== undefined) { clone.fillColor = source.fillColor }
    if (source.strokeColor !== undefined) { clone.strokeColor = source.strokeColor }
    if (source.lineWidth !== undefined) { clone.lineWidth = source.lineWidth }
    if (source.pathFillEnabled !== undefined) { clone.pathFillEnabled = source.pathFillEnabled }
    if (source.pathStrokeEnabled !== undefined) { clone.pathStrokeEnabled = source.pathStrokeEnabled }
    if (source.dashPattern !== undefined) { clone.dashPattern = source.dashPattern }
    if (source.lineCap !== undefined) { clone.lineCap = source.lineCap }
    if (source.lineJoin !== undefined) { clone.lineJoin = source.lineJoin }

    return clone
  }

  // ===== 大纲操作 =====
  getOutlines(): OutlineItem[] {
    return this.outlines || []
  }

  setOutlines(outlines: OutlineItem[]): void {
    this.outlines = outlines || []
  }

  updateCurrentOutlineIndex(pageIndex: number): void {
    const outlines = this.flattenOutlines(this.outlines)
    let closestIndex = -1
    for (let i = outlines.length - 1; i >= 0; i--) {
      if (outlines[i].pageIndex <= pageIndex) {
        closestIndex = i
        break
      }
    }
    this.currentOutlineIndex = closestIndex
  }

  private flattenOutlines(outlines: OutlineItem[], result: OutlineItem[] = []): OutlineItem[] {
    for (const item of outlines) {
      result.push(item)
      if (item.children && item.children.length > 0) {
        this.flattenOutlines(item.children, result)
      }
    }
    return result
  }

  // ===== 批注操作 =====
  getAnnotations(pageIndex: number): AnnotationDTO[] {
    return this.annotations[pageIndex] || []
  }

  setAnnotations(anns: Record<number, AnnotationDTO[]>): void {
    this.annotations = anns
  }

  addAnnotation(ann: AnnotationDTO): void {
    const pageIdx: number = ann.pageIndex
    if (!this.annotations[pageIdx]) {
      this.annotations[pageIdx] = []
    }
    this.annotations[pageIdx].push(ann)
  }

  removeAnnotation(annotationId: string, pageIndex: number): void {
    const list: AnnotationDTO[] | undefined = this.annotations[pageIndex]
    if (list) {
      this.annotations[pageIndex] = list.filter(a => a.id !== annotationId)
    }
  }

  updateAnnotation(ann: AnnotationDTO): void {
    const list: AnnotationDTO[] | undefined = this.annotations[ann.pageIndex]
    if (list) {
      const idx: number = list.findIndex(a => a.id === ann.id)
      if (idx !== -1) {
        list[idx] = ann
      }
    }
  }

  // ===== 加载状态 =====
  setLoading(loading: boolean): void {
    this.isLoading = loading
  }

  setError(message: string): void {
    this.errorMessage = message
  }

  clearError(): void {
    this.errorMessage = ''
  }
}

function goToPage(index: undefined, number: undefined) {
  throw new Error('Function not implemented.')
}
