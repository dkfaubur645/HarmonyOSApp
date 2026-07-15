// pages/Index.ets

import { OfdApi } from '../api/OfdApi'
import { OfdDocumentDTO } from '../model/OfdTypes'
import picker from '@ohos.file.picker'
import { BusinessError } from '@ohos.base'
import { isOfdFile, isPdfFile } from '../utils/FileUtil'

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
  // 2. 解析 OFD/PDF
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

      if (!isOfdFile(fileName) && !isPdfFile(fileName)) {
        const errorMsg: string = '请选择 .ofd 或 .pdf 文件'
        throw new Error(errorMsg)
      }

      this.testResult = '⏳ 正在解析 ' + fileName + '...'

      let doc: OfdDocumentDTO | null = null

      if (isPdfFile(fileName)) {
        this.addLog('📄 调用 parsePdf...')
        doc = await this.api.parsePdf(fileUri, fileName)
      } else {
        this.addLog('📄 调用 parseOfd...')
        doc = await this.api.parseOfd(fileUri, fileName)
      }
      if (typeof doc === 'string') {
        doc = JSON.parse(doc)
        console.info('[Index] doc 已从字符串解析为对象')
      }
      if (doc) {
        console.info('[Index] doc 不为空，开始解析')
        console.info('[Index] doc.fileId 的值:', doc.fileId)
        console.info('[Index] doc.pageCount 的值:', doc.pageCount)
        console.info('[Index] typeof doc:', typeof doc)
        const fileId: string = doc.fileId
        const pageCount: number = doc.pageCount
        const title: string = doc.title || '未命名'

        this.testResult =
          '✅ 解析成功！\n' +
            '📄 文件名：' + fileName + '\n' +
            '🆔 fileId：' + fileId + '\n' +
            '📑 总页数：' + String(pageCount) + '\n' +
            '📌 标题：' + title
        console.info('[Index] this.testResult 已更新: ' + this.testResult)
        this.addLog('✅ 解析成功: fileId=' + fileId + ', 页数=' + String(pageCount))
      }
    } catch (err) {
      const error: BusinessError = err as BusinessError
      this.testResult = '❌ 解析失败：\n' + (error.message || String(err))
      this.addLog('❌ 解析失败: ' + (error.message || String(err)))
    } finally {
      this.isLoading = false
    }
  }

  // ============================================================
  // 3. 日志
  // ============================================================

  addLog(message: string): void {
    const timestamp: string = new Date().toLocaleTimeString()
    this.logMessages.unshift('[' + timestamp + '] ' + message)
    if (this.logMessages.length > 20) {
      this.logMessages.pop()
    }
  }

  // ============================================================
  // 4. UI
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
              this.inputUrl = this.serverUrl
              this.showConfig = true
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
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => {
          this.showConfig = false
        })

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
              let url: string = this.inputUrl.trim()
              if (url.endsWith('/')) {
                url = url.slice(0, -1)
              }
              this.serverUrl = url
              this.api.setBaseUrl(url)
              this.showConfig = false
              this.testResult = '✅ 服务器地址已更新：\n' + url
              this.addLog('🔧 地址已更新: ' + url)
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