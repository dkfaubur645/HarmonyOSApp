// pages/Index.ets

import { DocumentManager } from '../business/DocumentManager'
import { AppState } from '../store/AppState'
import { OfdApi } from '../api/OfdApi'
import picker from '@ohos.file.picker'
import { BusinessError } from '@ohos.base'
import { isOfdFile, isPdfFile, getFileExtension } from '../utils/FileUtil'
import { router, promptAction } from '@kit.ArkUI'
import preferences from '@ohos.data.preferences'
import { common } from '@kit.AbilityKit'
import { OfficeImportApi } from '../api/OfficeImportApi'
import { ImportedOfficeDocument, OfficeImportManager } from '../business/OfficeImportManager'
import { filePreview } from '@kit.PreviewKit'

// ============================================================
// 辅助函数：从 URI 中提取文件名并解码（支持中文）
// ============================================================

function decodeFileNameFromUri(uri: string): string {
  const raw: string = uri.substring(uri.lastIndexOf('/') + 1)
  try {
    return decodeURIComponent(raw)
  } catch {
    return raw
  }
}

// ============================================================
// 最近文件项接口
// ============================================================

interface RecentFile {
  name: string
  uri: string
}

// ============================================================
// 首页组件
// ============================================================

@Entry
@Component
struct Index {
  // ===== 状态 =====
  @State serverUrl: string = 'http://82.156.210.167:8080/api/ofd'
  @State isLoading: boolean = false
  @State recentFiles: RecentFile[] = []

  // ===== 管理器 =====
  private docManager: DocumentManager = new DocumentManager()
  private state: AppState = AppState.getInstance()
  private api: OfdApi = new OfdApi()
  private officeImportManager: OfficeImportManager =
    new OfficeImportManager(new OfficeImportApi())

  // ============================================================
  // 生命周期
  // ============================================================

  async aboutToAppear(): Promise<void> {
    await this.loadServerUrl()
    await this.loadRecentFiles()
    this.checkHealth()
  }

  // ============================================================
  // 服务器地址管理
  // ============================================================

  async loadServerUrl(): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
      const saved = await prefs.get('server_url', '') as string
      if (saved) {
        this.serverUrl = saved
        this.api.setBaseUrl(saved)
        this.docManager = new DocumentManager()
        this.officeImportManager = new OfficeImportManager(new OfficeImportApi(saved))
      }
    } catch (e) {
      console.warn('[Index] 加载服务器地址失败')
    }
  }

  async saveServerUrl(url: string): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
      await prefs.put('server_url', url)
      await prefs.flush()
    } catch (e) {
      console.warn('[Index] 保存服务器地址失败')
    }
  }

  // ============================================================
  // 最近文件管理（最多 3 个）
  // ============================================================

  async loadRecentFiles(): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
      const data = await prefs.get('recent_files', '[]') as string
      this.recentFiles = JSON.parse(data) as RecentFile[]
      if (this.recentFiles.length > 3) {
        this.recentFiles = this.recentFiles.slice(0, 3)
      }
    } catch (e) {
      this.recentFiles = []
    }
  }

  async saveRecentFile(fileName: string, fileUri: string): Promise<void> {
    try {
      const filteredList: RecentFile[] = this.recentFiles.filter((f: RecentFile) => f.uri !== fileUri)
      const newList: RecentFile[] = [
        { name: fileName, uri: fileUri },
        ...filteredList
      ]

      if (newList.length > 3) {
        newList.length = 3
      }
      this.recentFiles = newList

      const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
      await prefs.put('recent_files', JSON.stringify(newList))
      await prefs.flush()
    } catch (e) {
      console.error('[Index] 保存最近文件失败:', e)
    }
  }

  // ============================================================
  // 健康检查（静默）
  // ============================================================

  async checkHealth(): Promise<void> {
    try {
      const result = await this.api.health()
      console.info('[Index] 健康检查通过: ' + result)
    } catch (e) {
      console.warn('[Index] 健康检查失败:', e)
    }
  }

  // ============================================================
  // 打开文件
  // ============================================================

  async openFile(): Promise<void> {
    this.isLoading = true

    try {
      const documentPicker = new picker.DocumentViewPicker()
      const uris = await documentPicker.select()

      if (!uris || uris.length === 0) {
        this.isLoading = false
        return
      }

      const fileUri: string = uris[0]
      const fileName: string = decodeFileNameFromUri(fileUri)

      await this.openDocument(fileUri, fileName)

    } catch (err) {
      const error: BusinessError = err as BusinessError
      console.error('[Index] 打开文件失败:', error.message || String(err))
    } finally {
      this.isLoading = false
    }
  }

  async openDocument(fileUri: string, fileName: string): Promise<void> {
    try {
      // 确保文件名已解码（安全保护）
      let decodedName: string = fileName
      try {
        decodedName = decodeURIComponent(fileName)
      } catch {
        decodedName = fileName
      }

      if (isPdfFile(decodedName)) {
        await this.docManager.openPdf(fileUri, decodedName)
      } else if (isOfdFile(decodedName)) {
        await this.docManager.openOfd(fileUri, decodedName)
      } else if (OfficeImportManager.isSupported(decodedName)) {
        // Office 文档：先转换为 OFD，失败时回退系统预览
        const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
        try {
          const imported: ImportedOfficeDocument =
            await this.officeImportManager.convertToTemporaryOfd(
              fileUri, decodedName, context.cacheDir)
          await this.docManager.openOfd(imported.fileUri, imported.fileName)
        } catch (officeError) {
          const canPreview: boolean = await filePreview.canPreview(context, fileUri)
          if (!canPreview) {
            const officeMessage: string =
              officeError instanceof Error ? officeError.message : String(officeError)
            throw new Error(officeMessage)
          }
          await filePreview.openPreview(context, {
            title: decodedName,
            uri: fileUri,
            mimeType: this.officeMimeType(decodedName)
          })
          promptAction.showToast({
            message: '已使用系统预览打开：' + decodedName +
              '\n当前服务器未部署Office转OFD接口，因此暂不能在OFD编辑器内批注。'
          })
          return
        }
      } else {
        throw new Error('不支持的文件格式')
      }

      await this.saveRecentFile(decodedName, fileUri)
      router.pushUrl({ url: 'pages/EditorPage' })

    } catch (err) {
      const error: BusinessError = err as BusinessError
      console.error('[Index] 打开文档失败:', error.message || String(err))
      throw new Error(error.message || String(err))
    }
  }

  private officeMimeType(fileName: string): string {
    const extension: string = getFileExtension(fileName)
    switch (extension) {
      case 'doc':
        return 'application/msword'
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
      case 'ppt':
        return 'application/vnd.ms-powerpoint'
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
      case 'wps':
        return 'application/vnd.ms-works'
      case 'dps':
        return 'application/vnd.ms-powerpoint'
      default:
        return 'application/octet-stream'
    }
  }

  // ============================================================
  // 设置对话框
  // ============================================================

  @State showConfigDialog: boolean = false
  @State inputServerUrl: string = ''

  showConfig(): void {
    this.inputServerUrl = this.serverUrl
    this.showConfigDialog = true
  }

  async saveConfig(): Promise<void> {
    let url: string = this.inputServerUrl.trim()
    if (url.endsWith('/')) {
      url = url.slice(0, -1)
    }
    this.serverUrl = url
    this.api.setBaseUrl(url)
    this.docManager = new DocumentManager()
    this.officeImportManager = new OfficeImportManager(new OfficeImportApi(url))
    await this.saveServerUrl(url)
    this.showConfigDialog = false
    this.checkHealth()
  }

  // ============================================================
  // 构建 UI
  // ============================================================

  build() {
    Stack() {
      // ----- 背景 -----
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#F8FBFF')

      Column() {

        Blank()
          .layoutWeight(1)

        // ----- Logo 和标题 -----
        Column() {
          Column() {
            Text('📄')
              .fontSize(56)
          }
          .width(100)
          .height(100)
          .backgroundColor('rgba(0,122,255,0.10)')
          .borderRadius(28)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)

          Text('OFD Studio')
            .fontSize(34)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A2E')
            .margin({ top: 16 })

          Text('鸿蒙版式文档编辑器')
            .fontSize(16)
            .fontColor('#8888AA')
            .margin({ top: 4 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)

        // ----- 打开按钮 -----
        Button(this.isLoading ? '打开中...' : '📂 打开 OFD/PDF/Office 文件')
          .width('85%')
          .height(56)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .backgroundColor('#007AFF')
          .borderRadius(16)
          .shadow({
            radius: 16,
            color: 'rgba(0,122,255,0.30)',
            offsetX: 0,
            offsetY: 6
          })
          .enabled(!this.isLoading)
          .onClick(() => {
            this.openFile()
          })
          .margin({ top: 48 })

        // ----- 最近文件列表（最多 3 个，点击直接打开） -----
        if (this.recentFiles.length > 0) {
          Column() {
            Row() {
              Text('📋 最近打开')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#666688')
            }
            .width('85%')
            .margin({ top: 28, bottom: 10 })

            Column({ space: 6 }) {
              ForEach(this.recentFiles, (item: RecentFile) => {
                Row() {
                  Text('📄')
                    .fontSize(18)
                  Text('  ' + item.name)
                    .fontSize(14)
                    .fontColor('#333344')
                    .layoutWeight(1)
                  Text('→')
                    .fontSize(14)
                    .fontColor('#CCCCCC')
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 12 })
                .backgroundColor('#FFFFFF')
                .borderRadius(10)
                .shadow({
                  radius: 4,
                  color: 'rgba(0,0,0,0.04)',
                  offsetX: 0,
                  offsetY: 2
                })
                .onClick(async () => {
                  this.isLoading = true
                  try {
                    await this.openDocument(item.uri, item.name)
                  } catch (err) {
                    // 打开失败时，从最近列表中移除
                    this.recentFiles = this.recentFiles.filter((f: RecentFile) => f.uri !== item.uri)
                    const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
                    await prefs.put('recent_files', JSON.stringify(this.recentFiles))
                    await prefs.flush()
                  } finally {
                    this.isLoading = false
                  }
                })
              }, (item: RecentFile, index: number) => item.uri + index)
            }
            .width('85%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
        }

        Blank()
          .layoutWeight(1)

        // ----- 底部版本信息 -----
        Text('v1.0 · 支持 OFD/PDF/Office 打开与批注')
          .fontSize(12)
          .fontColor('#CCCCDD')
          .margin({ bottom: 24 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ left: 16, right: 16 })

      // ----- 服务器配置入口（右上角 ⚙️） -----
      Button() {
        Text('⚙️')
          .fontSize(20)
      }
      .type(ButtonType.Normal)
      .backgroundColor(Color.Transparent)
      .width(40)
      .height(40)
      .position({ right: 12, top: 12 })
      .onClick(() => {
        this.showConfig()
      })

      // ----- 设置对话框 -----
      if (this.showConfigDialog) {
        this.buildConfigDialog()
      }
    }
    .width('100%')
    .height('100%')
  }

  // ============================================================
  // 设置对话框
  // ============================================================

  @Builder
  buildConfigDialog() {
    Column() {
      // 遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.45)')
        .onClick(() => {
          this.showConfigDialog = false
        })

      // 对话框内容
      Column() {
        Text('⚙️ 服务器配置')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A2E')
          .margin({ bottom: 16 })

        Text('当前地址')
          .fontSize(13)
          .fontColor('#8888AA')
          .width('100%')
          .textAlign(TextAlign.Start)

        Text(this.serverUrl)
          .fontSize(14)
          .fontColor('#007AFF')
          .padding(10)
          .width('100%')
          .backgroundColor('#F0F4FF')
          .borderRadius(8)
          .margin({ bottom: 12 })

        Text('新地址')
          .fontSize(13)
          .fontColor('#8888AA')
          .width('100%')
          .textAlign(TextAlign.Start)

        TextInput({ text: this.inputServerUrl, placeholder: '输入服务器地址' })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onChange((value: string) => {
            this.inputServerUrl = value
          })

        Text('格式：http://IP:端口/api/ofd')
          .fontSize(11)
          .fontColor('#CCCCDD')
          .width('100%')
          .textAlign(TextAlign.Start)
          .margin({ top: 4, bottom: 20 })

        Row({ space: 12 }) {
          Button('取消')
            .width('42%')
            .height(40)
            .fontSize(15)
            .backgroundColor('#F0F0F5')
            .fontColor('#555577')
            .borderRadius(10)
            .onClick(() => {
              this.showConfigDialog = false
            })

          Button('保存')
            .width('42%')
            .height(40)
            .fontSize(15)
            .backgroundColor('#007AFF')
            .borderRadius(10)
            .shadow({
              radius: 8,
              color: 'rgba(0,122,255,0.25)',
              offsetX: 0,
              offsetY: 4
            })
            .onClick(() => {
              this.saveConfig()
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('88%')
      .padding(28)
      .backgroundColor('#FFFFFF')
      .borderRadius(20)
      .margin({ top: '25%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
    .justifyContent(FlexAlign.Start)
  }
}
