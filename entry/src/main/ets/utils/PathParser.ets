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

    const tokens: string[] | null = pathData.match(/[MmLlCcQqAaZz]|[\d.]+/g)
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
          points: points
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
          if (len >= 2) {
            const x: number = pts[0] * MM_TO_PX * scale + offsetX
            const y: number = pts[1] * MM_TO_PX * scale + offsetY
            currentX = x
            currentY = y
            startX = x
            startY = y
            ctx.moveTo(x, y)
          }
          break

        case 'L':
          if (len >= 2) {
            const x: number = pts[0] * MM_TO_PX * scale + offsetX
            const y: number = pts[1] * MM_TO_PX * scale + offsetY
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
          if (len >= 6) {
            const cp1x: number = pts[0] * MM_TO_PX * scale + offsetX
            const cp1y: number = pts[1] * MM_TO_PX * scale + offsetY
            const cp2x: number = pts[2] * MM_TO_PX * scale + offsetX
            const cp2y: number = pts[3] * MM_TO_PX * scale + offsetY
            const x: number = pts[4] * MM_TO_PX * scale + offsetX
            const y: number = pts[5] * MM_TO_PX * scale + offsetY
            ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, x, y)
            currentX = x
            currentY = y
          }
          break

        case 'Q':
          if (len >= 4) {
            const cpx: number = pts[0] * MM_TO_PX * scale + offsetX
            const cpy: number = pts[1] * MM_TO_PX * scale + offsetY
            const x: number = pts[2] * MM_TO_PX * scale + offsetX
            const y: number = pts[3] * MM_TO_PX * scale + offsetY
            ctx.quadraticCurveTo(cpx, cpy, x, y)
            currentX = x
            currentY = y
          }
          break

        case 'A':
          if (len >= 7) {
            const x: number = pts[5] * MM_TO_PX * scale + offsetX
            const y: number = pts[6] * MM_TO_PX * scale + offsetY
            ctx.lineTo(x, y)
            currentX = x
            currentY = y
            console.warn('[PathParser] A 命令暂未完整支持，使用直线代替')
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