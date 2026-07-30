// model/OfdTypes.ets

// ============================================================
// 1. 元素类型枚举
// ============================================================

/**
 * 正文元素类型
 */
export type ElementType =
  // 文档内容元素（大写，OFD 原始类型）
  | 'TEXT' | 'IMAGE' | 'PATH' | 'SEAL' | 'OTHER'
  // 几何图形元素（小写，编辑器绘制类型）
  | 'path' | 'line' | 'rect' | 'ellipse' | 'circle' | 'arc' | 'polyline' | 'polygon' | 'text'

/**
 * 路径点坐标（单位 mm）
 */
export interface Point {
  x: number
  y: number
}

/**
 * 批注类型（13 种）
 */
export type AnnotationType =
  | 'HIGHLIGHT'    // 高亮
    | 'UNDERLINE'    // 下划线
    | 'SQUIGGLY'     // 波浪线
    | 'STRIKEOUT'    // 删除线
    | 'REPLACE'      // 替换线
    | 'TEXTBOX'      // 文本框
    | 'STICKYNOTE'   // 便利贴
    | 'ARROW'        // 箭头
    | 'CIRCLE'       // 椭圆
    | 'RECTANGLE'    // 矩形
    | 'FREEHAND'     // 手绘
    | 'STAMP'        // 图章
    | 'LINK'         // 链接

/**
 * 链接动作类型
 */
export type LinkActionType = 'GOTO_PAGE' | 'URI'


// ============================================================
// 2. 核心文档结构
// ============================================================

/**
 * OFD 文档 DTO
 */
export interface OfdDocumentDTO {
  /** 会话 ID，保存时必填 */
  fileId: string
  /** 文档标题 */
  title?: string
  /** 作者 */
  author?: string
  /** 总页数 */
  pageCount: number
  /** 页面列表 */
  pages: PageDTO[]
  /** 书签/大纲（解析时返回） */
  outlines?: OutlineItem[]
  /** 水印（保存时烘焙） */
  watermark?: WatermarkDTO
}


// ============================================================
// 3. 页面结构
// ============================================================

/**
 * 页面 DTO
 */
export interface PageDTO {
  /** 逻辑页序号，0 基 */
  pageIndex: number
  /** 原始页序号，0 基；重排/复制/删页时必填 */
  sourcePageIndex?: number
  /** 客户端唯一标识，用于 ForEach key，避免重排/增删时组件复用错乱 */
  uid?: string
  /** 页宽，单位 mm */
  width: number
  /** 页高，单位 mm */
  height: number
  /** 持久旋转角度：0 | 90 | 180 | 270 */
  rotate?: 0 | 90 | 180 | 270
  /** 正文元素列表 */
  elements: ElementDTO[]
  /** PDF 解析后生成的整页背景图（Base64 PNG/JPEG） */
  pageBackgroundBase64?: string
}


// ============================================================
// 4. 正文元素
// ============================================================

/**
 * 正文元素 DTO
 */
export interface ElementDTO {
  /** 客户端唯一 ID，必须稳定 */
  id: string
  /** 后端 XML 对象 ID，已有元素建议带上，新元素保存后从响应头同步 */
  xmlObjId?: string
  /** 元素类型 */
  type: ElementType
  /** 左上角 x 坐标，单位 mm */
  x: number
  /** 左上角 y 坐标，单位 mm */
  y: number
  /** 宽度，单位 mm */
  width: number
  /** 高度，单位 mm */
  height: number
  /** 旋转角度，度 */
  rotation?: number
  /** 不透明度，0~1，默认 1 */
  opacity?: number
  /** 水平缩放 */
  scaleX?: number
  /** 垂直缩放 */
  scaleY?: number
  ctm?: string
  /** 是否为新插入的元素（保存时标记） */
  isNew?: boolean
  /** 是否被修改（保存时标记） */
  isDirty?: boolean
  /** 是否已删除（保留在数组中） */
  isDeleted?: boolean

  // ============================================================
  // 公共样式属性（适用于几何图形和文本元素）
  // ============================================================

  /** 描边颜色，支持 '#RRGGBB' / '#AARRGGBB' */
  strokeColor?: string
  /** 描边宽度，单位 mm */
  strokeWidth?: number
  /** 填充颜色，支持 '#RRGGBB' / '#AARRGGBB' / 'transparent' */
  fillColor?: string
  /** 描边样式 */
  strokeStyle?: 'solid' | 'dashed' | 'dotted'

  // ============================================================
  // 路径类元素属性（path / line / arc / polyline / polygon / rect / ellipse / circle）
  // ============================================================

  /** 路径点集，单位 mm */
  points?: Point[]
  /** 是否闭合路径（polygon 自动为 true） */
  isClosed?: boolean

  // ===== line 直线 =====
  /** 起点 X，单位 mm */
  x1?: number
  /** 起点 Y，单位 mm */
  y1?: number
  /** 终点 X，单位 mm */
  x2?: number
  /** 终点 Y，单位 mm */
  y2?: number

  // ===== arc 圆弧 & circle 圆形 =====
  /** 圆心 X，单位 mm */
  cx?: number
  /** 圆心 Y，单位 mm */
  cy?: number
  /** 半径，单位 mm（arc/circle 通用） */
  r?: number
  /** 起始角度（弧度） */
  startAngle?: number
  /** 结束角度（弧度） */
  endAngle?: number
  /** 绘制方向：true = 顺时针，false = 逆时针 */
  sweepFlag?: boolean

  // ===== rect 矩形 & ellipse 椭圆 =====
  /** 矩形圆角半径 X，单位 mm */
  rx?: number
  /** 矩形圆角半径 Y，单位 mm */
  ry?: number

  // ============================================================
  // 文本元素扩展属性（text 类型专用）
  // ============================================================

  /** 文本内容（text 类型专用，与 content 字段兼容） */
  textContent?: string
  /** 字体颜色（text 类型专用，与 color 字段兼容） */
  fontColor?: string
  /** 字重 */
  fontWeight?: 'normal' | 'bold'
  /** 字体样式 */
  fontStyle?: 'normal' | 'italic'

  // ============================================================
  // TEXT 特有（OFD 原始文本元素，保留兼容）
  // ============================================================

  content?: string
  fontSize?: number
  color?: string
  fontFamily?: string
  bold?: boolean
  italic?: boolean
  textAlign?: 'left' | 'center' | 'right'
  letterSpacingMm?: number
  lineSpacingMm?: number
  verticalLayout?: boolean
  passwordGrid?: string
  glyphAdvanceMm?: number[]

  // ============================================================
  // IMAGE 特有
  // ============================================================

  resourceId?: string
  imageBase64?: string
  imageUrl?: string
  imageData?: string
  imageContentDirty?: boolean
  originalX?: number
  originalY?: number
  originalWidth?: number
  originalHeight?: number

  // ============================================================
  // PATH 特有（OFD 原始路径元素，保留兼容）
  // ============================================================

  pathData?: string
  pathLocalCoords?: boolean
  /** 描边宽度（OFD 原始字段，推荐使用 strokeWidth） */
  lineWidth?: number
  pathFillEnabled?: boolean
  pathStrokeEnabled?: boolean
  dashPattern?: string
  lineCap?: 'butt' | 'round' | 'square'
  lineJoin?: 'miter' | 'round' | 'bevel'

  // ============================================================
  // SEAL 特有
  // ============================================================
  // 签章元素由后端解析生成，客户端只读
}


// ============================================================
// 5. 批注
// ============================================================

/**
 * 批注 DTO
 */
export interface AnnotationDTO {
  id?: string
  type: AnnotationType
  pageIndex: number
  x: number
  y: number
  width: number
  height: number

  // 样式字段
  color?: string
  opacity?: number
  strokeColor?: string
  lineWidth?: number

  // 文本类批注
  content?: string
  fontSize?: number
  fontColor?: string

  // 手绘 / 波浪线
  pathPoints?: string

  // 图章
  stampBase64?: string

  // 链接
  actionType?: LinkActionType
  targetPageIndex?: number
  uri?: string

  // 其他
  hidden?: boolean
  createdAt?: number
  updatedAt?: number
}


// ============================================================
// 6. 批注讨论回复
// ============================================================

/**
 * 批注讨论回复 DTO
 */
export interface AnnotationReplyDTO {
  id?: string
  annotationId?: string
  author?: string
  content: string
  parentReplyId?: string
  createdAt?: number
  updatedAt?: number
}


// ============================================================
// 7. 水印
// ============================================================

/**
 * 水印 DTO
 */
export interface WatermarkDTO {
  text: string
  fontSize?: number
  color?: string
  opacity?: number
  angle?: number
  tile?: boolean
  gapX?: number
  gapY?: number
  bold?: boolean
}


// ============================================================
// 8. 书签/大纲
// ============================================================

/**
 * 书签项
 */
export interface OutlineItem {
  title: string
  pageIndex: number
  children?: OutlineItem[]
}


// ============================================================
// 9. 签章验证结果
// ============================================================

/**
 * 单个签章信息
 */
export interface SignatureItem {
  id: string
  type: string
  valid: boolean
  sealName?: string
  signDate?: string
  message?: string
}

/**
 * 签章验证结果
 */
export interface SignatureVerifyResult {
  signed: boolean
  count: number
  valid: boolean
  message: string
  signatures: SignatureItem[]
}


// ============================================================
// 10. 保存响应头解析
// ============================================================

/**
 * X-OFD-Element-Sync 响应头解析项
 */
export interface ElementSyncItem {
  pageIndex: number
  id: string
  xmlObjId: string
}


// ============================================================
// 11. PDF 导出
// ============================================================

/**
 * PDF 导出的页面布局项
 */
export interface PdfPageLayout {
  /** 原 PDF 页号，0 基；null = 空白页 */
  sourceIndex: number | null
  /** 空白页宽度，单位 mm */
  widthMm: number
  /** 空白页高度，单位 mm */
  heightMm: number
  /** 旋转角度：0 | 90 | 180 | 270 */
  rotate?: 0 | 90 | 180 | 270
}

/**
 * PDF 导出请求体
 */
export interface PdfExportRequest {
  pages?: PdfPageLayout[]
  annotations?: Record<number, AnnotationDTO[]>
  watermark?: WatermarkDTO
}


// ============================================================
// 12. 拆分请求
// ============================================================

/**
 * OFD 拆分请求体
 */
export interface SplitOfdRequest {
  fileId: string
  splitAfterPage: number
  title?: string
}


// ============================================================
// 13. PDF 页数查询响应
// ============================================================

/**
 * PDF 页数查询响应
 */
export interface PdfPageCountResponse {
  pageCount: number
}


// ============================================================
// 14. 国密签章请求
// ============================================================

/**
 * 国密签章请求参数
 */
export interface SignGmRequest {
  fileUri: string
  fileName?: string
  sealImageUri?: string
  name?: string
  page?: number
  x?: number
  y?: number
  width?: number
  height?: number
}


// ============================================================
// 15. 水印请求
// ============================================================

/**
 * 水印请求参数
 */
export interface WatermarkRequest {
  fileUri: string
  fileName?: string
  text: string
  fontSize?: number
  color?: string
  opacity?: number
  angle?: number
  bold?: boolean
}


// ============================================================
// 16. 提取页面请求
// ============================================================

/**
 * 提取页面请求参数
 */
export interface ExtractPagesRequest {
  fileUri: string
  fileName?: string
  pages: number[]
}


// ============================================================
// 17. OFD 转 PDF 请求
// ============================================================

/**
 * OFD 转 PDF 请求参数
 */
export interface ToPdfRequest {
  fileUri: string
  fileName?: string
  outlines?: OutlineItem[]
}


// ============================================================
// 18. 拆分文件（客户端解析后使用）
// ============================================================

/**
 * OFD 拆分后的单个文件
 */
export interface SplitFile {
  /** 文件名 */
  name: string
  /** 文件数据 */
  data: ArrayBuffer
}

/**
 * 全文搜索结果项
 */
export interface SearchResult {
  /** 匹配项所在页索引 */
  pageIndex: number
  /** 匹配项所属元素 ID */
  elementId: string
  /** 匹配的完整文本 */
  text: string
  /** 匹配起始位置（字符索引） */
  matchStart: number
  /** 匹配结束位置（字符索引） */
  matchEnd: number
}
