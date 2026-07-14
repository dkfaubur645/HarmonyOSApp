// entry/src/main/ets/api/OfdApi.ets
import http from '@ohos.net.http';

export class OfdApi {
  private baseUrl: string;

  // 构造函数默认使用线上服务器（模拟器可直接用）
  constructor(baseUrl: string = 'http://82.156.210.167:8080/api/ofd') {
    this.baseUrl = baseUrl;
  }

  /**
   * 健康检查 - 测试服务器是否连通
   * GET /health
   */
  async health(): Promise<string> {
    const client = http.createHttp();
    try {
      const response = await client.request(`${this.baseUrl}/health`, {
        method: http.RequestMethod.GET,
        connectTimeout: 10_000, // 10秒超时
        readTimeout: 10_000,
      });

      // 检查状态码
      if (response.responseCode !== 200) {
        const errorMsg = typeof response.result === 'string'
          ? response.result
          : `HTTP ${response.responseCode}`;
        throw new Error(errorMsg);
      }

      // 返回结果（预期是 "OFD Editor Backend Running!"）
      return response.result as string;
    } finally {
      // 释放资源
      client.destroy();
    }
  }
}