// utils/ProgressSimulator.ets

export class ProgressSimulator {
  private progress: number = 0
  private timer: number = -1
  private readonly target: number = 80
  private readonly increment: number = 1
  private readonly intervalMs: number = 40        // 原来 100，加快
  private onProgress?: (progress: number) => void
  private onComplete?: () => void
  private isFinished: boolean = false
  private startTime: number = 0

  /**
   * 启动进度模拟
   * @param onProgress 进度更新回调 (0-100)
   * @param onComplete 进度达到100时的回调
   */
  start(onProgress?: (progress: number) => void, onComplete?: () => void): void {
    this.progress = 0
    this.isFinished = false
    this.onProgress = onProgress
    this.onComplete = onComplete
    this.startTime = Date.now()

    this.stop()

    this.timer = setInterval(() => {
      if (this.isFinished) {
        return
      }

      if (this.progress < this.target) {
        // 步长从 0.5~1.3 改为 1.5~3.0，速度更快
        const step = 1.5 + Math.random() * 1.5   // 范围 1.5 ~ 3.0
        this.progress = Math.min(this.progress + step, this.target)
        this.progress = Math.round(this.progress * 10) / 10
        if (this.onProgress) {
          this.onProgress(this.progress)
        }
      }
    }, this.intervalMs)
  }

  /**
   * 标记加载完成，快速跳到100%
   */
  finish(): void {
    if (this.isFinished) {
      return
    }

    this.isFinished = true
    this.stop()

    const startProgress = this.progress
    const steps = 8               // 原来 10，减少步数
    let stepCount = 0

    const fastTimer = setInterval(() => {
      stepCount++
      const progress = startProgress + (100 - startProgress) * (stepCount / steps)
      this.progress = Math.min(Math.round(progress * 10) / 10, 100)
      if (this.onProgress) {
        this.onProgress(this.progress)
      }

      if (this.progress >= 100) {
        clearInterval(fastTimer)
        if (this.onComplete) {
          this.onComplete()
        }
      }
    }, 30)   // 原来 50，加快
  }

  /**
   * 获取当前进度
   */
  getProgress(): number {
    return this.progress
  }

  /**
   * 停止进度模拟
   */
  stop(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer)
      this.timer = -1
    }
  }

  /**
   * 重置
   */
  reset(): void {
    this.stop()
    this.progress = 0
    this.isFinished = false
  }
}