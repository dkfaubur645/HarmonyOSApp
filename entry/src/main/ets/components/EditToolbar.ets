import { EditToolItem, EditToolOptions, EditToolType } from '../model/EditToolTypes'

/**
 * 编辑工具栏
 * 在编辑模式下底部弹出，提供页面操作和插入功能
 */
@Component
export struct EditToolbar {
  onToolSelect: (tool: EditToolItem) => void = (tool: EditToolItem): void => {}
  onClose: () => void = (): void => {}
  onOpenPagePanel: () => void = (): void => {}

  @State currentTool: EditToolType = 'INSERT'
  @State isSubMenuOpen: boolean = false
  @State subMenuItems: EditToolItem[] = []

  aboutToAppear(): void {
    this.subMenuItems = EditToolOptions.subMenuItems(this.currentTool)
  }

  private handleToolClick(tool: EditToolItem): void {
    if (tool.type === 'PAGE') {
      this.isSubMenuOpen = false
      this.onOpenPagePanel()
      console.info('[EditToolbar] 打开页面管理面板')
      return
    }

    if (tool.hasSubMenu) {
      if (this.currentTool === tool.type && this.isSubMenuOpen) {
        this.isSubMenuOpen = false
      } else {
        this.currentTool = tool.type
        this.subMenuItems = EditToolOptions.subMenuItems(tool.type)
        this.isSubMenuOpen = true
      }
    } else {
      this.onToolSelect(tool)
      this.isSubMenuOpen = false
      console.info('[EditToolbar] 选择工具:', tool.label)
    }
  }

  private handleSubToolClick(tool: EditToolItem): void {
    this.onToolSelect(tool)
    this.isSubMenuOpen = false
    console.info('[EditToolbar] 选择子工具:', tool.label)
  }

  build() {
    Column() {
      Row() {
        Text('编辑')
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)

        Button('收起')
          .fontSize(13)
          .height(32)
          .backgroundColor('#F0F0F0')
          .fontColor('#555555')
          .onClick(() => this.onClose())
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 8 })

      Scroll() {
        Row({ space: 12 }) {
          ForEach(EditToolOptions.toolItems(), (item: EditToolItem) => {
            Column() {
              Button() {
                Image(item.icon)
                  .width(24)
                  .height(24)
                  .fillColor(this.getToolIconColor(item))
              }
              .width(44)
              .height(44)
              .borderRadius(22)
              .backgroundColor(this.getToolBgColor(item))
              .onClick(() => {
                this.handleToolClick(item)
              })

              Text(item.label)
                .fontSize(12)
                .fontColor(this.getToolTextColor(item))
                .margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Center)
          }, (item: EditToolItem) => item.type)
        }
        .padding({ left: 14, right: 14 })
      }
      .width('100%')
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)

      if (this.isSubMenuOpen && this.subMenuItems.length > 0) {
        Divider()
          .color('#E8E8E8')
          .margin({ top: 4, bottom: 4 })

        Scroll() {
          Row({ space: 10 }) {
            ForEach(this.subMenuItems, (item: EditToolItem) => {
              Button(item.label)
                .fontSize(13)
                .height(34)
                .fontColor('#444444')
                .backgroundColor('#F2F2F2')
                .borderRadius(17)
                .onClick(() => {
                  this.handleSubToolClick(item)
                })
            }, (item: EditToolItem) => item.type + '_' + item.label)
          }
          .padding({ left: 14, right: 14 })
        }
        .width('100%')
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .padding({ bottom: 10 })
      }
    }
    .width('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius({ topLeft: 16, topRight: 16 })
    .shadow({ radius: 12, color: '#22000000', offsetY: -2 })
    .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))
  }

  private getToolIconColor(item: EditToolItem): string {
    return this.currentTool === item.type && this.isSubMenuOpen ? '#FFFFFF' : '#555555'
  }

  private getToolBgColor(item: EditToolItem): string {
    return this.currentTool === item.type && this.isSubMenuOpen ? '#E86F17' : '#F5F5F5'
  }

  private getToolTextColor(item: EditToolItem): string {
    return this.currentTool === item.type && this.isSubMenuOpen ? '#E86F17' : '#666666'
  }
}