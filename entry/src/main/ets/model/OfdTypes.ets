// model/OfdTypes.ets
// ============================================================
// 1. 元素类型枚举
// ============================================================
/**
 * 正文元素类型
 */
export type ElementType = 'TEXT' | 'IMAGE' | 'PATH' | 'SEAL' | 'OTHER'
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
// 对应 API 文档 4.1 节
// ============================================================
/**
 * OFD 文档 DTO
 * POST /parse 和 POST /merge 的响应，POST /save 的请求体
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
  /** 页宽，单位 mm */
  width: number
  /** 页高，单位 mm */
  height: number
  /** 持久旋转角度：0 | 90 | 180 | 270 */
  rotate?: 0 | 90 | 180 | 270
  /** 正文元素列表 */
  elements: ElementDTO[]
}

// ============================================================
// 4. 正文元素
// ============================================================

/**
 * 正文元素 DTO
 * 通用字段 + 各类型特有字段
 */
export interface ElementDTO {
  // ----- 通用字段 -----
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
  /** 水平缩放 */
  scaleX?: number
  /** 垂直缩放 */
  scaleY?: number
  /** 是否为新插入的元素（保存时标记） */
  isNew?: boolean
  /** 是否被修改（保存时标记） */
  isDirty?: boolean
  /** 是否已删除（保留在数组中） */
  isDeleted?: boolean

  // ----- TEXT 特有（type === 'TEXT'） -----
  /** 文本内容 */
  content?: string
  /** 字号，单位 mm */
  fontSize?: number
  /** 颜色，格式 #RRGGBB */
  color?: string
  /** 字体名称 */
  fontFamily?: string
  /** 是否加粗 */
  bold?: boolean
  /** 是否斜体 */
  italic?: boolean
  /** 对齐方式：left | center | right */
  textAlign?: 'left' | 'center' | 'right'
  /** 字符间距，单位 mm */
  letterSpacingMm?: number
  /** 行间距，单位 mm */
  lineSpacingMm?: number
  /** 是否竖排 */
  verticalLayout?: boolean

  // ----- IMAGE 特有（type === 'IMAGE'） -----
  /** 资源 ID */
  resourceId?: string
  /** Base64 编码的图片数据（可能很大） */
  imageBase64?: string
  /** 图片 URL */
  imageUrl?: string
  /** 图片内容是否被修改 */
  imageContentDirty?: boolean

  // ----- PATH 特有（type === 'PATH'） -----
  /** SVG path 的 d 字符串，如 "M 0 0 L 50 0 L 50 30 Z" */
  pathData?: string
  /** 坐标是否相对于 (x, y)，新绘 PATH 为 true */
  pathLocalCoords?: boolean
  /** 填充颜色，格式 #RRGGBB */
  fillColor?: string
  /** 描边颜色，格式 #RRGGBB */
  strokeColor?: string
  /** 描边宽度，单位 mm */
  lineWidth?: number
  /** 是否启用填充 */
  pathFillEnabled?: boolean
  /** 是否启用描边 */
  pathStrokeEnabled?: boolean
  /** 虚线样式，如 "5,5" */
  dashPattern?: string
  /** 线端样式：butt | round | square */
  lineCap?: 'butt' | 'round' | 'square'
  /** 连接样式：miter | round | bevel */
  lineJoin?: 'miter' | 'round' | 'bevel'

  // ----- SEAL 特有（type === 'SEAL'） -----
  // 签章元素由后端解析生成，客户端只读
}

// ============================================================
// 5. 批注
// 对应 API 文档 4.4 节
// ============================================================

/**
 * 批注 DTO
 */
export interface AnnotationDTO {
  /** 批注 ID（新增时可省略，服务端生成） */
  id?: string
  /** 批注类型 */
  type: AnnotationType
  /** 页序号，0 基 */
  pageIndex: number
  /** 左上角 x 坐标，单位 mm */
  x: number
  /** 左上角 y 坐标，单位 mm */
  y: number
  /** 宽度，单位 mm */
  width: number
  /** 高度，单位 mm */
  height: number

  // ----- 样式字段 -----
  /** 颜色，格式 #RRGGBB */
  color?: string
  /** 透明度，0～1 */
  opacity?: number
  /** 描边颜色，格式 #RRGGBB */
  strokeColor?: string
  /** 描边宽度，单位 mm */
  lineWidth?: number

  // ----- 文本类批注 (TEXTBOX / STICKYNOTE / REPLACE) -----
  /** 文本内容 */
  content?: string
  /** 字号，单位 mm */
  fontSize?: number
  /** 字体颜色，格式 #RRGGBB */
  fontColor?: string

  // ----- 手绘 / 波浪线 (FREEHAND / SQUIGGLY) -----
  /** 路径点数组的 JSON 字符串，如 "[[1,2],[3,4]]" */
  pathPoints?: string

  // ----- 图章 (STAMP) -----
  /** Base64 编码的图章图片 */
  stampBase64?: string

  // ----- 链接 (LINK) -----
  /** 链接类型：GOTO_PAGE | URI */
  actionType?: LinkActionType
  /** 目标页序号，0 基（GOTO_PAGE 时使用） */
  targetPageIndex?: number
  /** URI 链接（URI 时使用） */
  uri?: string

  // ----- 其他 -----
  /** 是否在编辑器中隐藏 */
  hidden?: boolean
  /** 创建时间，毫秒时间戳 */
  createdAt?: number
  /** 更新时间，毫秒时间戳 */
  updatedAt?: number
}

// ============================================================
// 6. 批注讨论回复
// ============================================================

/**
 * 批注讨论回复 DTO
 * 仅会话缓存，不写入 OFD
 */
export interface AnnotationReplyDTO {
  /** 回复 ID */
  id?: string
  /** 所属批注 ID */
  annotationId?: string
  /** 作者 */
  author?: string
  /** 回复内容 */
  content: string
  /** 父回复 ID（空 = 直接回复批注） */
  parentReplyId?: string
  /** 创建时间，毫秒时间戳 */
  createdAt?: number
  /** 更新时间，毫秒时间戳 */
  updatedAt?: number
}

// ============================================================
// 7. 水印
// ============================================================

/**
 * 水印 DTO
 */
export interface WatermarkDTO {
  /** 水印文字 */
  text: string
  /** 字号，单位 pt */
  fontSize?: number
  /** 颜色，格式 #RRGGBB */
  color?: string
  /** 透明度，0～1 */
  opacity?: number
  /** 旋转角度，度 */
  angle?: number
  /** 是否平铺 */
  tile?: boolean
  /** 平铺水平间距，单位 mm */
  gapX?: number
  /** 平铺垂直间距，单位 mm */
  gapY?: number
  /** 是否加粗 */
  bold?: boolean
}

// ============================================================
// 8. 书签/大纲
// ============================================================

/**
 * 书签项
 */
export interface OutlineItem {
  /** 书签标题 */
  title: string
  /** 目标页序号，0 基 */
  pageIndex: number
  /** 子书签 */
  children?: OutlineItem[]
}

// ============================================================
// 9. 签章验证结果
// ============================================================

/**
 * 单个签章信息
 */
export interface SignatureItem {
  /** 签章 ID */
  id: string
  /** 签章类型：Seal | Sign */
  type: string
  /** 是否有效 */
  valid: boolean
  /** 签章名称 */
  sealName?: string
  /** 签署日期 */
  signDate?: string
  /** 状态信息 */
  message?: string
}

/**
 * 签章验证结果
 */
export interface SignatureVerifyResult {
  /** 是否含签名 */
  signed: boolean
  /** 签名数量 */
  count: number
  /** 整体是否有效 */
  valid: boolean
  /** 中文概述 */
  message: string
  /** 签名列表 */
  signatures: SignatureItem[]
}

// ============================================================
// 10. 保存响应头解析
// ============================================================

/**
 * X-OFD-Element-Sync 响应头解析项
 */
export interface ElementSyncItem {
  /** 页序号，0 基 */
  pageIndex: number
  /** 客户端元素 ID */
  id: string
  /** 后端生成的 XML 对象 ID */
  xmlObjId: string
}

// ============================================================
// 11. PDF 导出请求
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
 * POST /{fileId}/export-pdf
 */
export interface PdfExportRequest {
  /** 页面布局列表 */
  pages?: PdfPageLayout[]
  /** 各页批注，key = 页序号，value = 批注数组 */
  annotations?: Record<number, AnnotationDTO[]>
  /** 全局水印 */
  watermark?: WatermarkDTO
}

// ============================================================
// 12. 拆分请求
// ============================================================

/**
 * OFD 拆分请求体
 * POST /split-ofd
 */
export interface SplitOfdRequest {
  /** 会话 ID */
  fileId: string
  /** 第一部分最后一页页码，1 基 */
  splitAfterPage: number
  /** 文档标题 */
  title?: string
}

// ============================================================
// 13. 拆分文件（客户端解析后使用）
// ============================================================

/**
 * 拆分后的单个文件
 */
export interface SplitFile {
  /** 文件名 */
  name: string
  /** 文件数据 */
  data: ArrayBuffer
}

// ============================================================
// 14. API 响应/请求辅助类型
// ============================================================
/**
 * PDF 页数查询响应
 * POST /pdf-page-count
 */
export interface PdfPageCountResponse {
  pageCount: number
}
/**
 * 文件上传进度回调
 */
export type UploadProgressCallback = (progress: number) => void