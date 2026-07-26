// utils/PathParser.ets

const MM_TO_PX: number = 3.78

/**
 * 路径命令类型（使用显式联合类型，不采用索引访问）
 */
export type PathCommandType = 'M' | 'L' | 'C' | 'Q' | 'A' | 'Z'

export interface PathCommand {
  /** 命令类型 */
  type: PathCommandType  // ← 使用类型别名，不用索引访问
  /** 命令参数（坐标值） */
  points: number[]
  /** 是否为相对坐标命令 */
  relative: boolean
}

export class PathParser {
  /**
   * 解析 SVG 路径字符串为命令数组
   */
  static parse(pathData: string): PathCommand[] {
    const commands: PathCommand[] = []

    if (!pathData || pathData.trim() === '') {
      return commands
    }

    const tokens: string[] | null =
      pathData.match(/[MmLlCcQqAaZz]|[-+]?(?:\d*\.?\d+)(?:[eE][-+]?\d+)?/g)
    if (!tokens) {
      return commands
    }

    let i: number = 0
    while (i < tokens.length) {
      const token: string = tokens[i]
      i++
      if (token && token.match(/[MmLlCcQqAaZz]/)) {
        const cmdType: PathCommandType = token.toUpperCase() as PathCommandType  // ← 使用类型别名
        const points: number[] = []

        while (i < tokens.length && tokens[i] && !tokens[i].match(/[MmLlCcQqAaZz]/)) {
          const num: number = parseFloat(tokens[i])
          i++
          if (!isNaN(num)) {
            points.push(num)
          }
        }

        commands.push({
          type: cmdType,
          points: points,
          relative: token === token.toLowerCase()
        })
      }
    }

    return commands
  }

  /**
   * 将路径绘制到 Canvas
   * @param ctx Canvas 2D 上下文
   * @param pathData SVG 路径数据
   * @param scale 缩放比例
   * @param offsetX 水平偏移（用于元素位置）
   * @param offsetY 垂直偏移（用于元素位置）
   */
  static draw(
    ctx: CanvasRenderingContext2D,
    pathData: string,
    scale: number = 1.0,
    offsetX: number = 0,
    offsetY: number = 0
  ): void {
    const commands: PathCommand[] = PathParser.parse(pathData)
    if (commands.length === 0) {
      return
    }

    let currentX: number = offsetX
    let currentY: number = offsetY
    let startX: number = offsetX
    let startY: number = offsetY

    for (const cmd of commands) {
      const pts: number[] = cmd.points
      const len: number = pts.length

      switch (cmd.type) {
        case 'M':
          for (let index: number = 0; index + 1 < len; index += 2) {
            const baseX: number = cmd.relative ? currentX : offsetX
            const baseY: number = cmd.relative ? currentY : offsetY
            const x: number = pts[index] * MM_TO_PX * scale + baseX
            const y: number = pts[index + 1] * MM_TO_PX * scale + baseY
            currentX = x
            currentY = y
            if (index === 0) {
              startX = x
              startY = y
              ctx.moveTo(x, y)
            } else {
              ctx.lineTo(x, y)
            }
          }
          break

        case 'L':
          for (let index: number = 0; index + 1 < len; index += 2) {
            const baseX: number = cmd.relative ? currentX : offsetX
            const baseY: number = cmd.relative ? currentY : offsetY
            const x: number = pts[index] * MM_TO_PX * scale + baseX
            const y: number = pts[index + 1] * MM_TO_PX * scale + baseY
            currentX = x
            currentY = y
            ctx.lineTo(x, y)
          }
          break

        case 'Z':
          ctx.closePath()
          currentX = startX
          currentY = startY
          break

        case 'C':
          for (let index: number = 0; index + 5 < len; index += 6) {
            const baseX: number = cmd.relative ? currentX : offsetX
            const baseY: number = cmd.relative ? currentY : offsetY
            const cp1x: number = pts[index] * MM_TO_PX * scale + baseX
            const cp1y: number = pts[index + 1] * MM_TO_PX * scale + baseY
            const cp2x: number = pts[index + 2] * MM_TO_PX * scale + baseX
            const cp2y: number = pts[index + 3] * MM_TO_PX * scale + baseY
            const x: number = pts[index + 4] * MM_TO_PX * scale + baseX
            const y: number = pts[index + 5] * MM_TO_PX * scale + baseY
            ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, x, y)
            currentX = x
            currentY = y
          }
          break

        case 'Q':
          for (let index: number = 0; index + 3 < len; index += 4) {
            const baseX: number = cmd.relative ? currentX : offsetX
            const baseY: number = cmd.relative ? currentY : offsetY
            const cpx: number = pts[index] * MM_TO_PX * scale + baseX
            const cpy: number = pts[index + 1] * MM_TO_PX * scale + baseY
            const x: number = pts[index + 2] * MM_TO_PX * scale + baseX
            const y: number = pts[index + 3] * MM_TO_PX * scale + baseY
            ctx.quadraticCurveTo(cpx, cpy, x, y)
            currentX = x
            currentY = y
          }
          break

        case 'A':
          for (let index: number = 0; index + 6 < len; index += 7) {
            const baseX: number = cmd.relative ? currentX : offsetX
            const baseY: number = cmd.relative ? currentY : offsetY
            const x: number = pts[index + 5] * MM_TO_PX * scale + baseX
            const y: number = pts[index + 6] * MM_TO_PX * scale + baseY
            ctx.lineTo(x, y)
            currentX = x
            currentY = y
          }
          break

        default:
          console.warn('[PathParser] 未知命令:', cmd.type)
          break
      }
    }
  }

  /**
   * 获取路径中的点坐标数组
   */
  static getPoints(pathData: string, scale: number = 1.0): [number, number][] {
    const points: [number, number][] = []
    const commands: PathCommand[] = PathParser.parse(pathData)

    for (const cmd of commands) {
      if (cmd.type === 'M' || cmd.type === 'L') {
        const pts: number[] = cmd.points
        for (let i: number = 0; i < pts.length; i += 2) {
          if (i + 1 < pts.length) {
            const x: number = pts[i] * scale
            const y: number = pts[i + 1] * scale
            points.push([x, y])
          }
        }
      }
    }

    return points
  }

  /**
   * 检查路径是否闭合
   */
  static isClosed(pathData: string): boolean {
    return pathData.toUpperCase().includes('Z')
  }

  /**
   * 获取路径命令数量
   */
  static getCommandCount(pathData: string): number {
    return PathParser.parse(pathData).length
  }
}
