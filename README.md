# OFD Studio 鸿蒙移动端开发
>文档版本：v1.0 | 更新日期：2026-07-14 | 适用项目：OdfStudioHarmony
---
## 一、项目简介
“OFD Studio鸿蒙移动端” 是一款基于 “HarmonyOS NEXT” 原生开发的OFD文档阅读与编辑工具。项目依托已有的Spring Boot后端服务（36 个REST API），在鸿蒙平台上实现OFD/PDF文档的打开、渲染、批注、编辑、转换、合并拆分、签章验证等全流程功能，对标主流PDF编辑器的核心体验。
本作品是 “2026年本科生科研实训” 的产出成果，旨在填补国产版式文档工具在鸿蒙移动端生态的空白。
## 二、项目目标
| 目标 | 说明 |
| :------| :--- |
| 全量API对接 | 覆盖后端全部 36 个 REST 接口，无遗漏 |
| 核心功能复现 | 对照 Web 端功能清单，实现 50+ 项必做功能 |
| 原生体验 | 利用鸿蒙 ArkUI 和 Canvas 实现流畅的文档阅读与批注体验 |
| 团队协作 | 三人均衡分工，Git Feature 分支并行开发 |
## 三、文件目录结构
```
entry/src/main/ets/
│
├── api/                            # 网络层
│   ├── OfdApi.ets                  # 36 个接口封装
│   ├── OfdAnnotationApiAdapter.ets # 批注 API 适配器
│   └── OfficeImportApi.ets         # Office 文档导入 API
│
├── business/                       # 业务逻辑层
│   ├── DocumentManager.ets         # 文档管理（打开/保存/渲染）
│   ├── AnnotationManager.ets       # 批注管理（CRUD + 类型处理）
│   ├── AnnotationFactory.ets      # 批注工厂
│   ├── AnnotationRenderEngine.ets  # 批注渲染引擎
│   ├── AnnotationUiController.ets  # 批注 UI 控制器
│   ├── AnnotationValidator.ets     # 批注验证器
│   ├── DocumentToolsManager.ets    # 文档工具管理
│   ├── ExportManager.ets           # 导出/转换/安全
│   ├── ExportConvertManager.ets    # 格式转换管理
│   ├── OfficeImportManager.ets     # Office 导入管理
│   └── SignWatermarkManager.ets    # 签章/水印管理
│
├── components/                     # 可复用组件层
│   ├── Toolbar.ets                 # 顶部工具栏
│   ├── BottomBar.ets               # 底部操作栏
│   ├── PageCanvas.ets              # 页面画布
│   ├── PagePanel.ets               # 页面面板
│   ├── AnnotationPanel.ets         # 批注面板
│   ├── AnnotationInputPanel.ets    # 批注输入面板
│   ├── AnnotationReplyPanel.ets     # 批注回复面板
│   ├── AnnotationToolbar.ets       # 批注绘制工具栏
│   ├── AnnotationCanvasRenderer.ets # 批注画布渲染器
│   ├── DocumentActionPanel.ets     # 文档操作面板
│   ├── ElementEditToolbar.ets      # 元素编辑工具栏
│   ├── ElementEditor.ets           # 元素编辑器
│   ├── OutlinePanel.ets            # 书签大纲面板
│   ├── ThumbnailPanel.ets          # 缩略图面板
│   ├── PageJumpDialog.ets          # 页面跳转对话框
│   ├── StampPickerPanel.ets        # 印章选择面板
│   └── PdfViewer.ets               # PDF 查看器
│
├── model/                          # 数据模型
│   ├── OfdTypes.ets                # OFD 类型定义
│   ├── AnnotationTypes.ets         # 批注类型定义
│   ├── AnnotationRenderTypes.ets   # 批注渲染类型
│   ├── AnnotationUiTypes.ets       # 批注 UI 类型
│   ├── DocumentToolTypes.ets       # 文档工具类型
│   ├── ExportConvertTypes.ets      # 导出转换类型
│   ├── SignWatermarkTypes.ets      # 签章水印类型
│   └── StampTypes.ets              # 印章类型
│
├── pages/                          # 页面层
│   ├── Index.ets                   # 首页（文件选择 + 基本入口）
│   └── EditorPage.ets              # 编辑器页面（核心工作区）
│
├── store/                          # 全局状态管理
│   └── AppState.ets                # AppStorage 全局状态
│
├── utils/                          # 工具函数
│   ├── CoordinateUtil.ets          # mm ↔ px 换算
│   ├── RenderUtil.ets              # 页面渲染引擎
│   ├── PathParser.ets              # PATH 路径解析
│   ├── FileUtil.ets                # 文件读写工具
│   ├── ElementHitTestUtil.ets      # 元素碰撞检测
│   └── ProgressSimulator.ets       # 进度模拟器
│
├── entryability/                   # 应用入口
│   └── EntryAbility.ets
│
└── entrybackupability/             # 备份能力
    └── EntryBackupAbility.ets
```

---
## 四、成员分工
#### A.魏欣岳
| 模块 | 具体任务 | 对应文件 | 涉及 API |
|------|---------|---------|----------|
| 数据模型 | 定义所有 TypeScript 类型 | `model/OfdTypes.ets` | 全部 |
| 网络层 | 封装 36 个 API | `api/OfdApi.ets` | #1～#36 |
| 文档管理 | 打开/解析/保存/页面管理 | `business/DocumentManager.ets` | #2 #3 #4 #17 |
| 全局状态 | AppStorage 状态管理 | `store/AppState.ets` | 全部 |
| 工具函数 | 坐标换算、文件工具 | `utils/CoordinateUtil.ets`, `FileUtil.ets` | — |
| 首页 | 文件选择 + 入口 | `pages/Index.ets` | #1 #2 #3 |
| 集成 | 合并所有模块，确保联调 | 全局 | 全部 |
---
#### B.李想
| 模块 | 具体任务 | 对应文件 | 涉及 API |
|------|---------|---------|----------|
| 页面渲染引擎 | Canvas 绘制 TEXT/IMAGE/PATH/SEAL | `utils/RenderUtil.ets` | #2 解析结果 |
| PATH 解析 | 解析 SVG path 字符串 | `utils/PathParser.ets` | — |
| 编辑器页面 | 主编辑界面 + 画布 | `pages/EditorPage.ets` | #2 #4 |
| 视图交互 | 缩放/平移/翻页/旋转 | `pages/EditorPage.ets` | — |
| 缩略图面板 | 页面缩略图列表 | `components/ThumbnailPanel.ets` | #2 |
| 书签大纲 | 显示文档目录树 | `components/OutlinePanel.ets` | #2 `outlines` |
| 工具栏 | 顶部工具按钮 | `components/Toolbar.ets` | — |
| 连续滚动 | 连续滚动阅读模式 | `pages/EditorPage.ets` | — |
---
#### C.施梦颖
| 模块 | 具体任务 | 对应文件 | 涉及 API |
|------|---------|---------|----------|
| 批注管理 | CRUD + 13 种类型处理 | `business/AnnotationManager.ets` | #5～#16 |
| 批注面板 | 批注列表显示 | `components/AnnotationPanel.ets` | #5 #6 |
| 批注工具栏 | 选择类型/颜色/线宽/透明度 | `components/AnnotationToolbar.ets` | #7 #8 |
| 批注绘制 | 在画布上绘制批注 | `utils/RenderUtil.ets` | #5 #6 |
| 批注讨论 | 回复/编辑/删除 | `business/AnnotationManager.ets` | #11～#16 |
| 格式转换 | OFD↔PDF/Word/PPT/HTML/Text | `business/ExportManager.ets` | #24～#31 |
| 合并/拆分 | 文档合并拆分 | `business/ExportManager.ets` | #19～#22 |
| 提取页面 | 按页提取 | `business/ExportManager.ets` | #35 #36 |
| 签章/水印 | 验章/签章/水印 | `business/ExportManager.ets` | #32～#34 |
---
## 五、团队协作规范
| 前缀 | 说明 |
|------|------|
| `feat:` | 新增功能 |
| `fix:` | 修复 Bug |
| `docs:` | 文档更新 |
| `style:` | 代码格式调整 |
| `refactor:` | 代码重构 |
| `test:` | 测试相关 |
| `chore:` | 构建/工具链更新 |
## 六、验收清单
#### A、魏欣岳
- [ ] 36 个 API 全部封装完成
- [ ] 统一错误处理
- [ ] 超时配置合理
- [ ] 文件上传进度显示
---
#### B、李想
- [ ] TEXT 正确渲染
- [ ] IMAGE 正确渲染
- [ ] PATH 正确渲染
- [ ] SEAL 正确渲染
- [ ] 缩放/平移/翻页流畅
- [ ] 书签大纲正确展示
---
#### C、施梦颖
- [ ] 13 种批注类型全部可创建
- [ ] 批注 CRUD 完整
- [ ] 批注讨论完整
- [ ] 格式转换可用
- [ ] 合并/拆分/提取可用
- [ ] 签章/水印可用
---
#### D、整体项目
- [ ] 模拟器/真机可运行
- [ ] GitHub 仓库完整
- [ ] README 含分工/构建步骤
- [ ] API 对接清单完整
- [ ] 功能清单完整
- [ ] 答辩可演示
---
## 七、构建步骤
## 八、API 地址配置
本项目后端服务已部署在公网服务器，默认地址为：http://82.156.210.167:8080/api/ofd，
模拟器可直接使用此地址。真机调试时，需改为电脑的局域网 IP