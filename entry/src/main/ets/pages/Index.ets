// entry/src/main/ets/pages/Index.ets
import { OfdApi } from '../api/OfdApi';

@Entry
@Component
struct Index {
  @State statusMessage: string = '点击下方按钮测试连接';
  @State isLoading: boolean = false;
  @State serverUrl: string = 'http://82.156.210.167:8080/api/ofd';

  // 创建 API 实例
  private api = new OfdApi(this.serverUrl);

  async testConnection() {
    this.isLoading = true;
    this.statusMessage = '⏳ 正在连接服务器...';

    try {
      const result = await this.api.health();
      this.statusMessage = `✅ 连接成功！\n服务器响应：${result}`;
      console.info('健康检查通过:', result);
    } catch (error) {
      const errMsg = error instanceof Error ? error.message : String(error);
      this.statusMessage = `❌ 连接失败：\n${errMsg}`;
      console.error('健康检查失败:', errMsg);
    } finally {
      this.isLoading = false;
    }
  }

  build() {
    Column() {
      Text('OFD Studio 鸿蒙版')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 30, bottom: 10 })

      Text(`服务器地址：${this.serverUrl}`)
        .fontSize(14)
        .fontColor('#666666')
        .margin({ bottom: 30 })

      // 状态显示框
      Text(this.statusMessage)
        .fontSize(16)
        .fontColor(
          this.statusMessage.includes('✅') ? '#00AA00' :
            this.statusMessage.includes('❌') ? '#FF0000' :
              '#333333'
        )
        .padding(20)
        .width('90%')
        .backgroundColor('#F5F5F5')
        .borderRadius(8)
        .margin({ bottom: 30 })
        .textAlign(TextAlign.Center)

      Button(this.isLoading ? '连接中...' : '🔌 测试服务器连接')
        .fontSize(18)
        .width('80%')
        .height(50)
        .enabled(!this.isLoading)
        .onClick(() => {
          this.testConnection();
        })

      Text('💡 真机调试请修改 serverUrl 为电脑局域网 IP')
        .fontSize(12)
        .fontColor('#999999')
        .margin({ top: 40 })
        .textAlign(TextAlign.Center)
        .width('80%')
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(20)
  }
}