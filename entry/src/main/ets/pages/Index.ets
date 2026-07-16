// pages/Index.ets

import { DocumentManager } from '../business/DocumentManager'
import { AppState } from '../store/AppState'
import { OfdApi } from '../api/OfdApi'
import picker from '@ohos.file.picker'
import { BusinessError } from '@ohos.base'
import { isOfdFile, isPdfFile } from '../utils/FileUtil'
import { AnnotationDTO } from '../model/OfdTypes'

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
  @State testMode: boolean = false
  @State fileId: string = ''
  @State fileUri: string = ''
  @State fileName: string = ''
  @State apiTestResults: string[] = []

  // ===== 管理器 =====
  private docManager: DocumentManager = new DocumentManager()
  private state: AppState = AppState.getInstance()
  private api: OfdApi = new OfdApi()

  // ============================================================
  // 1. 健康检查
  // ============================================================

  async testHealth(): Promise<void> {
    this.addLog('🔍 开始健康检查...')
    this.isLoading = true
    this.testResult = '⏳ 正在连接服务器...'

    try {
      const result: string = await this.api.health()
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

  async selectAndOpenFile(): Promise<void> {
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

      this.fileUri = uris[0]
      this.fileName = this.fileUri.substring(this.fileUri.lastIndexOf('/') + 1) || 'doc.ofd'
      this.addLog('📄 选择文件: ' + this.fileName)

      if (!isOfdFile(this.fileName) && !isPdfFile(this.fileName)) {
        throw new Error('请选择 .ofd 或 .pdf 文件')
      }

      this.testResult = '⏳ 正在解析 ' + this.fileName + '...'

      if (isPdfFile(this.fileName)) {
        await this.docManager.openPdf(this.fileUri, this.fileName)
      } else {
        await this.docManager.openOfd(this.fileUri, this.fileName)
      }

      this.fileId = this.state.fileId

      this.testResult =
        '✅ 解析成功！\n' +
          '📄 文件名：' + this.fileName + '\n' +
          '🆔 fileId：' + this.fileId + '\n' +
          '📑 总页数：' + String(this.state.getPageCount()) + '\n' +
          '📌 标题：' + this.state.title

      this.addLog('✅ 解析成功: fileId=' + this.fileId + ', 页数=' + String(this.state.getPageCount()))
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.testResult = '❌ 解析失败：\n' + (error.message || String(err))
      this.addLog('❌ 解析失败: ' + (error.message || String(err)))
    } finally {
      this.isLoading = false
    }
  }

  // ============================================================
  // 3. API 测试模式
  // ============================================================

  toggleTestMode(): void {
    this.testMode = !this.testMode
    if (this.testMode) {
      this.testResult = '🧪 API 测试模式已开启\n选择要测试的接口...'
    } else {
      this.testResult = '已退出测试模式'
    }
  }

  apiAddResult(name: string, status: string, message: string): void {
    const timestamp: string = new Date().toLocaleTimeString()
    const icon: string = status === 'success' ? '✅' : '❌'
    this.apiTestResults.unshift('[' + timestamp + '] ' + icon + ' ' + name + ': ' + message)
    if (this.apiTestResults.length > 20) {
      this.apiTestResults.pop()
    }
    this.testResult = '📋 测试结果：\n' + this.apiTestResults.join('\n')
    this.addLog(name + ': ' + message)
  }

  // #5 获取单页批注
  async apiTestGetPageAnnotations(): Promise<void> {
    if (!this.fileId) {
      this.apiAddResult('GET /annotations', 'error', '请先解析文件获取 fileId')
      return
    }
    try {
      const data: AnnotationDTO[] = await this.api.getPageAnnotations(this.fileId, 0)
      this.apiAddResult('GET /annotations', 'success', '第1页有 ' + data.length + ' 条批注')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('GET /annotations', 'error', error.message || String(err))
    }
  }

  // pages/Index.ets

  /**
   * #6 GET /{fileId}/annotations/all
   * 获取全部批注
   */
  async apiTestGetAllAnnotations(): Promise<void> {
    if (!this.fileId) {
      this.apiAddResult('GET /annotations/all', 'error', '请先解析文件获取 fileId')
      return
    }
    try {
      const data: Record<number, AnnotationDTO[]> = await this.api.getAllAnnotations(this.fileId)
      let total: number = 0
      const pageKeys: string[] = Object.keys(data)
      for (const key of pageKeys) {
        const pageData: AnnotationDTO[] | undefined = data[Number(key)]
        if (pageData) {
          total += pageData.length
        }
      }
      this.apiAddResult('GET /annotations/all', 'success', '共 ' + String(total) + ' 条批注，分布在 ' + String(pageKeys.length) + ' 页')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('GET /annotations/all', 'error', error.message || String(err))
    }
  }
  // #7 新增批注
  async apiTestPostAnnotation(): Promise<void> {
    if (!this.fileId) {
      this.apiAddResult('POST /annotations', 'error', '请先解析文件获取 fileId')
      return
    }
    try {
      const data: AnnotationDTO = await this.api.postAnnotation(this.fileId, {
        type: 'STICKYNOTE',
        pageIndex: 0,
        x: 20,
        y: 30,
        width: 40,
        height: 30,
        content: '测试批注',
        color: '#FFF59D',
        opacity: 0.9
      })
      this.apiAddResult('POST /annotations', 'success', '批注ID=' + (data.id || '未知'))
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /annotations', 'error', error.message || String(err))
    }
  }

  // #17 导出 OFD
  async apiTestExportOfd(): Promise<void> {
    if (!this.fileId) {
      this.apiAddResult('GET /export', 'error', '请先解析文件获取 fileId')
      return
    }
    try {
      const data: ArrayBuffer = await this.api.exportWithAnnotations(this.fileId)
      this.apiAddResult('GET /export', 'success', '导出成功，大小=' + data.byteLength + ' bytes')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('GET /export', 'error', error.message || String(err))
    }
  }

  // #18 导出 PDF
  async apiTestExportPdf(): Promise<void> {
    if (!this.fileId) {
      this.apiAddResult('POST /export-pdf', 'error', '请先解析文件获取 fileId')
      return
    }
    try {
      const data: ArrayBuffer = await this.api.exportPdf(this.fileId)
      this.apiAddResult('POST /export-pdf', 'success', '导出成功，大小=' + data.byteLength + ' bytes')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /export-pdf', 'error', error.message || String(err))
    }
  }

  // #24 OFD → PDF
  async apiTestToPdf(): Promise<void> {
    if (!this.fileUri) {
      this.apiAddResult('POST /to-pdf', 'error', '请先选择并解析文件')
      return
    }
    try {
      const data: ArrayBuffer = await this.api.toPdf(this.fileUri, this.fileName)
      this.apiAddResult('POST /to-pdf', 'success', '转换成功，大小=' + data.byteLength + ' bytes')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /to-pdf', 'error', error.message || String(err))
    }
  }

  // #26 OFD → Word
  async apiTestOfdToWord(): Promise<void> {
    if (!this.fileUri || !isOfdFile(this.fileName)) {
      this.apiAddResult('POST /ofd-to-word', 'error', '请先选择 OFD 文件')
      return
    }
    try {
      const data: ArrayBuffer = await this.api.ofdToWord(this.fileUri, this.fileName)
      this.apiAddResult('POST /ofd-to-word', 'success', '转换成功，大小=' + data.byteLength + ' bytes')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /ofd-to-word', 'error', error.message || String(err))
    }
  }

  // #19 合并 OFD
  async apiTestMergeOfd(): Promise<void> {
    this.apiAddResult('POST /merge', 'error', '请使用 Apifox 测试合并功能（需要多个文件）')
  }

  // #32 验证签章
  async apiTestVerifySignature(): Promise<void> {
    if (!this.fileUri) {
      this.apiAddResult('POST /verify-signature', 'error', '请先选择并解析文件')
      return
    }
    try {
      const data = await this.api.verifySignature(this.fileUri, this.fileName)
      this.apiAddResult('POST /verify-signature', 'success', 'signed=' + data.signed + ', valid=' + data.valid)
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /verify-signature', 'error', error.message || String(err))
    }
  }

  // #34 添加水印
  async apiTestWatermark(): Promise<void> {
    if (!this.fileUri) {
      this.apiAddResult('POST /watermark-ofd', 'error', '请先选择并解析文件')
      return
    }
    try {
      const data: ArrayBuffer = await this.api.watermarkOfd({
        fileUri: this.fileUri,
        fileName: this.fileName,
        text: '测试水印',
        opacity: 0.5
      })
      this.apiAddResult('POST /watermark-ofd', 'success', '水印添加成功，大小=' + data.byteLength + ' bytes')
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.apiAddResult('POST /watermark-ofd', 'error', error.message || String(err))
    }
  }

  // ============================================================
  // 日志管理
  // ============================================================

  addLog(message: string): void {
    const timestamp: string = new Date().toLocaleTimeString()
    this.logMessages.unshift('[' + timestamp + '] ' + message)
    if (this.logMessages.length > 50) {
      this.logMessages.pop()
    }
  }

  // ============================================================
  // 服务器配置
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
    this.api.setBaseUrl(url)
    this.docManager = new DocumentManager()
    this.showConfig = false
    this.testResult = '✅ 服务器地址已更新：\n' + url
    this.addLog('🔧 地址已更新: ' + url)
  }

  // ============================================================
  // UI 构建
  // ============================================================

  build() {
    Stack() {
      Column() {
        // 标题 + 模式切换
        Row() {
          Text(this.testMode ? '🧪 API 测试模式' : '📄 OFD Studio 测试')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)

          Button(this.testMode ? '📄 切换首页' : '🧪 API测试')
            .fontSize(14)
            .height(36)
            .backgroundColor(this.testMode ? '#FF6B6B' : '#007AFF')
            .onClick(() => { this.toggleTestMode() })
        }
        .width('95%')
        .justifyContent(FlexAlign.SpaceBetween)
        .margin({ top: 16, bottom: 8 })

        // 服务器地址
        Row() {
          Text('🌐 ' + this.serverUrl)
            .fontSize(12)
            .fontColor('#666666')
            .width('70%')
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Button('⚙️')
            .width(36)
            .height(36)
            .fontSize(16)
            .onClick(() => { this.showConfigDialog() })
        }
        .width('95%')
        .justifyContent(FlexAlign.SpaceBetween)
        .margin({ bottom: 8 })

        // 结果显示
        Text(this.testResult)
          .fontSize(this.testMode ? 12 : 16)
          .fontColor(
            this.testResult.includes('✅') ? '#00AA00' :
              this.testResult.includes('❌') ? '#FF0000' :
                this.testResult.includes('⏳') ? '#FF8800' :
                  '#333333'
          )
          .padding(12)
          .width('95%')
          .constraintSize({ minHeight: this.testMode ? 150 : 100 })
          .backgroundColor('#F5F5F5')
          .borderRadius(8)
          .textAlign(TextAlign.Start)
          .lineHeight(24)
          .margin({ bottom: 8 })

        // === 普通模式按钮 ===
        if (!this.testMode) {
          Column({ space: 8 }) {
            Button(this.isLoading ? '测试中...' : '🔌 1. 健康检查')
              .width('90%')
              .height(44)
              .fontSize(16)
              .enabled(!this.isLoading)
              .onClick(() => { this.testHealth() })

            Button(this.isLoading ? '测试中...' : '📂 2. 选择文件解析')
              .width('90%')
              .height(44)
              .fontSize(16)
              .enabled(!this.isLoading)
              .onClick(() => { this.selectAndOpenFile() })

            Button('📋 查看日志 (' + this.logMessages.length + ')')
              .width('90%')
              .height(44)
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
        }

        // === API 测试模式按钮 ===
        if (this.testMode) {
          Column({ space: 4 }) {
            Text('📌 批注 API (需要先解析文件)')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .width('90%')
              .textAlign(TextAlign.Start)
              .margin({ top: 4, bottom: 2 })

            Row({ space: 4 }) {
              Button('GET /annotations')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestGetPageAnnotations() })
              Button('GET /annotations/all')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestGetAllAnnotations() })
            }
            .width('95%')

            Row({ space: 4 }) {
              Button('POST /annotations')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestPostAnnotation() })
              Button('GET /export')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestExportOfd() })
            }
            .width('95%')

            Text('📌 导出/转换 (需要先解析文件)')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .width('90%')
              .textAlign(TextAlign.Start)
              .margin({ top: 4, bottom: 2 })

            Row({ space: 4 }) {
              Button('POST /export-pdf')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestExportPdf() })
              Button('POST /to-pdf')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestToPdf() })
            }
            .width('95%')

            Row({ space: 4 }) {
              Button('OFD→Word')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestOfdToWord() })
              Button('验签')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestVerifySignature() })
            }
            .width('95%')

            Row({ space: 4 }) {
              Button('水印')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestWatermark() })
              Button('合并(需多文件)')
                .fontSize(12)
                .height(32)
                .layoutWeight(1)
                .onClick(() => { this.apiTestMergeOfd() })
            }
            .width('95%')

            Button('🗑️ 清空测试结果')
              .fontSize(12)
              .height(32)
              .width('95%')
              .backgroundColor('#FF6B6B')
              .onClick(() => {
                this.apiTestResults = []
                this.testResult = '🧪 测试结果已清空'
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
        }

        // 底部提示
        Text('💡 ' + (this.testMode ? '点击按钮测试对应 API' : '先点 健康检查，再点 选择文件解析'))
          .fontSize(11)
          .fontColor('#999999')
          .margin({ top: 8 })
          .textAlign(TextAlign.Center)
          .width('90%')
      }
      .width('100%')
      .height('100%')
      .padding({ left: 8, right: 8 })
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
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => { this.showConfig = false })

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
          .onChange((value: string) => { this.inputUrl = value })

        Text('格式：http://IP:端口/api/ofd')
          .fontSize(12)
          .fontColor('#999999')
          .width('100%')
          .textAlign(TextAlign.Start)
          .margin({ top: 4, bottom: 16 })

        Row({ space: 16 }) {
          Button('取消')
            .width('40%')
            .onClick(() => { this.showConfig = false })

          Button('保存')
            .width('40%')
            .backgroundColor('#007AFF')
            .onClick(() => { this.saveConfig() })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('85%')
      .padding(24)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ top: '25%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
    .justifyContent(FlexAlign.Start)
  }
}