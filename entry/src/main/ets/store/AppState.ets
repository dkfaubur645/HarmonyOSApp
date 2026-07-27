// store/AppState.ets

import { OfdDocumentDTO, PageDTO, AnnotationDTO, OutlineItem } from '../model/OfdTypes'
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
    }
  }

  getPageCount(): number {
    return this.pages.length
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
