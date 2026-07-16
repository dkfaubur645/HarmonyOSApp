// utils/FileUtil.ets

import fs from '@ohos.file.fs'
import { BusinessError } from '@ohos.base'
// ===== Bug 修复 1：补全缺失的 util 模块导入 =====
import util from '@ohos.util'

// ============================================================
// 1. 文件读写（核心）
// ============================================================

/**
 * 从文件 URI 读取内容为 ArrayBuffer
 * 用于上传文件到后端
 *
 * @param uri 文件 URI（如 file://media/... 或 internal://cache/...）
 * @returns ArrayBuffer 文件数据
 *
 * @example
* const buffer = await readFileToArrayBuffer('file://media/photo/test.ofd')
 * const doc = await api.parseOfd(buffer, 'test.ofd') // 如果 API 支持 ArrayBuffer
 */
export async function readFileToArrayBuffer(uri: string): Promise<ArrayBuffer> {
  let file: fs.File | null = null
  try {
    // 1. 打开文件（只读）
    file = fs.openSync(uri, fs.OpenMode.READ_ONLY)

    // 2. 获取文件大小
    const stat = fs.statSync(uri)
    const fileSize = stat.size

    if (fileSize === 0) {
      throw new Error('文件为空')
    }

    // 3. 创建 ArrayBuffer 并读取
    const buffer = new ArrayBuffer(fileSize)
    const readLen = fs.readSync(file.fd, buffer, {
      offset: 0,
      length: fileSize
    })

    if (readLen !== fileSize) {
      throw new Error(`读取不完整：预期 ${fileSize} 字节，实际 ${readLen} 字节`)
    }

    return buffer
  } catch (err) {
    const error = err as BusinessError
    throw new Error(`读取文件失败: ${error.message || String(err)}`)
  } finally {
    // 4. 关闭文件（无论成功还是失败都要执行）
    if (file) {
      fs.closeSync(file)
    }
  }
}

/**
 * 将 ArrayBuffer 数据保存到文件
 * 用于导出下载的文件
 *
 * @param uri 目标文件 URI
 * @param data 要写入的数据
 *
 * @example
* const pdfData = await api.exportPdf(fileId)
 * await saveArrayBufferToFile('file://media/export.pdf', pdfData)
 */
export async function saveArrayBufferToFile(uri: string, data: ArrayBuffer): Promise<void> {
  let file: fs.File | null = null
  try {
    // 1. 创建或覆盖文件（读写模式）
    file = fs.openSync(uri, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)

    // 2. 写入数据
    const writeLen = fs.writeSync(file.fd, data, {
      offset: 0,
      length: data.byteLength
    })

    if (writeLen !== data.byteLength) {
      throw new Error(`写入不完整：预期 ${data.byteLength} 字节，实际 ${writeLen} 字节`)
    }

    // 3. 刷新缓冲区（确保数据落盘）
    fs.fsyncSync(file.fd)
  } catch (err) {
    const error = err as BusinessError
    throw new Error(`保存文件失败: ${error.message || String(err)}`)
  } finally {
    if (file) {
      fs.closeSync(file)
    }
  }
}

/**
 * 读取文件并返回为字符串
 * ✅ 使用 TextDecoder.create() 替代 new TextDecoder()
 */
export async function readFileToString(uri: string, encoding: string = 'utf-8'): Promise<string> {
  const buffer: ArrayBuffer = await readFileToArrayBuffer(uri)
  // 使用 TextDecoder.create() 创建解码器
  const decoder: util.TextDecoder = util.TextDecoder.create(encoding)
  return decoder.decode(new Uint8Array(buffer), { stream: false })
}

/**
 * 将字符串保存到文件
 *
 * @param uri 目标文件 URI
 * @param content 字符串内容
 * @param encoding 编码，默认 'utf-8'
 */
export async function saveStringToFile(uri: string, content: string, encoding: string = 'utf-8'): Promise<void> {
  // ===== Bug 修复 2：修正 TextEncoder 用法 =====
  // 原错误写法：new util.TextEncoder(encoding) 和 encodeInto(...).buffer
  // 正确：TextEncoder 不支持编码参数，且应使用 encode() 方法
  const encoder = new util.TextEncoder()
  const uint8Array = encoder.encode(content)          // 返回 Uint8Array
  const buffer = uint8Array.buffer as ArrayBuffer    // 转为 ArrayBuffer
  await saveArrayBufferToFile(uri, buffer)
}


// ============================================================
// 2. 文件信息（名称/扩展名/大小）
// ============================================================

/**
 * 解析文件路径/URI 的结果
 */
export interface ParsedPath {
  name: string
  extension: string
}

/**
 * 获取文件基本信息
 */
export interface FileInfo {
  name: string
  baseName: string
  extension: string
  size: number
  uri: string
}

/**
 * 解析文件路径/URI，获取文件名和扩展名
 */
export function parseFilePath(path: string): ParsedPath {
  let fileName = path.split('/').pop() || ''

  const queryIndex = fileName.indexOf('?')
  if (queryIndex !== -1) {
    fileName = fileName.substring(0, queryIndex)
  }

  const dotIndex = fileName.lastIndexOf('.')
  if (dotIndex === -1 || dotIndex === 0) {
    return { name: fileName, extension: '' }
  }

  return {
    name: fileName,
    extension: fileName.substring(dotIndex + 1).toLowerCase()
  }
}
/**
 * 获取文件信息（需文件存在）
 *
 * @param uri 文件 URI
 * @returns 文件信息
 */
export function getFileInfo(uri: string): FileInfo {
  const stat = fs.statSync(uri)
  const parsed = parseFilePath(uri)
  const name = parsed.name
  const extension = parsed.extension

  // 注意：baseName 的计算逻辑保持不变
  const baseName = extension ? name.substring(0, name.lastIndexOf('.')) : name

  return {
    name: name,
    baseName: baseName,
    extension: extension,
    size: stat.size,
    uri: uri
  }
}

/**
 * 获取文件扩展名（小写，不含点）
 */
export function getFileExtension(fileName: string): string {
  return parseFilePath(fileName).extension
}

/**
 * 获取文件名（含扩展名）
 */
export function getFileName(filePath: string): string {
  return parseFilePath(filePath).name
}

/**
 * 获取文件名（不含扩展名）
 */
export function getBaseName(filePath: string): string {
  const parsed = parseFilePath(filePath)
  const name = parsed.name
  const extension = parsed.extension

  // 正确做法：找到最后一个点，截取之前的部分
  const dotIndex = name.lastIndexOf('.')
  if (dotIndex === -1 || dotIndex === 0) {
    return name
  }
  return name.substring(0, dotIndex)
}


// ============================================================
// 3. 文件类型判断
// ============================================================

/**
 * 判断是否为 OFD 文件（根据扩展名）
 */
export function isOfdFile(fileName: string): boolean {
  return getFileExtension(fileName) === 'ofd'
}

/**
 * 判断是否为 PDF 文件（根据扩展名）
 */
export function isPdfFile(fileName: string): boolean {
  return getFileExtension(fileName) === 'pdf'
}

/**
 * 判断是否为支持的文档文件（OFD 或 PDF）
 */
export function isSupportedDocument(fileName: string): boolean {
  const ext = getFileExtension(fileName)
  return ext === 'ofd' || ext === 'pdf'
}

/**
 * 确保文件名以指定扩展名结尾
 */
export function ensureExtension(fileName: string, ext: string): string {
  const currentExt = getFileExtension(fileName)
  if (currentExt === ext.toLowerCase()) {
    return fileName
  }
  // 去掉已有扩展名（如果有），加上新扩展名
  const baseName = currentExt ? fileName.substring(0, fileName.lastIndexOf('.')) : fileName
  return `${baseName}.${ext}`
}


// ============================================================
// 4. ID 生成器
// ============================================================

/**
 * 生成唯一 ID（用于元素标识）
 * 格式：el-{timestamp}-{随机6位}
 *
 * @returns 唯一 ID
 *
 * @example
* const id = generateId() // 'el-1699001234567-a1b2c3'
 */
export function generateId(): string {
  const timestamp = Date.now()
  const random = Math.random().toString(36).substring(2, 8)
  return `el-${timestamp}-${random}`
}

/**
 * 生成短 ID（仅随机字符串，用于临时标识）
 */
export function generateShortId(length: number = 8): string {
  return Math.random().toString(36).substring(2, 2 + length)
}


// ============================================================
// 5. URI 辅助
// ============================================================

/**
 * 检查 URI 是否为有效的文件 URI
 */
export function isValidFileUri(uri: string): boolean {
  if (!uri) return false
  try {
    const stat = fs.statSync(uri)
    return stat.isFile()
  } catch {
    return false
  }
}

/**
 * 检查文件是否存在
 */
export function fileExists(uri: string): boolean {
  try {
    const stat = fs.statSync(uri)
    return stat.isFile()
  } catch {
    return false
  }
}

/**
 * 获取文件大小（字节），文件不存在时返回 -1
 */
export function getFileSize(uri: string): number {
  try {
    const stat = fs.statSync(uri)
    return stat.size
  } catch {
    return -1
  }
}

/**
 * 创建临时文件路径（用于导出时）
 *
 * @param baseName 基础文件名（不含扩展名）
 * @param extension 扩展名（不含点）
 * @param cacheDir 缓存目录，默认使用应用缓存目录
 * @returns 完整文件路径
 */
export function createTempFilePath(baseName: string, extension: string, cacheDir?: string): string {
  const timestamp = Date.now()
  const shortId = Math.random().toString(36).substring(2, 6)
  const fileName = `${baseName}_${timestamp}_${shortId}.${extension}`
  if (cacheDir) {
    return `${cacheDir}/${fileName}`
  }
  return `/data/storage/el2/base/haps/entry/temp/${fileName}`
}
// utils/FileUtil.ets

/**
 * 构造 multipart/form-data body
 * @param fileData 文件二进制数据
 * @param fileName 文件名
 * @param fieldName 表单字段名（默认 file）
 * @returns { body: ArrayBuffer, boundary: string, contentType: string }
 */
interface GeneratedTypeLiteralInterface_1 {
  body: ArrayBuffer;
  boundary: string;
  contentType: string;
}

export function buildMultipartBody(
  fileData: ArrayBuffer,
  fileName: string,
  fieldName: string = 'file'
): GeneratedTypeLiteralInterface_1 {
  const boundary: string = '----HarmonyBoundary' + Date.now().toString(16)
  const CRLF: string = '\r\n'

  // 构造 multipart 各部分
  const parts: string[] = []

  // 文件部分
  parts.push(
    '--' + boundary + CRLF +
      'Content-Disposition: form-data; name="' + fieldName + '"; filename="' + fileName + '"' + CRLF +
      'Content-Type: application/octet-stream' + CRLF +
      CRLF
  )

  // 拼接字符串部分（不含文件数据）
  const headerStr: string = parts.join('')
  const footerStr: string = CRLF + '--' + boundary + '--' + CRLF

  // 计算总长度
  const encoder: util.TextEncoder = new util.TextEncoder('utf-8')
  const headerBytes: Uint8Array = encoder.encodeInto(headerStr)
  const footerBytes: Uint8Array = encoder.encodeInto(footerStr)
  const fileBytes: Uint8Array = new Uint8Array(fileData)

  // 组装完整 body
  const totalLength: number = headerBytes.length + fileBytes.length + footerBytes.length
  const body: Uint8Array = new Uint8Array(totalLength)

  let offset: number = 0
  body.set(headerBytes, offset)
  offset += headerBytes.length
  body.set(fileBytes, offset)
  offset += fileBytes.length
  body.set(footerBytes, offset)

  return {
    body: body.buffer as ArrayBuffer,
    boundary: boundary,
    contentType: 'multipart/form-data; boundary=' + boundary
  }
}