// store/AppState.ets

import { OfdDocumentDTO, PageDTO, AnnotationDTO, OutlineItem, ElementDTO, ElementSyncItem } from '../model/OfdTypes'
import { generateId } from '../utils/FileUtil'

interface ElementSearchResult {
  element: ElementDTO
  pageIndex: number
  elementIndex: number
}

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

  // ===== 元素编辑状态 =====
  selectedElementId: string | undefined = undefined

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
    this.selectedElementId = undefined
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

  // ===== 从当前状态构建 OfdDocumentDTO（用于调用 /save） =====

  /**
   * 根据当前 AppState 中的 pages/fileId/title/outlines 构建 OfdDocumentDTO。
   *
   * 关键处理：
   * 1. 过滤掉 pageBackgroundBase64（客户端渲染专用，体积巨大）
   * 2. 过滤掉后端不支持的客户端专有字段（开发时新增的几何图形/新文本体系字段）
   * 3. 同步客户端字段值到后端对应字段（textContent→content, fontColor→color 等）
   */
  buildDocument(): OfdDocumentDTO {
    const pagesCopy: PageDTO[] = this.pages.map((page: PageDTO) => {
      const pageCopy: PageDTO = {
        pageIndex: page.pageIndex,
        width: page.width,
        height: page.height,
        elements: page.elements ? page.elements.map((el: ElementDTO) => {
          return this.buildSaveElement(el)
        }) : []
      }
      if (page.sourcePageIndex !== undefined) {
        pageCopy.sourcePageIndex = page.sourcePageIndex
      }
      if (page.rotate !== undefined) {
        pageCopy.rotate = page.rotate
      }
      return pageCopy
    })

    const doc: OfdDocumentDTO = {
      fileId: this.fileId,
      title: this.title,
      pageCount: this.pages.length,
      pages: pagesCopy,
      outlines: this.outlines
    }
    return doc
  }

  /**
   * 将客户端 ElementDTO 转换为后端期望的元素格式。
   *
   * 使用白名单方式：只保留后端期望的字段，过滤掉开发时新增的客户端专有字段。
   * 同时同步客户端字段值到后端对应字段（textContent→content, fontColor→color 等）。
   */
  private buildSaveElement(el: ElementDTO): ElementDTO {
    // 深拷贝元素作为源数据
    const src: Record<string, Object> = JSON.parse(JSON.stringify(el)) as Record<string, Object>

    // 同步客户端字段到后端字段（确保编辑值不丢失）
    if (src['textContent'] !== undefined && src['textContent'] !== null) {
      src['content'] = src['textContent']
    }
    if (src['fontColor'] !== undefined && src['fontColor'] !== null) {
      src['color'] = src['fontColor']
    }
    if (src['fontWeight'] !== undefined && src['fontWeight'] !== null) {
      src['bold'] = (src['fontWeight'] === 'bold')
    }
    if (src['fontStyle'] !== undefined && src['fontStyle'] !== null) {
      src['italic'] = (src['fontStyle'] === 'italic')
    }
    if (src['strokeWidth'] !== undefined && src['strokeWidth'] !== null) {
      if (src['lineWidth'] === undefined || src['lineWidth'] === null) {
        src['lineWidth'] = src['strokeWidth']
      }
    }

    // 后端期望的字段白名单（来自 /parse 返回的 50 个字段）
    const backendFields: string[] = [
      'id', 'xmlObjId', 'type', 'x', 'y', 'width', 'height', 'ctm',
      'content', 'fontSize', 'color', 'fontFamily', 'bold', 'italic',
      'verticalLayout', 'passwordGrid', 'glyphAdvanceMm', 'textAlign',
      'letterSpacingMm', 'lineSpacingMm', 'rotation', 'scaleX', 'scaleY',
      'pathData', 'fillColor', 'strokeColor', 'lineWidth',
      'pathFillEnabled', 'pathStrokeEnabled', 'pathLocalCoords',
      'dashPattern', 'lineCap', 'lineJoin',
      'resourceId', 'imageBase64', 'imageUrl', 'imageData',
      'isNew', 'isDirty', 'isDeleted', 'imageContentDirty',
      'originalX', 'originalY', 'originalWidth', 'originalHeight',
      'originalRotation', 'originalContent', 'originalFontSize',
      'originalColor', 'originalFontSizeOverridden'
    ]

    // 只保留白名单中存在的字段
    const result: Record<string, Object> = {}
    for (let i = 0; i < backendFields.length; i++) {
      const key: string = backendFields[i]
      if (src[key] !== undefined && src[key] !== null) {
        result[key] = src[key]
      }
    }

    // 通过 JSON 序列化/反序列化安全转换为 ElementDTO 类型
    return JSON.parse(JSON.stringify(result)) as ElementDTO
  }

  /**
   * 应用保存响应中的元素同步信息，更新元素的 xmlObjId。
   * @param syncItems 保存响应头 X-OFD-Element-Sync 解析结果
   */
  applyElementSync(syncItems: ElementSyncItem[]): void {
    if (!syncItems || syncItems.length === 0) {
      return
    }
    syncItems.forEach((item: ElementSyncItem) => {
      if (item.pageIndex < 0 || item.pageIndex >= this.pages.length) {
        console.warn('[AppState] applyElementSync: 页索引越界 ' + String(item.pageIndex))
        return
      }
      const page: PageDTO = this.pages[item.pageIndex]
      if (!page || !page.elements) {
        return
      }
      const el: ElementDTO | undefined =
        page.elements.find((e: ElementDTO) => e.id === item.id)
      if (el) {
        el.xmlObjId = item.xmlObjId
        console.info('[AppState] applyElementSync: 元素 ' + item.id + ' -> xmlObjId ' + item.xmlObjId)
      }
    })
  }

  /**
   * 清除所有元素的 isDirty/isNew 标记（保存成功后调用）。
   */
  clearElementDirtyFlags(): void {
    this.pages.forEach(page => {
      if (page && page.elements) {
        page.elements.forEach(el => {
          el.isDirty = false
          el.isNew = false
        })
      }
    })
  }

  /**
   * 检查是否存在未保存的元素编辑（isDirty 或 isNew）。
   */
  hasUnsavedElementEdits(): boolean {
    for (let i = 0; i < this.pages.length; i++) {
      const page = this.pages[i]
      if (!page || !page.elements) {
        continue
      }
      for (let j = 0; j < page.elements.length; j++) {
        const el = page.elements[j]
        if (el.isDirty || el.isNew) {
          return true
        }
      }
    }
    return false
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
      const page = this.pages[index]
      if (page && page.elements && this.selectedElementId) {
        const hasSelected = page.elements.some((el: ElementDTO) => el.id === this.selectedElementId)
        if (hasSelected) {
          this.selectedElementId = undefined
        }
      }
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

  // ===== 元素操作 =====

  /**
   * 在所有页面中查找指定 ID 的元素
   */
  findElementById(elementId: string): ElementSearchResult | null {
    if (!elementId) {
      return null
    }
    for (let pageIdx = 0; pageIdx < this.pages.length; pageIdx++) {
      const page = this.pages[pageIdx]
      if (!page.elements) {
        continue
      }
      const elIdx = page.elements.findIndex((el: ElementDTO) => el.id === elementId)
      if (elIdx !== -1) {
        const result: ElementSearchResult = {
          element: page.elements[elIdx],
          pageIndex: pageIdx,
          elementIndex: elIdx
        }
        return result
      }
    }
    return null
  }

  /**
   * 设置当前选中的元素
   */
  setSelectedElement(elementId: string | undefined): void {
    this.selectedElementId = elementId
  }

  /**
   * 清除当前选中的元素
   */
  clearSelectedElement(): void {
    this.selectedElementId = undefined
  }

  /**
   * 获取当前选中的元素对象
   */
  getSelectedElement(): ElementDTO | null {
    if (!this.selectedElementId) {
      return null
    }
    const result = this.findElementById(this.selectedElementId)
    return result ? result.element : null
  }

  /**
   * 根据元素 ID 更新指定元素的属性（部分更新）
   */
  updateElement(elementId: string, updates: Partial<ElementDTO>): void {
    if (!elementId || !updates) {
      console.warn('[AppState] updateElement: 无效的参数')
      return
    }
    const found = this.findElementById(elementId)
    if (!found) {
      console.warn('[AppState] updateElement: 未找到元素', elementId)
      return
    }
    const el = found.element
    if (updates.x !== undefined) { el.x = updates.x }
    if (updates.y !== undefined) { el.y = updates.y }
    if (updates.width !== undefined) { el.width = updates.width }
    if (updates.height !== undefined) { el.height = updates.height }
    if (updates.rotation !== undefined) { el.rotation = updates.rotation }
    if (updates.opacity !== undefined) { el.opacity = updates.opacity }
    if (updates.scaleX !== undefined) { el.scaleX = updates.scaleX }
    if (updates.scaleY !== undefined) { el.scaleY = updates.scaleY }
    if (updates.strokeColor !== undefined) { el.strokeColor = updates.strokeColor }
    if (updates.strokeWidth !== undefined) {
      el.strokeWidth = updates.strokeWidth
      el.lineWidth = updates.strokeWidth
    }
    if (updates.fillColor !== undefined) { el.fillColor = updates.fillColor }
    if (updates.strokeStyle !== undefined) { el.strokeStyle = updates.strokeStyle }
    if (updates.textContent !== undefined) { el.textContent = updates.textContent }
    if (updates.fontColor !== undefined) { el.fontColor = updates.fontColor }
    if (updates.fontWeight !== undefined) { el.fontWeight = updates.fontWeight }
    if (updates.fontStyle !== undefined) { el.fontStyle = updates.fontStyle }
    if (updates.bold !== undefined) { el.bold = updates.bold }
    if (updates.italic !== undefined) { el.italic = updates.italic }
    if (updates.content !== undefined) { el.content = updates.content }
    if (updates.fontSize !== undefined) { el.fontSize = updates.fontSize }
    if (updates.color !== undefined) { el.color = updates.color }
    if (updates.fontFamily !== undefined) { el.fontFamily = updates.fontFamily }
    if (updates.textAlign !== undefined) { el.textAlign = updates.textAlign }
    if (updates.letterSpacingMm !== undefined) { el.letterSpacingMm = updates.letterSpacingMm }
    if (updates.lineSpacingMm !== undefined) { el.lineSpacingMm = updates.lineSpacingMm }
    el.isDirty = true
    console.info('[AppState] updateElement: 已更新元素', elementId)
  }

  /**
   * 根据元素 ID 从状态中移除指定元素
   */
  deleteElement(elementId: string): void {
    if (!elementId) {
      console.warn('[AppState] deleteElement: 无效的元素 ID')
      return
    }
    const found = this.findElementById(elementId)
    if (!found) {
      console.warn('[AppState] deleteElement: 未找到元素', elementId)
      return
    }
    const pageElements = this.pages[found.pageIndex].elements
    pageElements.splice(found.elementIndex, 1)
    if (this.selectedElementId === elementId) {
      this.selectedElementId = undefined
    }
    console.info('[AppState] deleteElement: 已删除元素', elementId)
  }

  /**
   * 复制指定 ID 的元素，生成新的唯一 ID
   */
  duplicateElement(elementId: string): string {
    if (!elementId) {
      console.warn('[AppState] duplicateElement: 无效的元素 ID')
      return ''
    }
    const found = this.findElementById(elementId)
    if (!found) {
      console.warn('[AppState] duplicateElement: 未找到元素', elementId)
      return ''
    }
    const newId = generateId()
    const cloned = AppState.cloneElement(found.element, newId)
    cloned.isNew = true
    cloned.isDirty = true
    const pageElements = this.pages[found.pageIndex].elements
    pageElements.splice(found.elementIndex + 1, 0, cloned)
    this.selectedElementId = newId
    console.info('[AppState] duplicateElement: 已复制元素', elementId, '→', newId)
    return newId
  }

  /**
   * 调整元素在层级中的位置
   */
  moveElementLayer(elementId: string, direction: 'up' | 'down'): void {
    if (!elementId) {
      console.warn('[AppState] moveElementLayer: 无效的元素 ID')
      return
    }
    const found = this.findElementById(elementId)
    if (!found) {
      console.warn('[AppState] moveElementLayer: 未找到元素', elementId)
      return
    }
    const pageElements = this.pages[found.pageIndex].elements
    const currentIdx = found.elementIndex

    if (direction === 'up') {
      if (currentIdx < pageElements.length - 1) {
        const moved = pageElements.splice(currentIdx, 1)[0]
        pageElements.splice(currentIdx + 1, 0, moved)
        console.info('[AppState] moveElementLayer: 元素', elementId, '上移一层')
      } else {
        console.info('[AppState] moveElementLayer: 元素已在最上层')
      }
    } else if (direction === 'down') {
      if (currentIdx > 0) {
        const moved = pageElements.splice(currentIdx, 1)[0]
        pageElements.splice(currentIdx - 1, 0, moved)
        console.info('[AppState] moveElementLayer: 元素', elementId, '下移一层')
      } else {
        console.info('[AppState] moveElementLayer: 元素已在最下层')
      }
    }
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
