import util from '@ohos.util'

export class StampTemplate {
  id: string
  label: string
  color: string
  imageBase64: string

  constructor(id: string, label: string, color: string) {
    this.id = id
    this.label = label
    this.color = color
    this.imageBase64 = StampTemplate.createSvgBase64(label, color)
  }

  private static createSvgBase64(label: string, color: string): string {
    const svg: string =
      '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="180" viewBox="0 0 600 180">' +
      '<rect x="4" y="4" width="592" height="172" rx="12" fill="' + color + '"/>' +
      '<rect x="14" y="14" width="572" height="152" rx="7" fill="none" ' +
      'stroke="#FFFFFF" stroke-width="5"/>' +
      '<text x="300" y="94" fill="#FFFFFF" font-family="HarmonyOS Sans SC,sans-serif" ' +
      'font-size="68" font-weight="700" text-anchor="middle" dominant-baseline="middle">' +
      label + '</text></svg>'
    const encoder: util.TextEncoder = new util.TextEncoder()
    const helper: util.Base64Helper = new util.Base64Helper()
    return helper.encodeToStringSync(encoder.encode(svg))
  }
}

export class StampCatalog {
  static readonly SIGNING: StampTemplate[] = [
    new StampTemplate('accepted', '已接受', '#49A94F'),
    new StampTemplate('evidence', '证据', '#49A94F'),
    new StampTemplate('sign-here', '在此签名', '#49A94F'),
    new StampTemplate('initial', '初始', '#49A94F'),
    new StampTemplate('rejected', '已拒绝', '#DE493D')
  ]

  static readonly STANDARD: StampTemplate[] = [
    new StampTemplate('approved', '已批准', '#397FD3'),
    new StampTemplate('verified', '已核实', '#397FD3'),
    new StampTemplate('revised', '已修订', '#397FD3'),
    new StampTemplate('reviewed', '已审阅', '#397FD3'),
    new StampTemplate('received', '已接收', '#397FD3'),
    new StampTemplate('final', '最终', '#397FD3'),
    new StampTemplate('expired', '过期', '#397FD3'),
    new StampTemplate('draft', '草稿', '#397FD3'),
    new StampTemplate('confidential', '机密', '#397FD3'),
    new StampTemplate('completed', '已完成', '#397FD3'),
    new StampTemplate('void', '作废', '#DE493D'),
    new StampTemplate('urgent', '紧急', '#ED7D1A')
  ]

  static all(): StampTemplate[] {
    return StampCatalog.SIGNING.concat(StampCatalog.STANDARD)
  }

  static defaultStamp(): StampTemplate {
    return StampCatalog.STANDARD[0]
  }

  static findById(id: string): StampTemplate {
    const matched: StampTemplate | undefined =
      StampCatalog.all().find((item: StampTemplate) => item.id === id)
    return matched === undefined ? StampCatalog.defaultStamp() : matched
  }

  static findByImageBase64(imageBase64: string | undefined): StampTemplate | undefined {
    if (imageBase64 === undefined || imageBase64.length === 0) {
      return undefined
    }
    return StampCatalog.all().find(
      (item: StampTemplate) => item.imageBase64 === imageBase64)
  }
}
