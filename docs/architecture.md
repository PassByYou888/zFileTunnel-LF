# 架构说明

zFileTunnel-LF 把「文件操作语义」与「传输接入」分开：核心业务 `TFileTunnelService` 不直接碰 socket；LingoFuse 适配层把每个操作注册成 API，Web 适配层则把同一批操作以 HTTP 形式暴露给浏览器。两条入口共享同一个服务实例、口令、只读开关与路径沙箱。

## 分层

- `Z.FileTunnel.Crypto` — 密码学原语与封包：SHA-256、HMAC-SHA256、PBKDF2-HMAC-SHA256、AES-256-CBC（PKCS#7 填充）、随机字节、`SealPayload` / `OpenPayload` 与流式文件哈希。不依赖任何网络单元。
- `Z.FileTunnel.Protocol` — 协议常量、错误码、操作名、标志位、`TFTRequest` / `TFTResponse` 记录、TDFE 编码与解码、上传/下载 AAD 字符串构造函数。非 Windows 平台的 `uses` 包含 `cwstring` 并在 `initialization` 中设置 UTF-8 默认代码页；Windows 分支保持为空。
- `Z.FileTunnel.Service` — 业务主体 `TFileTunnelService`：认证挑战与会话、路径沙箱、目录与文件操作、分块上传/下载会话、哈希校验、只读模式。所有状态在单一 `TCritical` 保护下串行处理。
- `Z.FileTunnel.LingoFuse` — LingoFuse 适配：`TFTLFServer` 创建 `TFileTunnelService` 并在 LingoFuse 应用上注册 17 个回调；`TFTLFClient` 负责加入网格、发现应用与发起调用。回调统一经过 `HandleOp`，请求/响应以单段二进制 TDFE 帧传递。
- `Z.FileTunnel.Client` — 高层客户端 `TFTClient`：封装挑战-响应认证、会话、带自动分块与断点续传的上传/下载、SHA-256 校验与进度回调（`TFTProgressSink` 抽象类）。
- `Z.FileTunnel.Web` — 内置 Web 适配：`TFTWebServer` 基于 FPC `fphttpserver`，在后台线程 `TFTWebAcceptThread` 中运行监听（构造时创建线程，`Start` 等待线程启动并探测异常，`Stop` 置 `Active := False` 后等线程退出，`AcceptIdleTimeout = 200`）；提供登录页、静态资源、JSON 控制台 API、分块上传/下载、会话 Cookie 与客户端包下载，直接调用同一个 `TFileTunnelService`。
- `Z.FileTunnel.WebAssets` — 由 `scripts/embed_web.py` 从 `web/` 生成的内嵌前端资源单元（HTML/CSS/JS/Logo），编入 `zft_server` 二进制，运行时零外置文件依赖。
- `Z.FileTunnel.MCP` — MCP 桥接层：`TFTMCPCore` 实现 JSON-RPC 2.0 / MCP `2025-06-18`（兼容 `2025-03-26`、`2024-11-05`）的 `initialize`、`notifications/initialized`、`ping`、`tools/list`、`tools/call`、`resources/list`、`prompts/list`，把 14 个文件管理工具映射到 `TFTClient`；`TFTMCPHttpServer` 基于 FPC `fphttpserver` 在后台线程监听 `POST /mcp` 与 `GET /health`，支持 `Authorization: Bearer` / `X-MCP-Token` 鉴权；`--local-root` 限制本地读写路径，`--readonly` 禁止写操作。

## 进程与角色

- **服务端 `zft_server`**：创建 `TFileTunnelService` 与 `TFTLFServer`（`Start(listen, advert, '')`），并默认启动 `TFTWebServer`。`listen` 默认 `0.0.0.0:9897`；Web 默认 `0.0.0.0:9898`，可用 `--web=<地址:端口>` 或 `--web=<端口>` 覆盖，`--no-web` 关闭；`--client-dir=<目录>` 指定 Web「下载桌面客户端」展示的包目录。服务端支持同一进程内 LingoFuse 回环（GUI 本地演示、自测利用这一点），Web 服务与 LingoFuse 回调并发访问同一服务实例，由服务内部 `TCritical` 串行化。
- **图形服务端 `zft_server_gui`**：Windows LCL 控制台，同一套 Flux Workbench 界面，通过 TProcess 以参数启动/停止同目录 `zft_server.exe`，实时读取 UTF-8 管道输出显示日志并打开 Web 控制台。
- **命令行 `zft_cli`**：用 `TFTLFClient.Connect(endpoint, password, timeout)` 加入网格，`TFTClient.Connect` 完成认证；`ping` 走低层 `TFTLFClient.Ping` 不经过应用认证。版本号 5.2.1。
- **MCP 桥接 `zft_mcp`**：启动时用 `TFTClient` 连接服务端并 `Ping`，stdio 模式逐行读取 UTF-8 JSON-RPC 请求并将响应写到 stdout（每行一个 JSON，不输出日志到 stdout），HTTP 模式由 `TFTMCPHttpServer` 监听；工具调用在 `TFTMCPCore` 内用临界区串行访问同一客户端。
- **图形界面 `zft_studio`**：同一进程里可创建 `TFTLFServer` 并连接回环；也可只创建 `TFTClient` 连接外部服务端。界面由 `.lfm` 窗体与 `.pas` 成对构成（`zftstudio.main`、`zftstudio.login`），底层为 `zftstudiosurface`（跨平台绘制表面：Windows 走 `zftstudiogdiplus` + `zftstudiorender` 的 GDI+ 双缓冲，其他平台走 LCL Canvas 回退）、`zftstudiouikit`（`TZDialogHeader`、`TZCardPanel`、`TZFlatButton` 等 Flux Workbench 控件）与 `zftstudiowidgets`（`TFTFileList`、`TFTQueueList`、`TFTCardBoard` 自绘列表与卡片板），配色由 `zftstudio.theme.pas` 提供，UI 图标来自 `assets/icons/ui/`（72 张 Suite 图标）；Unix 分支 `uses` 首位加入 `cthreads`。
- **自测 `zft_selftest`**：不依赖 GUI 与 Web 服务，直接测核心单元与同进程 LingoFuse loopback。
- **浏览器**：访问 `http://<server>:9898/`，登录后通过 `/api/*` 完成与桌面端等价的操作。
- **MCP 客户端**：通过 stdio 或 `POST http://127.0.0.1:19899/mcp` 调用 14 个工具，完成与桌面端/CLI 等价的受控文件操作。

## 数据流

### LingoFuse 通道

1. 客户端把 `TFTRequest` 编码成 TDFE 帧并打包为字节串，经 LingoFuse 调用同名 API。
2. 服务端回调把输入句柄字节还原为 TDFE，解码为 `TFTRequest`，由 `TFileTunnelService.HandleRequest` 处理。
3. 服务端把 `TFTResponse` 编码成 TDFE 字节写回输出句柄；客户端解码为 `TFTResponse`。
4. 认证成功前只允许 `ping`、`challenge`、`auth`；其他操作一律返回 `unauthenticated`。`auth` 成功后客户端保存 `Session`、`EncKey`、`MacKey`，后续上传/下载分块使用二者密封或解封载荷。

```mermaid
sequenceDiagram
  autonumber
  participant C as 客户端 TFTClient
  participant G as LingoFuse 网格
  participant S as 服务端 TFTLFServer
  participant V as TFileTunnelService
  C->>G: challenge(app)
  G->>S: CbChallenge
  S->>V: CreateChallenge
  V-->>C: Nonce(32 字节 hex)
  C->>C: AuthKey=PBKDF2(...); Proof=HMAC(AuthKey, auth|user|nonce)
  C->>G: auth(user, Proof)
  G->>S: CbAuth
  S->>V: VerifyAuth -> Session + EncKey + MacKey
  V-->>C: Session
  C->>C: 派生 EncKey/MacKey
  C->>G: upload_begin / upload_chunk(密文) / upload_commit
  G->>S: CbUpload*
  S->>V: HandleRequest
  V-->>C: Ok + Hash/Offset/ChunkSize
```

### Web 通道

```mermaid
sequenceDiagram
  autonumber
  participant B as 浏览器
  participant W as TFTWebServer
  participant V as TFileTunnelService
  B->>W: GET /api/auth/challenge?app=zFileTunnel
  W->>V: CreateChallenge(app)
  V-->>B: nonce / salt / iterations
  B->>B: AuthKey=PBKDF2(password, salt, iter); proof=HMAC(AuthKey, auth|user|nonce)
  B->>W: POST /api/auth/login (X-ZFT-Web: 1)
  W->>V: VerifyAuth -> Session
  W-->>B: Set-Cookie zft_web_session + 用户/应用/只读/分块信息
  B->>W: GET /api/list?path=... / POST /api/upload/...
  W->>V: HandleRequest(...)
  V-->>B: JSON / 二进制分块
```

### MCP 通道

```mermaid
sequenceDiagram
  autonumber
  participant M as MCP 客户端（Claude/Cursor/Z-AgentHub）
  participant B as zft_mcp（stdio 或 HTTP /mcp）
  participant C as TFTClient
  participant G as LingoFuse 网格
  participant S as zft_server
  M->>B: initialize / tools/list / tools/call
  B->>B: 校验 JSON-RPC、工具名、local-root 与 readonly
  B->>C: Ping / List / Stat / Hash / Mkdir / Rename / Remove / UploadFile / DownloadFile
  C->>G: TDFE 加密帧
  G->>S: LingoFuse API 回调
  S-->>C: 响应帧
  C-->>B: 结果对象
  B-->>M: JSON-RPC result（content[].text 为 JSON，工具错误 isError=true）
```

`zft_mcp` 的 HTTP 监听默认只绑定 `127.0.0.1:19899`，`GET /health` 公开返回就绪信息与调用计数，`POST /mcp` 在设置 `--token` 时校验请求头；所有工具调用在单个临界区内串行执行，避免同一 `TFTClient` 被并发使用。stdio 模式下 JSON-RPC 输入按 UTF-8 原始字节解析并在边界显式标记 UTF-8，不改变 Windows 系统 ANSI 代码页，因此中文/空格路径与 CLI/服务端保持一致。

## 目录与并发模型

- 服务端每个操作在 `TCritical` 内完成，避免多线程同时改路径、上传会话或下载会话；LingoFuse 回调线程与 Web `TFTWebAcceptThread` 都通过该锁进入同一服务实例，不直接改 UI。
- 上传会话保存在服务端表里，记录目标相对路径、期望大小、当前偏移与已写 `.zft.part` 路径；下载会话记录相对路径、文件大小、建立时的整文件哈希与当前偏移。挑战 TTL 60 秒，会话 TTL 8 小时（Web 会话 Cookie 有效期 28800 秒），传输会话空闲 30 分钟清理，pending challenge 上限 256。
- 客户端 `TFTClient` 内部按顺序调用 LingoFuse；同一个客户端对象不应跨线程并发调用上传/下载。GUI 在传输期间禁用相关按钮并通过 `Application.ProcessMessages` 更新进度；`zft_mcp` 用 `TFTMCPCore` 的临界区串行化全部工具调用。
- Web 服务每个 HTTP 请求结束后连接关闭；脚本测试与浏览器请求需使用 `Connection: close` 或正常短连接语义，上传/下载分块通过会话绑定的 `SealPayload` / `OpenPayload` 在 Web 适配层内完成加解密与 AAD 绑定。

## 自包含与跨平台

- 所有依赖都在仓库 `dep/` 下：`dep/lingofuse`、`dep/zNetV2`、`dep/zIPC`。`Z.FileTunnel.Crypto` 与 `Z.FileTunnel.Protocol` 只依赖 RTL 与 `Z.Core/Z.DFE`；`Service` 的平台判断通过 `{$IFDEF MSWINDOWS}` 隔离 Windows 重解析点检测，其他平台走 POSIX 路径与符号链接检查；Web 只依赖 FPC 随附的 `fphttpserver`。
- 实机环境包括 Windows x64 + Lazarus/FPC 3.2.2（五个 demo、跨进程 CLI、MCP、LCL 图形界面、Web 控制台）与 Linux x86_64 + FPC 3.2.2（五个 demo、LCL GTK2 + Xvfb 图形界面、跨进程 CLI、MCP、Web 控制台与 63 项自测）。macOS 当前为源码级适配（POSIX 路径、`DARWIN` 字体、Unix 截图分支），未编译未运行；Delphi 尚未实机验证，详见 `PLATFORM_COMPATIBILITY.md`。