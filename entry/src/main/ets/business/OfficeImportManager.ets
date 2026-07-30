import { OfficeImportApi } from '../api/OfficeImportApi'
import {
  createTempFilePath,
  getBaseName,
  getFileExtension,
  saveArrayBufferToFile
} from '../utils/FileUtil'

export class ImportedOfficeDocument {
  fileUri: string
  fileName: string

  constructor(fileUri: string, fileName: string) {
    this.fileUri = fileUri
    this.fileName = fileName
  }
}

/**
 * Word/PPT/WPS 文件打开流程：
 * Office -> 服务器转换 OFD -> 应用缓存 -> 复用 OFD 打开流程。
 */
export class OfficeImportManager {
  private readonly api: OfficeImportApi

  constructor(api: OfficeImportApi) {
    this.api = api
  }

  async convertToTemporaryOfd(fileUri: string, fileName: string,
    cacheDir: string): Promise<ImportedOfficeDocument> {
    this.validate(fileUri, fileName, cacheDir)
    const ofdData: ArrayBuffer = await this.api.fromOffice(fileUri, fileName)
    const safeBaseName: string = this.safeBaseName(getBaseName(fileName))
    const temporaryUri: string = createTempFilePath(safeBaseName, 'ofd', cacheDir)
    await saveArrayBufferToFile(temporaryUri, ofdData)
    return new ImportedOfficeDocument(temporaryUri, safeBaseName + '.ofd')
  }

  static isSupported(fileName: string): boolean {
    const extension: string = getFileExtension(fileName)
    return extension === 'doc' || extension === 'docx' || extension === 'wps' ||
      extension === 'ppt' || extension === 'pptx' || extension === 'dps'
  }

  private validate(fileUri: string, fileName: string, cacheDir: string): void {
    if (fileUri.trim().length === 0) {
      throw new Error('Office文件地址不能为空')
    }
    if (!OfficeImportManager.isSupported(fileName)) {
      throw new Error('仅支持 .doc、.docx、.wps、.ppt、.pptx 和 .dps 文件')
    }
    if (cacheDir.trim().length === 0) {
      throw new Error('应用缓存目录不可用')
    }
  }

  private safeBaseName(value: string): string {
    const normalized: string = value.replace(/[\\/:*?"<>|]/g, '_').trim()
    return normalized.length > 0 ? normalized : 'office-document'
  }
}
