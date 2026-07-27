// pages/Index.ets

import { DocumentManager } from '../business/DocumentManager'
import { AppState } from '../store/AppState'
import { OfdApi } from '../api/OfdApi'
import picker from '@ohos.file.picker'
import { BusinessError } from '@ohos.base'
import { isOfdFile, isPdfFile } from '../utils/FileUtil'
import { router } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'
import { OfficeImportApi } from '../api/OfficeImportApi'
import { ImportedOfficeDocument, OfficeImportManager } from '../business/OfficeImportManager'
import { filePreview } from '@kit.PreviewKit'
import { getFileExtension } from '../utils/FileUtil'

@Entry
@Component
struct Index {
  // ===== 状态 =====
  @State testResult: string = '点击下方按钮测试'
  @State isLoading: boolean = false
  @State serverUrl: string = 'http://82.156.210.167:8080/api/ofd'
  @State showConfig: boolean = false
  @State inputUrl: string = 'http://82.156.210.167:8080/api/ofd'
  @State logMessages: string[] = []

  // ===== 管理器 =====
  private docManager: DocumentManager = new DocumentManager()
  private state: AppState = AppState.getInstance()
  private officeImportManager: OfficeImportManager =
    new OfficeImportManager(new OfficeImportApi())

  // ============================================================
  // 1. 健康检查
  // ============================================================

  async testHealth(): Promise<void> {
    this.addLog('🔍 开始健康检查...')
    this.isLoading = true
    this.testResult = '⏳ 正在连接服务器...'

    try {
      const api: OfdApi = new OfdApi()
      const result: string = await api.health()
      this.testResult = '✅ 连接成功！\n服务器响应：' + result
      this.addLog('✅ 健康检查通过: ' + result)
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.testResult = '❌ 连接失败：\n' + (error.message || String(err))
      this.addLog('❌ 健康检查失败: ' + (error.message || String(err)))
    } finally {
      this.isLoading = false
    }
  }

  // ============================================================
  // 2. 选择并解析文件
  // ============================================================

  async testParseFile(): Promise<void> {
    this.addLog('📂 选择文件...')
    this.isLoading = true

    try {
      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker()
      const uris: Array<string> = await documentPicker.select()

      if (!uris || uris.length === 0) {
        this.addLog('⚠️ 用户取消选择')
        this.testResult = '已取消选择文件'
        this.isLoading = false
        return
      }

      const fileUri: string = uris[0]
      const fileName: string = fileUri.substring(fileUri.lastIndexOf('/') + 1) || 'doc.ofd'
      this.addLog('📄 选择文件: ' + fileName)

      if (!isOfdFile(fileName) && !isPdfFile(fileName) &&
        !OfficeImportManager.isSupported(fileName)) {
        const errorMsg: string =
          '请选择 OFD、PDF、Word（doc/docx/wps）或 PPT（ppt/pptx/dps）文件'
        throw new Error(errorMsg)
      }

      this.testResult = '⏳ 正在解析 ' + fileName + '...'

      if (isPdfFile(fileName)) {
        await this.docManager.openPdf(fileUri, fileName)
      } else if (OfficeImportManager.isSupported(fileName)) {
        this.testResult = '⏳ 正在将 ' + fileName + ' 转换为 OFD...'
        const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
        try {
          const imported: ImportedOfficeDocument =
            await this.officeImportManager.convertToTemporaryOfd(
              fileUri, fileName, context.cacheDir)
          this.testResult = '⏳ Office转换完成，正在解析OFD...'
          await this.docManager.openOfd(imported.fileUri, imported.fileName)
        } catch (officeError) {
          const canPreview: boolean = await filePreview.canPreview(context, fileUri)
          if (!canPreview) {
            const officeMessage: string =
              officeError instanceof Error ? officeError.message : String(officeError)
            throw new Error(officeMessage)
          }
          await filePreview.openPreview(context, {
            title: fileName,
            uri: fileUri,
            mimeType: this.officeMimeType(fileName)
          })
          this.testResult =
            '✅ 已使用系统预览打开：' + fileName +
              '\n当前服务器未部署Office转OFD接口，因此暂不能在OFD编辑器内批注。'
          this.addLog('✅ 已使用系统预览打开Office文件: ' + fileName)
          return
        }
      } else {
        await this.docManager.openOfd(fileUri, fileName)
      }

      const title: string = this.state.title
      const pageCount: number = this.state.getPageCount()
      const fileId: string = this.state.fileId

      this.testResult =
        '✅ 解析成功！\n' +
          '📄 文件名：' + fileName + '\n' +
          '🆔 fileId：' + fileId + '\n' +
          '📑 总页数：' + String(pageCount) + '\n' +
          '📌 标题：' + title
      // ✅ 跳转到编辑器页面（带异常处理）
      try {
        await router.pushUrl({ url: 'pages/EditorPage' })
        console.info('[Index] 跳转成功')
      } catch (err) {
        const error: BusinessError = err as BusinessError
        console.error('[Index] 跳转失败: ' + error.message)
        this.addLog('⚠️ 跳转失败: ' + error.message)
      }
      this.addLog('✅ 解析成功: fileId=' + fileId + ', 页数=' + String(pageCount))

    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.testResult = '❌ 解析失败：\n' + (error.message || String(err))
      this.addLog('❌ 解析失败: ' + (error.message || String(err)))
    } finally {
      this.isLoading = false
    }
  }

  // ============================================================
  // 3. 日志管理
  // ============================================================

  addLog(message: string): void {
    const timestamp: string = new Date().toLocaleTimeString()
    this.logMessages.unshift('[' + timestamp + '] ' + message)
    if (this.logMessages.length > 20) {
      this.logMessages.pop()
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
  // 4. 服务器配置
  // ============================================================

  showConfigDialog(): void {
    this.inputUrl = this.serverUrl
    this.showConfig = true
  }

  saveConfig(): void {
    let url: string = this.inputUrl.trim()
    if (url.endsWith('/')) {
      url = url.slice(0, -1)
    }
    this.serverUrl = url
    // 更新 DocumentManager 中的 API 地址
    const api: OfdApi = new OfdApi()
    api.setBaseUrl(url)
    this.officeImportManager = new OfficeImportManager(new OfficeImportApi(url))
    this.docManager = new DocumentManager()
    this.showConfig = false
    this.testResult = '✅ 服务器地址已更新：\n' + url
    this.addLog('🔧 地址已更新: ' + url)
  }

  // ============================================================
  // 5. UI 构建
  // ============================================================

  build() {
    Stack() {
      Column() {
        // 标题
        Text('🧪 OFD Studio 测试')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .margin({ top: 20 })

        // 服务器地址
        Row() {
          Text('🌐 ' + this.serverUrl)
            .fontSize(12)
            .fontColor('#666666')
            .width('70%')
          Button('⚙️')
            .width(36)
            .height(36)
            .fontSize(16)
            .onClick(() => {
              this.showConfigDialog()
            })
        }
        .width('90%')
        .justifyContent(FlexAlign.SpaceBetween)
        .margin({ top: 8, bottom: 12 })

        // 结果显示
        Text(this.testResult)
          .fontSize(16)
          .fontColor(
            this.testResult.includes('✅') ? '#00AA00' :
              this.testResult.includes('❌') ? '#FF0000' :
                this.testResult.includes('⏳') ? '#FF8800' :
                  '#333333'
          )
          .padding(16)
          .width('92%')
          .constraintSize({ minHeight: 100 })
          .backgroundColor('#F5F5F5')
          .borderRadius(8)
          .textAlign(TextAlign.Start)
          .lineHeight(24)
          .margin({ bottom: 16 })

        // 按钮
        Column({ space: 12 }) {
          Button(this.isLoading ? '测试中...' : '🔌 1. 健康检查')
            .width('80%')
            .height(48)
            .fontSize(16)
            .enabled(!this.isLoading)
            .onClick(() => {
              this.testHealth()
            })

          Button(this.isLoading ? '测试中...' : '📂 2. 选择文件解析')
            .width('80%')
            .height(48)
            .fontSize(16)
            .enabled(!this.isLoading)
            .onClick(() => {
              this.testParseFile()
            })

          Button('📋 3. 查看日志')
            .width('80%')
            .height(48)
            .fontSize(16)
            .onClick(() => {
              if (this.logMessages.length === 0) {
                this.testResult = '📭 暂无日志'
              } else {
                this.testResult = '📋 最近日志：\n' + this.logMessages.join('\n')
              }
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)

        Text('💡 先点 健康检查，再点 选择文件解析')
          .fontSize(12)
          .fontColor('#999999')
          .margin({ top: 20 })
          .textAlign(TextAlign.Center)
          .width('80%')
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16 })
      .justifyContent(FlexAlign.Start)

      // 配置对话框
      if (this.showConfig) {
        this.buildConfigDialog()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildConfigDialog() {
    Column() {
      // 遮罩层
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => {
          this.showConfig = false
        })

      // 对话框内容
      Column() {
        Text('⚙️ 服务器配置')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .margin({ bottom: 16 })

        Text('当前地址')
          .fontSize(14)
          .fontColor('#666666')
          .width('100%')
          .textAlign(TextAlign.Start)

        Text(this.serverUrl)
          .fontSize(14)
          .fontColor('#007AFF')
          .padding(10)
          .width('100%')
          .backgroundColor('#F0F0F0')
          .borderRadius(4)
          .margin({ bottom: 12 })

        Text('新地址')
          .fontSize(14)
          .fontColor('#666666')
          .width('100%')
          .textAlign(TextAlign.Start)

        TextInput({ text: this.inputUrl, placeholder: '输入服务器地址' })
          .width('100%')
          .height(40)
          .fontSize(14)
          .onChange((value: string) => {
            this.inputUrl = value
          })

        Text('格式：http://IP:端口/api/ofd')
          .fontSize(12)
          .fontColor('#999999')
          .width('100%')
          .textAlign(TextAlign.Start)
          .margin({ top: 4, bottom: 16 })

        Row({ space: 16 }) {
          Button('取消')
            .width('40%')
            .onClick(() => {
              this.showConfig = false
            })

          Button('保存')
            .width('40%')
            .backgroundColor('#007AFF')
            .onClick(() => {
              this.saveConfig()
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('85%')
      .padding(24)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: '30%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
    .justifyContent(FlexAlign.Start)
  }
}
