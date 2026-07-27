@Component
export struct Toolbar {
  @Prop title: string = '未命名文档'
  @Prop zoom: number = 1.0
  @Prop currentPage: number = 0
  @Prop pageCount: number = 0
  @Prop isEditing: boolean = false
  @Prop viewMode: 'single' | 'continuous' = 'continuous'
  @Prop selectedAnnotationType: string = ''

  onBack?: () => void
  onSave?: () => void
  onExport?: () => void
  onToggleOutline?: () => void
  onToggleThumbnail?: () => void
  onSearch?: () => void

  onZoomIn?: () => void
  onZoomOut?: () => void
  onResetZoom?: () => void

  onPrevPage?: () => void
  onNextPage?: () => void
  onPageJump?: () => void

  onToggleEdit?: () => void
  onToggleView?: () => void
  onAnnotationSelect?: (type: string) => void

  build() {
    Column() {
      this.buildTopBar()
      this.buildBottomToolbar()
    }
  }

  // ============================================================
  // 顶部栏
  // ============================================================

  @Builder
  buildTopBar() {
    Row() {
      Button() {
        Image($r('app.media.ic_back'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onBack) this.onBack() })

      Text(this.title)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)

      Button() {
        Image($r('app.media.ic_save'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onSave) this.onSave() })

      Button() {
        Image($r('app.media.ic_export'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onExport) this.onExport() })

      Button() {
        Image($r('app.media.ic_outline'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onToggleOutline) this.onToggleOutline() })

      Button() {
        Image($r('app.media.ic_thumbnail'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onToggleThumbnail) this.onToggleThumbnail() })

      Button() {
        Image($r('app.media.ic_search'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => { if (this.onSearch) this.onSearch() })
    }
    .width('100%')
    .height(48)
    .padding({ left: 8, right: 8 })
    .backgroundColor('#F8F8F8')
    .border({ width: { bottom: 1 }, color: '#E8E8E8' })
  }

  // ============================================================
  // 底部工具栏
  // ============================================================

  @Builder
  buildBottomToolbar() {
    Row() {
      // 1. 编辑模式（图标切换）
      this.buildEditButton()

      Divider()
        .vertical(true)
        .height(24)
        .margin({ left: 4, right: 4 })
        .color('#E8E8E8')

      // 2. 标注
      this.buildAnnotationButton()

      Divider()
        .vertical(true)
        .height(24)
        .margin({ left: 4, right: 4 })
        .color('#E8E8E8')

      // 3. 缩放控制
      this.buildZoomControls()

      Divider()
        .vertical(true)
        .height(24)
        .margin({ left: 4, right: 4 })
        .color('#E8E8E8')

      // 4. 视图模式（图标切换）
      this.buildViewButton()

      Divider()
        .vertical(true)
        .height(24)
        .margin({ left: 4, right: 4 })
        .color('#E8E8E8')

      // 5. 页码控制
      this.buildPageControls()
    }
    .width('100%')
    .height(56)
    .padding({ left: 4, right: 4 })
    .backgroundColor('#F8F8F8')
    .border({ width: { top: 1 }, color: '#E8E8E8' })
    .justifyContent(FlexAlign.SpaceAround)
  }

  // ============================================================
  // 编辑模式按钮（图标切换）
  // ============================================================

  @Builder
  buildEditButton() {
    Column() {
      Button() {
        // ✅ 根据 isEditing 切换图标
        Image(this.isEditing ? $r('app.media.ic_edit_active') : $r('app.media.ic_edit'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => {
        if (this.onToggleEdit) this.onToggleEdit()
      })

      Text(this.isEditing ? '完成' : '编辑')
        .fontSize(10)
        .fontColor(this.isEditing ? '#E86F17' : '#666666')  // ✅ 编辑模式下橙色
        .margin({ top: 2 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  // ============================================================
  // 视图模式按钮（图标切换）
  // ============================================================

  @Builder
  buildViewButton() {
    Column() {
      Button() {
        // ✅ 根据 viewMode 切换图标
        Image(this.viewMode === 'continuous' ? $r('app.media.ic_view_continuous') : $r('app.media.ic_view_single'))
          .width(24)
          .height(24)
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => {
        if (this.onToggleView) this.onToggleView()
      })

      Text(this.viewMode === 'continuous' ? '连续' : '单页')
        .fontSize(10)
        .fontColor('#666666')
        .margin({ top: 2 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  // ============================================================
  // 标注按钮（直接打开批注工具栏）
  // ============================================================

  @Builder
  buildAnnotationButton() {
    Column() {
      Button() {
        Image($r('app.media.ic_annotation'))
          .width(24)
          .height(24)
          .fillColor(this.selectedAnnotationType !== '' ? '#E86F17' : '#666666')
      }
      .backgroundColor(Color.Transparent)
      .onClick(() => {
        // 如果已经选中了标注类型，点击取消（退出标注模式）
        if (this.selectedAnnotationType !== '') {
          if (this.onAnnotationSelect) {
            this.onAnnotationSelect(this.selectedAnnotationType)  // 传入当前类型，触发取消
          }
        } else {
          // 未选中时，默认进入高亮标注模式
          if (this.onAnnotationSelect) {
            this.onAnnotationSelect('HIGHLIGHT')
          }
        }
      })

      Text(this.selectedAnnotationType !== '' ? '取消' : '标注')
        .fontSize(10)
        .fontColor(this.selectedAnnotationType !== '' ? '#E86F17' : '#666666')
        .margin({ top: 2 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  // ============================================================
  // 缩放控制
  // ============================================================

  @Builder
  buildZoomControls() {
    Row() {
      Button() {
        Image($r('app.media.ic_zoom_out'))
          .width(20)
          .height(20)
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .backgroundColor('#F0F0F0')
      .onClick(() => {
        if (this.onZoomOut) this.onZoomOut()
      })

      Text(`${(this.zoom * 100).toFixed(0)}%`)
        .fontSize(12)
        .fontColor('#333333')
        .width(44)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          if (this.onResetZoom) this.onResetZoom()
        })

      Button() {
        Image($r('app.media.ic_zoom_in'))
          .width(20)
          .height(20)
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .backgroundColor('#F0F0F0')
      .onClick(() => {
        if (this.onZoomIn) this.onZoomIn()
      })
    }
    .alignItems(VerticalAlign.Center)
  }

  // ============================================================
  // 页码控制
  // ============================================================

  @Builder
  buildPageControls() {
    Row() {
      Button() {
        Image($r('app.media.ic_prev'))
          .width(20)
          .height(20)
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .backgroundColor('#F0F0F0')
      .enabled(this.currentPage > 0)
      .onClick(() => {
        if (this.onPrevPage) this.onPrevPage()
      })

      Text(`${this.currentPage + 1}/${this.pageCount}`)
        .fontSize(12)
        .fontColor('#007AFF')
        .width(50)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          if (this.onPageJump) this.onPageJump()
        })

      Button() {
        Image($r('app.media.ic_next'))
          .width(20)
          .height(20)
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .backgroundColor('#F0F0F0')
      .enabled(this.currentPage < this.pageCount - 1)
      .onClick(() => {
        if (this.onNextPage) this.onNextPage()
      })
    }
    .alignItems(VerticalAlign.Center)
  }
}
