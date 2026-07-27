import { OutlineItem } from '../model/OfdTypes'

interface IOutlineDataSource {
  totalCount(): number
  getData(index: number): OutlineItemWithLevel
  getFlatData(): OutlineItemWithLevel[]
  registerDataChangeListener(listener: DataChangeListener): void
  unregisterDataChangeListener(): void
}

interface DataChangeListener {
  onDataReloaded(): void
  onDataAdded(index: number): void
  onDataChanged(index: number): void
  onDataDeleted(index: number): void
  onDataMoved(from: number, to: number): void
}

interface OutlineItemWithLevel {
  item: OutlineItem
  level: number
}

class OutlineDataSource implements IOutlineDataSource {
  private dataArray: OutlineItemWithLevel[] = []
  private listener: DataChangeListener | null = null

  constructor(outlines: OutlineItem[]) {
    this.dataArray = this.flattenOutlines(outlines)
  }

  private flattenOutlines(outlines: OutlineItem[], level: number = 0): OutlineItemWithLevel[] {
    const result: OutlineItemWithLevel[] = []
    for (const item of outlines) {
      result.push({ item, level })
      if (item.children && item.children.length > 0) {
        result.push(...this.flattenOutlines(item.children, level + 1))
      }
    }
    return result
  }

  getFlatData(): OutlineItemWithLevel[] {
    return this.dataArray
  }

  totalCount(): number {
    return this.dataArray.length
  }

  getData(index: number): OutlineItemWithLevel {
    return this.dataArray[index]
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listener = listener
  }

  unregisterDataChangeListener(): void {
    this.listener = null
  }
}

@Component
struct OutlineItemComponent {
  @Prop item: OutlineItem
  @Prop level: number
  @Prop isSelected: boolean
  @Prop isExpanded: boolean

  private onTap: () => void = (): void => {}

  build() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_arrow_down'))
        .rotate({ angle: this.isExpanded ? 0 : -90 })
        .width(16)
        .height(16)
        .fillColor('#999999')
        .opacity(this.item.children && this.item.children.length > 0 ? 1 : 0)

      Text(this.item.title)
        .fontSize(this.level === 0 ? 16 : this.level === 1 ? 15 : 14)
        .fontColor(this.isSelected ? '#E86F17' : '#333333')
        .fontWeight(this.level === 0 ? FontWeight.Medium : FontWeight.Normal)
        .layoutWeight(1)
        .textAlign(TextAlign.Start)

      Text(String(this.item.pageIndex + 1))
        .fontSize(12)
        .fontColor(this.isSelected ? '#E86F17' : '#999999')
    }
    .width('100%')
    .padding({ left: this.level * 16, right: 16 })
    .height(44)
    .alignItems(VerticalAlign.Center)
    .backgroundColor(this.isSelected ? '#FFF7ED' : '#FFFFFF')
    .onClick(() => {
      this.onTap()
    })
  }
}

@Component
export struct OutlinePanel {
  @Prop outlines: OutlineItem[] = []
  @Prop currentPageIndex: number = 0
  @Prop isLoading: boolean = false
  @Prop errorMessage: string = ''

  private onClose: () => void = (): void => {}
  private onJumpToPage: (pageIndex: number) => void = (): void => {}

  @State selectedIndex: number = -1
  @State dataSource: OutlineDataSource = new OutlineDataSource([])
  @State expandedLevels: Set<number> = new Set<number>()

  aboutToAppear(): void {
    this.dataSource = new OutlineDataSource(this.outlines)
    this.updateSelectedIndex()
  }

  aboutToReappear(): void {
    this.updateSelectedIndex()
  }

  private updateSelectedIndex(): void {
    const flatData = this.dataSource.getFlatData()
    for (let i = flatData.length - 1; i >= 0; i--) {
      if (flatData[i].item.pageIndex <= this.currentPageIndex) {
        this.selectedIndex = i
        return
      }
    }
    this.selectedIndex = -1
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Text('大纲')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor('#333333')

        Blank()

        Button() {
          Image($r('app.media.ic_close'))
            .width(20)
            .height(20)
            .fillColor('#999999')
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .backgroundColor('#F5F5F5')
        .onClick(() => {
          this.onClose()
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 20, bottom: 16 })
      .borderRadius({ topLeft: 16, topRight: 16 })

      if (this.isLoading) {
        Column() {
          Text('加载中...')
            .fontSize(14)
            .fontColor('#999999')
        }
        .width('100%')
        .height(200)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else if (this.errorMessage !== '') {
        Column() {
          Text(this.errorMessage)
            .fontSize(14)
            .fontColor('#D93025')
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .height(200)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(16)
      } else if (this.outlines.length === 0) {
        Column() {
          Image($r('app.media.ic_empty'))
            .width(64)
            .height(64)
            .fillColor('#DDDDDD')

          Text('暂无大纲')
            .fontSize(14)
            .fontColor('#999999')
            .margin({ top: 12 })
        }
        .width('100%')
        .height(200)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Column() {
            LazyForEach(this.dataSource, (itemWithLevel: OutlineItemWithLevel, index: number) => {
              OutlineItemComponent({
                item: itemWithLevel.item,
                level: itemWithLevel.level,
                isSelected: index === this.selectedIndex,
                isExpanded: this.expandedLevels.has(index),
                onTap: () => {
                  this.selectedIndex = index
                  this.expandedLevels.add(index)
                  this.onJumpToPage(itemWithLevel.item.pageIndex)
                }
              })
            }, (itemWithLevel: OutlineItemWithLevel, index: number) => index.toString())
          }
          .width('100%')
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Auto)
      }
    }
    .width(280)
    .height('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius({ topLeft: 16, topRight: 16, bottomLeft: 16, bottomRight: 16 })
    .shadow({ radius: 12, color: '#33000000', offsetX: -4 })
  }
}
