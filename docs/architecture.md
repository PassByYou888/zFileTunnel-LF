# 架构说明

zFileTunnel-LF 把「文件操作语义」与「LingoFuse 网格传输」分开：核心库不直接碰 socket，传输接入层只负责把每个操作注册成 LingoFuse API 并把 TDFE 帧搬到对端。

## 分层

- `Z.FileTunnel.Crypto` — 密码学原语与封包：SHA-256、HMAC-SHA256、PBKDF2-HMAC-SHA256、AES-256-CBC（PKCS#7 填充）、随机字节、`SealPayload` / `OpenPayload` 与流式文件哈希。不依赖任何网络单元。
- `Z.FileTunnel.Protocol` — 协议常量、错误码、操作名、标志位、`TFTRequest` / `TFTResponse` 记录、TDFE 编码与解码、上传/下载 AAD 字符串构造函数。
- `Z.FileTunnel.Service` — 业务主体 `TFileTunnelService`：认证挑战与会话、路径沙箱、目录与文件操作、分块上传/下载会话、哈希校验、只读模式。所有状态在单一 `TCritical` 保护下串行处理。
- `Z.FileTunnel.LingoFuse` — 传输适配：`TFTLFServer` 创建 `TFileTunnelService` 并在 LingoFuse 应用上注册 17 个回调；`TFTLFClient` 负责加入网格、发现应用与发起调用。回调统一经过 `HandleOp`，请求/响应以单段二进制 TDFE 帧传递。
- `Z.FileTunnel.Client` — 高层客户端 `TFTClient`：封装挑战-响应认证、会话、带自动分块与断点续传的上传/下载、SHA-256 校验与进度回调（`TFTProgressSink` 抽象类）。

## 进程与角色

- **服务端 `zft_server`**：用 `TFTLFServer.Create(root, password, readonly, label, app, chunk)` 创建服务，再 `Start(listen, advert, '')`。`listen` 默认 `0.0.0.0:9897`；`advert` 为空时由 `FTLFDeriveAdvertAddr` 把通配地址转换为 `127.0.0.1:<port>` 作为对外广告地址。服务端支持同一 LingoFuse 进程内同时提供客户端回环（GUI 的本地演示利用这一点）。
- **命令行 `zft_cli`**：用 `TFTLFClient.Connect(endpoint, password, timeout)` 加入网格，`TFTClient.Connect` 完成认证；`ping` 走低层 `TFTLFClient.Ping` 不经过应用认证。
- **图形界面 `zft_studio`**：同一进程里可创建 `TFTLFServer` 并连接回环；也可只创建 `TFTClient` 连接外部服务端。
- **自测 `zft_selftest`**：不依赖 GUI，直接测核心单元与同进程 LingoFuse loopback。

## 数据流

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

## 目录与并发模型

- 服务端每个操作在 `TCritical` 内完成，避免多线程同时改路径或会话表；LingoFuse 回调线程不直接改 UI。
- 上传会话保存在服务端表里，记录目标相对路径、期望大小、当前偏移与已写 `.zft.part` 路径；下载会话记录相对路径、文件大小、建立时的整文件哈希与当前偏移。挑战 TTL 60 秒，会话 TTL 8 小时，传输会话空闲 30 分钟清理，pending challenge 上限 256。
- 客户端 `TFTClient` 内部按顺序调用 LingoFuse；同一个客户端对象不应跨线程并发调用上传/下载。GUI 在传输期间禁用相关按钮并通过 `Application.ProcessMessages` 更新进度。

## 自包含与跨平台

- 所有依赖都在仓库 `dep/` 下：`dep/lingofuse`、`dep/zNetV2`、`dep/zIPC`。`Z.FileTunnel.Crypto` 与 `Z.FileTunnel.Protocol` 只依赖 RTL 与 `Z.Core/Z.DFE`；`Service` 的平台判断通过 `{$IFDEF MSWINDOWS}` 隔离 Windows 重解析点检测，其他平台走 POSIX 路径与符号链接检查。
- 本轮实机环境包括 Windows x64 + Lazarus/FPC 3.2.2（四个 demo、跨进程 CLI、LCL 图形界面）与 Linux x86_64 + FPC 3.2.2（5 个核心单元、3 个控制台 demo 与 63 项自测）；Linux LCL 图形界面与 Delphi 尚未实机验证，详见 `PLATFORM_COMPATIBILITY.md`。