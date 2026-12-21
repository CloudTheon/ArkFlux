# ArkFlux for HarmonyOS

本地优先的 RAG 增强多智能体问答系统。基于 HarmonyOS Stage 模型（ArkTS / ArkUI），所有文档与向量数据存储于应用沙箱本地 SQLite，大模型与 Embedding 能力由用户自备 API Key（BYOK）接入，不预置任何模型服务。

本工程依据 `../` 下的规格文档实现：《功能规格说明书》v1.7、《数据库设计说明书》v1.3、《接口设计文档》v1.3、《错误码与日志规范》，以及 `design/arkflux-ui-design.html` 高保真界面稿。

## 一、环境与构建

- DevEco Studio 26.0（内置 hvigor 6.26.9）
- SDK：HarmonyOS 26.0.0（API 26）
- 本地路径配置：`local.properties` 中的 `sdk.dir` 指向本机 DevEco SDK

打开方式：DevEco Studio → Open → 选择本目录（ArkFlux），等待依赖同步后可直接运行到模拟器 / 真机。

命令行构建（无签名 HAP）：

```bash
export DEVECO_SDK_HOME="/d/Program Files/Huawei/DevEco Studio/sdk"
export PATH="/d/Program Files/Huawei/DevEco Studio/jbr/bin:$PATH"
"/d/Program Files/Huawei/DevEco Studio/tools/hvigor/bin/hvigorw" \
  --mode module -p product=default assembleHap --no-daemon
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`（未签名，真机安装需在 DevEco 中配置签名）。

## 二、首次使用（BYOK）

启动流程：**A1 启动页 → A1b 账号与同步说明（仅首次，可跳过）→ A2 三步配置引导 → 主框架**。

1. A1b 说明页解释「无需登录」与跨设备同步前提（同一华为账号 + 已完成组网），全页无账号密码输入框；跳过状态持久化，不再重复弹出。
2. A2 引导：填写服务凭据（Endpoint / API Key / 模型名）→ 连通性验证 → 完成。步骤 1↔2↔3 支持返回上一步，底部三段式步骤条可点击回到已到达的步骤；前两步可跳过。
3. Endpoint 可填带 `/v1` 的地址（如 `https://api.deepseek.com/v1`）或纯域名，`EndpointUtil` 会归一化后再拼接 `/v1/chat/completions`、`/v1/embeddings`，不会出现 `/v1/v1/...`。验证优先 `GET /v1/models`，供应商不提供该接口时自动退化为最小推理请求探活。
4. 密钥经主密钥混淆后落盘，主密钥由系统关键资产（AssetStoreKit）托管，界面与日志均不明文展示。
5. 设置 → 模型服务 可随时添加 / 编辑 / 删除凭据；列表空态与右上角「+」都能进入表单。Embedding 服务未配置时使用本地确定性哈希向量兜底，检索仍可用。

## 三、目录结构

```
entry/src/main/ets/
├── entryability/EntryAbility.ets       应用入口，初始化存储与配置
├── entryformability/                   元服务卡片 Extension
├── widget/pages/ArkFluxCard.ets        2*2 / 2*4 桌面卡片
├── pages/
│   ├── Index.ets                       根容器 + Navigation 路由表
│   ├── SplashPage.ets                  A1 启动页
│   ├── AccountSyncIntroPage.ets        A1b 账号与同步说明（可跳过）
│   ├── GuidePage.ets                   A2 三步引导（可回退、步骤条可点击）
│   ├── MainPage.ets                    三 Tab 主框架（会话/知识库/设置）
│   ├── session/                        会话：列表、对话、模式/模型浮层、引用浮层、执行过程面板
│   ├── knowledge/                      知识库：库列表、文档列表/详情、导入进度
│   └── settings/                       设置：首页、凭据、备用模型、检索设置、默认模式、同步
├── components/                         通用组件与图标
│   ├── Icons.ets                       BrandLogo（引用 logo SVG 资源）/ Wordmark / AppIcon / 空态插画
│   ├── CommonComponents.ets            NavBar / StatusTag / SettingRow / ConfirmDialog / EmptyState
│   └── ToastOverlay.ets                全局 Toast
├── common/                             设计令牌（深浅双主题）、AppStorage 偏好封装
├── model/Entities.ets                  数据实体与工具
├── database/DatabaseService.ets        SQLite 16 张表建表与 DAO
└── services/
    ├── ConfigService.ets               配置版本快照、密钥加解密、连通性验证
    ├── LlmService.ets                  LLM 适配 + 主备降级
    ├── EmbeddingService.ets            Embedding 适配 + 本地向量兜底 + 余弦相似度
    ├── RetrievalService.ets            Top-K 检索与阈值过滤
    ├── AgentService.ets                多智能体状态机流水线
    ├── KnowledgeService.ets            文档导入/切分/索引/重建
    ├── DocParserService.ets            解析与切分
    ├── SessionService.ets              会话与消息
    ├── NetworkService.ets              网络状态监听
    ├── SyncService.ets                 分布式设备发现（真实可信设备）+ 同步状态
    ├── EndpointUtil.ets                Endpoint 归一化与接口路径拼接
    └── ErrorService.ets                错误码文案与日志
```

## 四、已实现的核心能力

- **会话**：新建/重命名/删除、按更新时间排序、模式沿用、重新生成（旧轮次隔离、引用随新轮次更新、不重复插入用户消息）、点赞点踩、复制（真实写入系统剪贴板）
- **多轮上下文**：近期保留 `contextWindow` 条原文（默认 6 条）；未摘要历史超过「窗口 + `summaryThreshold`」时，先把窗口以外的对话滚动摘要落库（`session_memory`），再拼成「摘要 + 近期原文」进入 Prompt。摘要失败自动退化为按时间裁剪，不阻塞问答
- **问答三档**：快速问答（生成→整理）/ 检索问答（规划→检索→生成→整理）/ 严谨问答（含校验回退重检）
- **单次模型指定**：输入框模型浮层仅列已验证 LLM 服务，覆盖本次提问，不改变默认配置
- **RAG**：文档导入（TXT/MD/PDF/DOCX）→ 切分（可配块大小/重叠）→ 向量化（分批 + 断点续算）→ 余弦检索 → Top-K/阈值过滤 → 带引用回答；无依据时给出明确提示；检索按向量来源（modelId）与维度做一致性过滤，查询向量与库内向量不同源时按「无依据」处理，不跨向量空间混算；已解析向量按知识库缓存（签名失效），避免每次检索全量载入与重复 JSON 解析
- **知识库**：多库管理、单激活库、文档五态（解析中/切分中/向量化中/就绪/失败）、重复哈希检测、重新索引、全文预览
- **设置**：服务凭据 CRUD + 连通性验证、默认/备用模型、检索与显示参数、问答默认模式、深浅主题
- **元服务卡片**：2*2 / 2*4 最近问答卡片
- **引用溯源（M2）**：引用浮层点击「跳转原文」会按 chunk 反查 docId 并进入文档详情，顶部高亮展示定位片段，不再用 Toast 假装跳转
- **元服务卡片（M3）**：卡片进程只读打开本地库，取最近一条问答渲染；无会话时展示空态，不使用示例数据
- **同步状态页（M12）**：设备列表来自 HarmonyOS 分布式设备管理（`getAvailableDeviceListSync`），仅显示同一华为账号下已组网的可信设备；无设备时展示空态与 E900 指引，不填充任何示例设备。手动刷新可重新申请 `DISTRIBUTED_DATASYNC` 授权并扫描

## 五、实现边界（与规格的差异，需知悉）

1. **跨设备同步**：设备发现与授权申请已接入真实系统能力（`DISTRIBUTED_DATASYNC` 已在 module.json5 声明并在页面内按需申请），会话/元数据的分布式传输通道（分布式 KV）尚未接入；此时手动同步会如实提示 E901，不伪造进度或结果。
2. **PDF/DOCX 解析**：文件选取与文本读取已接通，PDF/DOCX 需由上层抽取文本后传入 `KnowledgeService.importDocument`；当前内置文本切分对 TXT/MD 完整可用。
3. **密钥加密**：主密钥由 AssetStoreKit 托管，API Key 采用主密钥掩码 + Base64 混淆落盘；生产环境应替换为 cryptoFramework AES-GCM。
4. **分享**：「复制」已真实写入系统剪贴板（`@kit.PasteboardKit`）；「分享」入口暂复用复制行为，未调起系统 ShareKit 分享面板（接口 I-16 的界面入口已留）。
5. **卡片主动刷新**：卡片已能读取真实最近问答，`onUpdateForm` 会重新拉取；但主进程在会话更新后主动推送（`formProvider.updateForm`）尚未接入。
6. **检索增强（M9）**：当前为单路向量召回 + 余弦相似度 Top-K + 阈值过滤，规格中的「混合检索与重排」未实现（无关键词召回与 rerank 模型）。

## 六、设计规范落地

深色/浅色令牌、8vp 栅格、卡片 r16 / 按钮 r12、HarmonyOS Sans 字体阶、语义色（成功绿/警告橙/错误红/信息蓝）均按 `design/arkflux-ui-design.html` 实现，见 `common/DesignTokens.ets`。

品牌标识不再手绘近似图形：`logo/arkflux-icon-x.svg` 与反色版已作为资源纳入工程（`resources/base/media/arkflux_icon*.svg`），启动页、设置页、空态插画与启动器图标统一使用这套双弧线；线性图标集中在 `components/Icons.ets`，不再依赖可能缺失的 `sys.media.ohos_ic_public_*`。注意 ArkUI `Path.commands` 的坐标单位是 **px**（不是 vp），因此图标路径在绘制前经 `components/PathUtil.ets` 按 `vp2px(1)×(尺寸/24)` 换算，否则在 3x 屏上会缩成约 1/3。

## 七、动效规范（Motion）

统一令牌在 `common/Motion.ets`，所有页面只引用令牌，不散落写死时长：

| 场景 | 时长 | 曲线 | 说明 |
|---|---|---|---|
| 点击反馈（卡片、Tab、按钮、设置行） | 110ms | EaseOut | 透明度/轻微缩放，必须即时 |
| Tab 切换、内容替换 | 160ms | FastOutSlowIn | 淡入淡出，不做横向位移 |
| 卡片/结果横幅出现 | 220ms | FastOutSlowIn | 上浮 8–10vp + 淡入 |
| 底部浮层（模式/模型/引用/执行过程/主题） | 300ms 进 / 160ms 出 | FastOutSlowIn / FastOutLinearIn | 自下而上滑入，退场向下收回 |
| 弹窗（删除确认/重命名/新建知识库） | 220ms | FastOutSlowIn | 0.94→1 放大 + 淡入 |
| 引导页步骤切换 | 220ms | FastOutSlowIn | 按前进/回退方向左右滑入，退场只淡出 |
| Toast | 160ms | FastOutSlowIn | 上浮淡入，2.6s 自动消失 |

实现要点：
- 浮层组件（ModePicker / ModelPicker / CitationSheet / AgentPanel / ThemeSettings）采用「组件常驻 + 内部按 `visible` 挂载」，否则整棵子树一次性插入，内部 `.transition` 不会触发。
- 由 `@Builder` 渲染的弹窗（重命名、新建知识库）常驻一个全屏 `Stack`，隐藏时 `hitTestBehavior(HitTestMode.None)` 放行触摸，显示时才挂载遮罩与面板。
- 入场动画在 `onAppear` 或延迟一帧后触发，避免首帧即为终值导致没有动画。
- 生成中指示点使用 `iterations: -1 + PlayMode.Alternate` 做呼吸；同步扫描使用 `rotate + iterations: -1` 做持续旋转。
