// model/EditToolTypes.ets

/**
 * 编辑工具类型
 */
export type EditToolType = 'PAGE' | 'INSERT' | 'TEXT' | 'IMAGE' | 'TABLE' | 'SHAPE'

/**
 * 编辑工具项配置
 */
export class EditToolItem {
  type: EditToolType
  label: string
  icon: Resource
  hasSubMenu: boolean

  constructor(type: EditToolType, label: string, icon: Resource, hasSubMenu: boolean = true) {
    this.type = type
    this.label = label
    this.icon = icon
    this.hasSubMenu = hasSubMenu
  }
}

/**
 * 编辑工具栏配置选项
 */
export class EditToolOptions {
  static toolItems(): EditToolItem[] {
    return [
      new EditToolItem('PAGE', '页面', $r('app.media.ic_page'), false),
      new EditToolItem('INSERT', '插入', $r('app.media.ic_insert'), true),
    ]
  }

  static subMenuItems(parentType: EditToolType): EditToolItem[] {
    switch (parentType) {
      case 'INSERT':
        return [
          new EditToolItem('TEXT', '文本', $r('app.media.ic_text'), false),
          new EditToolItem('IMAGE', '图片', $r('app.media.ic_image'), false),
          new EditToolItem('TABLE', '表格', $r('app.media.ic_table'), false),
          new EditToolItem('SHAPE', '形状', $r('app.media.ic_shape'), false),
        ]
      default:
        return []
    }
  }
}