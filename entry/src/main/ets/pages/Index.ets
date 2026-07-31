// pages/Index.ets

import { DocumentManager } from '../business/DocumentManager'
import { AppState } from '../store/AppState'
import { OfdApi } from '../api/OfdApi'
import picker from '@ohos.file.picker'
import { BusinessError } from '@ohos.base'
import { isOfdFile, isPdfFile } from '../utils/FileUtil'
import { router, promptAction } from '@kit.ArkUI'
import preferences from '@ohos.data.preferences'
import { ProgressSimulator } from '../utils/ProgressSimulator'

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

interface GeneratedTypeLiteralInterface_1 {
  shouldNavigate: boolean;
}

@Entry
@Component
struct Index {
  // ===== 状态 =====
  @State serverUrl: string = 'http://82.156.210.167:8080/api/ofd'
  @State isLoading: boolean = false
  @State recentFiles: RecentFile[] = []

  // ----- 进度状态 -----
  @State showProgress: boolean = false
  @State progressValue: number = 0
  @State progressMessage: string = '准备中...'
  private progressSimulator: ProgressSimulator = new ProgressSimulator()

  // ===== 管理器 =====
  private docManager: DocumentManager = new DocumentManager()
  private state: AppState = AppState.getInstance()
  private api: OfdApi = new OfdApi()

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
  // 打开文件（原 openDocument 重命名并精简，仅负责核心打开）
  // ============================================================

  /**
   * 核心打开逻辑：只负责实际打开，不处理保存和跳转
   * 返回 { shouldNavigate: boolean } 表示是否需要跳转到 EditorPage
   * 失败时抛出异常
   */
  private async openDocumentCore(fileUri: string, fileName: string): Promise<GeneratedTypeLiteralInterface_1> {
    // 确保文件名已解码（安全保护）
    let decodedName: string = fileName
    try {
      decodedName = decodeURIComponent(fileName)
    } catch {
      decodedName = fileName
    }

    if (isPdfFile(decodedName)) {
      await this.docManager.openPdf(fileUri, decodedName)
      return { shouldNavigate: true }
    } else if (isOfdFile(decodedName)) {
      await this.docManager.openOfd(fileUri, decodedName)
      return { shouldNavigate: true }
    } else {
      throw new Error('不支持的文件格式，请选择 OFD 或 PDF 文件')
    }
  }

  // ============================================================
  // 带进度模拟的打开流程（新增）
  // ============================================================

  /**
   * 统一的打开入口，包含进度模拟、保存最近文件和页面跳转
   */
  private async openDocumentWithProgress(fileUri: string, fileName: string): Promise<void> {
    // 启动进度模拟
    this.isLoading = true
    this.showProgress = true
    this.progressValue = 0
    this.progressMessage = '准备打开文件...'

    this.progressSimulator.start(
      (progress: number) => {
        this.progressValue = progress
        if (progress < 30) {
          this.progressMessage = '📂 正在读取文件...'
        } else if (progress < 60) {
          this.progressMessage = '📤 正在上传文档...'
        } else if (progress < 80) {
          this.progressMessage = '⏳ 服务器解析中...'
        } else {
          this.progressMessage = '⏳ 即将完成...'
        }
      },
      () => {
        // 进度完成后的清理（由 finish() 触发）
        this.showProgress = false
        this.isLoading = false
      }
    )

    try {
      // 在 try 块中，成功时手动设置进度 100
      const result = await this.openDocumentCore(fileUri, fileName)

      // 打开成功，保存最近文件（仅当需要导航时）
      if (result.shouldNavigate) {
        await this.saveRecentFile(fileName, fileUri)
      }

      // ✅ 强制设置为 100%，并更新消息
      this.progressValue = 100
      this.progressMessage = '✅ 打开完成！'

      // 通知模拟器完成（会触发完成回调，隐藏进度条）
      this.progressSimulator.finish()

      // 根据结果决定是否跳转
      if (result.shouldNavigate) {
        promptAction.showToast({ message: '文档打开成功' })
        router.pushUrl({ url: 'pages/EditorPage' })
      }

    } catch (err) {
      // 打开失败：重置模拟器，隐藏进度
      this.progressSimulator.reset()
      this.showProgress = false
      this.isLoading = false

      const error = err as BusinessError
      const errorMsg = error.message || String(err)
      console.error('[Index] 打开文档失败:', errorMsg)
      promptAction.showToast({ message: '❌ 打开失败：' + errorMsg })

      // ✅ 重新抛出 Error 实例（符合 ArkTS 要求）
      throw new Error(errorMsg)
    }
  }

  // ============================================================
  // 原有 openFile 方法（修改调用）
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

      // 改用带进度的版本
      await this.openDocumentWithProgress(fileUri, fileName)

    } catch (err) {
      // 错误已在 openDocumentWithProgress 中处理，此处无需重复
    } finally {
      // 如果进度未显示（例如取消选择），确保 isLoading 被重置
      if (!this.showProgress) {
        this.isLoading = false
      }
    }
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
        Button(this.isLoading ? '打开中...' : '📂 打开 OFD/PDF 文件')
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
                  // 改用带进度的版本
                  try {
                    await this.openDocumentWithProgress(item.uri, item.name)
                  } catch {
                    // 打开失败：从最近列表中移除该项
                    this.recentFiles = this.recentFiles.filter((f: RecentFile) => f.uri !== item.uri)
                    const prefs = await preferences.getPreferences(getContext(this), 'ofd_config')
                    await prefs.put('recent_files', JSON.stringify(this.recentFiles))
                    await prefs.flush()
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
        Text('v1.0 · 支持 OFD/PDF 打开与批注')
          .fontSize(12)
          .fontColor('#CCCCDD')
          .margin({ bottom: 24 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ left: 16, right: 16 })

      // ============================================================
      // 进度条覆盖层
      // ============================================================
      if (this.showProgress) {
        Column() {
          Column() {
            Text('⏳ 打开文档中')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .margin({ bottom: 8 })

            Text(this.progressMessage)
              .fontSize(14)
              .fontColor('#666666')
              .margin({ bottom: 12 })

            Progress({
              value: this.progressValue,
              total: 100,
              type: ProgressType.Linear
            })
              .width('80%')
              .height(6)
              .color('#007AFF')
              .backgroundColor('#E8E8E8')
              .margin({ bottom: 8 })

            Text(Math.round(this.progressValue) + '%')
              .fontSize(12)
              .fontColor('#999999')
          }
          .width('80%')
          .padding(24)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .shadow({
            radius: 16,
            color: 'rgba(0,0,0,0.15)',
            offsetY: 4
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.4)')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
  }
}