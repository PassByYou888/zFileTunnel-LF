# 协议说明（zFileTunnel-LF wire protocol v1 与 Web v1）

本文描述 LingoFuse 应用层协议、载荷密封规则、内置 Web 控制台 HTTP 接口，以及 4.0.0 的 MCP（stdio / Streamable HTTP）接口。

LingoFuse 通道的底层 TCP 连接、应用注册与调用分发由 `dep/lingofuse` 完成；Web 通道由 FPC `fphttpserver` 承载。

## 1. 传输封装

- 每个操作对应一个同名 LingoFuse API：`ping`、`challenge`、`auth`、`logout`、`list`、`stat`、`mkdir`、`remove`、`rename`、`hash`、`upload_begin`、`upload_chunk`、`upload_commit`、`upload_abort`、`download_begin`、`download_chunk`、`download_end`。
- 每次 API 调用的输入/输出都是一段二进制 TDFE 帧：`EncodeRequest(Req)` 生成 `TDFE`，`PackDFEToBytes` 转成字节串写入 LingoFuse 句柄；服务端读回字节串后用 `UnpackDFEFromBytes` + `DecodeRequest` 解码。响应同理用 `EncodeResponse` / `DecodeResponse`。
- 帧里的字符串使用 UTF-8；二进制载荷是原始字节，不做文本化。

## 2. 请求字段（按编码顺序）

`Op, Session, User, Name, Path, Path2, Proof, Text, SHA256, Flags, Offset, Size, Index, Payload`

- `Op`：操作名，与 LingoFuse API 同名（服务端回调已知操作名时也会用它校验）。
- `Session`：认证成功后服务端发放的会话令牌；未认证请求为空。
- `User`：登录用户名，仅 `auth` 使用，也保存在服务端会话表中。
- `Name`：名称字段，供实现扩展保留。
- `Path` / `Path2`：主路径与第二路径，`rename` 用 `Path` 为旧路径、`Path2` 为新路径。
- `Proof`：`auth` 的挑战应答；`challenge` 请求可带应用名 `Text` 或由服务端按会话上下文确定。
- `Text`：文本参数（`challenge` 的应用名、`auth` 的用户名辅助字段等）。
- `SHA256`：`upload_begin` 客户端声明的整文件 SHA-256 十六进制。
- `Flags`：位掩码，`C_FT_FLAG_OVERWRITE = 1`、`C_FT_FLAG_RESUME = 2`、`C_FT_FLAG_RECURSIVE = 4`。
- `Offset` / `Size`：分块或传输的字节偏移与长度。
- `Index`：分块序号。
- `Payload`：二进制载荷流；上传分块时为密封后的密文块，其他操作为空。

## 3. 响应字段（按编码顺序）

`Ok, Code, Error, Session, Nonce, Text, Path, Offset, Size, Value, ChunkSize, SHA256, Payload, EntryCount`, 随后是 `EntryCount` 个条目，每个条目依次为 `Name, IsDir, Size, MTimeUnix`。

- `Ok`：布尔结果；失败时 `Code` 为错误码、`Error` 为可读说明。
- `Session`：`auth` 成功时返回；`Nonce`：`challenge` 成功时返回 32 字节随机数的十六进制串。
- `Text`：文本信息（`ping` 的服务标识等）。
- `Path`：规范化后的远端相对路径；`Offset` / `Size`：上传/下载已确认的偏移或文件大小。
- `Value`：整数值（哈希操作的文件大小等）。
- `ChunkSize`：`upload_begin` / `download_begin` 返回的本会话分块大小。
- `SHA256`：`hash`、`upload_commit`、`download_begin` 等返回的十六进制摘要。
- `Payload`：下载分块时为密封后的密文块。
- `EntryCount` 与条目数组：`list` 的目录项。

## 4. 错误码

`ok`, `bad_request`, `auth_failed`, `unauthenticated`, `forbidden`, `readonly`, `not_found`, `already_exists`, `not_dir`, `is_dir`, `not_empty`, `bad_path`, `bad_tag`, `bad_offset`, `bad_state`, `too_large`, `hash_mismatch`, `transport_error`, `io_error`, `internal_error`。

## 5. 认证协议

1. 客户端调用 `challenge`，请求携带应用名（或由服务端默认应用名），服务端生成 32 字节随机 `Nonce` 并记录待验证挑战（60 秒有效，最多 256 条待验证）。
2. 客户端计算：

```text
AuthKey = PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)
Proof   = hex(HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce)))
```

3. 客户端调用 `auth`，携带 `User`、`Proof`、`Session` 为空。服务端按同样公式验证；成功后生成 32 字节随机十六进制 `Session` 令牌，并由 `AuthKey` 派生：

```text
EncKey = HMAC-SHA256(AuthKey, 'enc|' + token)
MacKey = HMAC-SHA256(AuthKey, 'mac|' + token)
```

4. 客户端用相同公式派生 `EncKey` 与 `MacKey`；后续分块载荷均使用它们密封/解封。`logout` 会销毁会话，之后必须重新认证。

## 6. 分块载荷密封

- 算法：AES-256-CBC + PKCS#7 填充，密钥为 `EncKey`（32 字节），每次密封生成新的 16 字节随机 IV。
- 封包格式：`IV(16) || ciphertext || HMAC-SHA256(32)`。
- 认证标签：`HMAC-SHA256(MacKey, AAD || IV || ciphertext)`；接收方校验标签后才解密，标签不符返回认证失败或 `bad_tag`。
- 上传分块 AAD：

```text
zft1|upload|<uploadId>|<index>|<offset>|<plainSize>|<remoteRel>
```

- 下载分块 AAD：

```text
zft1|download|<downloadId>|<index>|<offset>|<plainSize>
```

`plainSize` 是密文解密后的明文块字节数。AAD 把密文绑定到会话、序号、偏移、长度与远端相对路径，服务端或中间人替换、重排、拼接、跨文件搬运密文都会被 HMAC 拒绝。

## 7. 主要操作语义

- `ping`：不经应用认证，服务信息文本为 `zFileTunnel-LF/1.0`，CLI 输出 `PONG ...`。CLI 的 `ping` 走低层 LingoFuse 调用。
- `list`：列出 `Path` 指向目录的子项；`Path` 为空表示沙箱根目录；返回条目按名称排序，最多 `C_FT_MAX_ENTRIES = 200000` 项。
- `stat`：查询路径是否存在及类型、大小、修改时间；`mkdir`：创建单级目录。
- `remove`：删除文件或空目录；`Flags` 含 `C_FT_FLAG_RECURSIVE` 时递归删除目录，禁止删除根目录。
- `rename`：把 `Path` 重命名为 `Path2`，覆盖已有目标需符合服务端规则。
- `hash`：流式计算远端文件 SHA-256，返回 `SHA256` 与 `Size`。
- `upload_begin`：声明 `Path`、`Size`、`SHA256` 与 `Flags`（`OVERWRITE` 允许覆盖，`RESUME` 允许从已有 `.zft.part` 续传），返回 `uploadId`、`Offset` 与 `ChunkSize`；未开覆盖且目标存在返回 `already_exists`。
- `upload_chunk`：传 `uploadId`、`Index`、`Offset` 与密封 `Payload`；校验 HMAC、序号、偏移与声明大小后写入 `<target>.zft.part`。
- `upload_commit`：流式校验 `.zft.part` 的 SHA-256 与 `upload_begin` 声明的 `SHA256`；一致则重命名为目标文件并清理会话，不一致删除 `.zft.part` 并返回 `hash_mismatch`。
- `upload_abort`：结束上传会话并按实现清理未完成状态。
- `download_begin`：检查路径、大小并计算整文件 SHA-256，返回 `downloadId`、`Size`、`ChunkSize`、`SHA256`；支持按 `Offset` 续传时校验分块偏移。
- `download_chunk`：按 `downloadId`、`Index`、`Offset` 读取明文块、密封后放入 `Payload` 返回。
- `download_end`：结束下载会话并释放句柄。

## 8. 分块与大小限制

- 默认分块大小 `C_FT_CHUNK_SIZE_DEFAULT = 1 MiB`，最大 `C_FT_CHUNK_SIZE_MAX = 4 MiB`；`zft_server --chunk` 与 `--chunk` 解析支持 K/M/KiB/MiB 后缀，超上限会被拒绝。
- 上传临时文件后缀 `C_FT_SUFFIX_PART = '.zft.part'`；客户端下载时也写本地同后缀临时文件。
- `C_FT_CALL_TIMEOUT_DEFAULT = 30000` 毫秒，`C_FT_HANDSHAKE_TIMEOUT = 60000` 毫秒，`C_FT_LF_CONNECT_TIMEOUT = 15000` 毫秒。

## 9. 内置 Web 控制台（HTTP API v1）

Web 控制台默认监听 `0.0.0.0:9898`，与 LingoFuse 服务共用同一 `TFileTunnelService` 与口令。所有 API 返回 `application/json; charset=utf-8`，成功包含 `"ok": true`，失败包含 `"ok": false, "code": "<服务错误码>", "error": "<可读信息>"`；错误码与第 4 节一致，并映射到 HTTP 状态码（`bad_request`→400，`auth_failed`/`unauthenticated`→401，`forbidden`/`readonly`→403，`not_found`→404，`already_exists`→409，`too_large`→413，`hash_mismatch`→422，其余按实现映射）。

### 9.1 静态资源与安全头

- `GET /`（或 `/index.html`、`/favicon.ico`）返回登录页/控制台入口 `index.html`；`GET /assets/app.css`、`/assets/app.js`、`/assets/logo.svg` 返回内嵌静态资源。静态资源与接口响应带安全头：`X-Content-Type-Options: nosniff`、`X-Frame-Options: DENY`、`Referrer-Policy: no-referrer`、`Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; font-src 'self'; base-uri 'self'; frame-ancestors 'none'`。
- `GET /downloads/client/<文件名>` 公开提供 `--client-dir` 目录下的普通客户端包下载，不要求登录（便于未登录用户先下载客户端）；仅接受该目录内的安全文件名，拒绝路径分隔符、`..`、子目录、符号链接与目录，文件不存在返回 404。需要登录才能查看的列表接口是 `GET /api/clients`。

### 9.2 认证与会话

1. `GET /api/meta`（公开）：返回 `label`、`app`（默认 `zFileTunnel`）、`version`（`4.0.0`）、`protocol`（`1`）、`readonly`、`chunkSize`。
2. `GET /api/auth/challenge`（公开）：创建并返回 `nonce`、`app`、`iterations`（20000）、`salt`（`zFileTunnel-LF/auth/v1|`）、`label`、`readonly`、`version`。
3. 浏览器计算与桌面端相同的凭据：

```text
salt    = 'zFileTunnel-LF/auth/v1|' + LowerCase(app)
AuthKey = PBKDF2-HMAC-SHA256(passwordUTF8, saltUTF8, iterations, 32)
proof   = lowercase hex(HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce)))
```

4. `POST /api/auth/login`（公开，要求 `X-ZFT-Web: 1`）：JSON 体 `{ "user": "...", "nonce": "...", "proof": "..." }`；成功后 `Set-Cookie: zft_web_session=<随机会话ID>; Path=/; Max-Age=28800; HttpOnly; SameSite=Strict`，响应包含 `user`、`label`、`app`、`version`、`readonly`、`chunkSize`、`expiresIn=28800`。
5. `GET /api/auth/session`：查询当前会话，返回同登录响应的用户/服务器信息与剩余 `expiresIn`；Cookie 缺失或失效返回 401 并清除 Cookie。
6. `POST /api/auth/logout`（要求会话与 `X-ZFT-Web: 1`）：销毁服务端会话并让 Cookie 立即过期。

除 `GET /api/meta`、`GET /api/auth/challenge`、`POST /api/auth/login` 外，所有 `/api/*` 请求都必须携带有效 Cookie 与自定义请求头 `X-ZFT-Web: 1`；缺少该头返回 403 `forbidden`，用于防止跨站请求伪造。会话默认 8 小时有效。

### 9.3 控制台业务接口

- `GET /api/state`：返回服务标签、版本、只读/分块配置及统计 `calls`、`auths`、`bytesUp`、`bytesDown` 等。
- `GET /api/list?path=<相对路径>`：列出目录项，返回 `path` 与 `entries: [{name,isDir,size,mtime}]`；空路径表示沙箱根目录。
- `POST /api/mkdir`：JSON `{ "path": "newdir" }`。
- `POST /api/remove`：JSON `{ "path": "...", "recursive": false }`；`recursive=true` 时携带 `C_FT_FLAG_RECURSIVE`。
- `POST /api/rename`：JSON `{ "path": "old", "path2": "new" }`。
- `POST /api/stat`：JSON `{ "path": "..." }`。
- `POST /api/hash`：JSON `{ "path": "..." }`，返回 `{ "path", "sha256", "size" }`。
- `POST /api/upload/begin`：JSON `{ "path": "目标相对路径", "size": <字节数>, "sha256": "<64位hex>", "overwrite": false, "resume": true }`，返回 `uploadId`、`offset`、`chunkSize`。
- `POST /api/upload/chunk?uploadId=<id>&path=<目标相对路径>&index=<n>&offset=<bytes>`：请求体是**原始分块字节**；服务端用会话绑定的 `EncKey/MacKey` 与 `FTUploadAAD` 调用 `SealPayload` 后写入 `upload_chunk`，等价于桌面端密封后的上传分块，但浏览器无需自行做 AES/HMAC 封包。返回确认后的 `offset`、`size`、`index`。
- `POST /api/upload/commit`：JSON `{ "uploadId": "..." }`，提交并校验整文件 SHA-256；`POST /api/upload/abort` 同样以 JSON 传 `uploadId` 中止并清理临时文件。
- `POST /api/download/begin`：JSON `{ "path": "..." }`，返回 `downloadId`、`path`、`size`、`chunkSize`、`sha256`（Web 端每次从偏移 0 开始下载，不支持断点续传参数）。
- `GET /api/download/chunk?downloadId=<id>&index=<n>`：返回解密后的明文分块字节，并带 `X-ZFT-Offset`、`X-ZFT-Size` 响应头；`POST /api/download/end` 以 JSON `{ "downloadId": "..." }` 结束下载会话。
- `GET /api/clients`：与其它业务接口一样要求会话与 `X-ZFT-Web: 1` 头，列出 `--client-dir` 中的客户端包（名称、大小、修改时间），供前端「下载桌面客户端」弹窗展示；实际文件经 `/downloads/client/<文件名>` 下载。
- 上传/下载分块的 AAD 绑定会话、序号、偏移、明文长度与远端路径，由 Web 适配层在调用 `TFileTunnelService` 时生成；Web 接口本身不做跨会话共享，所有业务操作都走与 LingoFuse 通道相同的认证、路径沙箱与只读检查。

## 10. MCP 接口（zft_mcp，4.0.0，14 个工具）

`zft_mcp` 在 `TFTClient` 之上实现 JSON-RPC 2.0 的 MCP Server，默认协议版本 `2025-06-18`，`initialize` 时接受客户端请求的 `2025-06-18`、`2025-03-26` 或 `2024-11-05` 并返回协商版本；`serverInfo.name` 默认为 `zfiletunnel-mcp`，版本 `4.0.0`。

### 10.1 传输

- **stdio**（`--transport=stdio`，默认）：每行一个 UTF-8 JSON-RPC 请求/响应；请求写 stdout 时每行一个 JSON，诊断日志写 stderr；`notifications/initialized` 等通知不产生响应；stdin EOF 时优雅退出。Windows 下通过 `SetTextCodePage(Input, CP_UTF8)` 与显式 UTF-8 解析保证中文/空格路径正确。
- **HTTP**（`--transport=http`，默认监听 `127.0.0.1:19899`，路径 `/mcp`）：`POST /mcp` 接收单个 JSON-RPC 请求并返回单个 JSON 响应；通知返回 `202 Accepted` 空体；`OPTIONS` 返回 `204` 与 `Allow: POST, OPTIONS`；错误方法 `405`；未知路径 `404`；请求体超限 `413`；未授权 `401` 带 `WWW-Authenticate: Bearer realm="zfiletunnel-mcp"`。设置 `--token` 时要求 `Authorization: Bearer <token>` 或 `X-MCP-Token: <token>`。
- **健康检查**：`GET /health`（或 `/`）无需令牌，返回 JSON：`ok`、`server`、`version`、`transport`（`streamable-http`）、`path`、`authRequired`、`tools`（14）、`calls`（累计工具调用数）。

### 10.2 JSON-RPC 方法与错误码

- 支持 `initialize`、`notifications/initialized`、`ping`、`tools/list`、`tools/call`、`resources/list`、`prompts/list`。
- 错误码：`-32700` JSON 解析失败（`id: null`）、`-32600` 非法请求/缺少 method、`-32601` 未知方法、`-32602` 参数缺失/未知工具；工具执行失败以 `result.isError = true` 返回，`content[0].text` 为可读错误。
- `tools/call` 的 `result` 结构为 `{ "content": [{ "type": "text", "text": "<JSON 字符串>" }], "isError": <bool> }`；成功时 `text` 为紧凑 JSON 对象（如 `{"ok":true,"path":"...","entries":[...]}`）。

### 10.3 工具定义

- `zft_ping`：无参数，返回服务端信息、只读状态与分块大小。
- `zft_list`：`path` 可选（默认根），列出远端目录项 `name/isDir/size/mtime`。
- `zft_stat`：`path` 必填，返回路径类型、大小、修改时间。
- `zft_hash`：`path` 必填，返回远端文件 SHA-256 与大小。
- `zft_mkdir`：`path` 必填，新建远端目录。
- `zft_rename`：`oldPath`、`newPath` 必填，重命名/移动远端路径。
- `zft_remove`：`path` 必填，`recursive` 可选（默认 false），删除远端文件或目录。
- `zft_upload`：`localPath`、`remotePath` 必填，`overwrite`、`resume` 可选（默认 true）；上传本地文件到远端，`localPath` 必须在 `--local-root` 内。
- `zft_download`：`remotePath` 必填，`localPath` 可选，`overwrite`、`resume` 可选（默认 true）；下载远端文件到本地，省略 `localPath` 时使用远端文件名，本地路径必须在 `--local-root` 内。
- `zft_upload_tree`：`localPath`、`remotePath` 必填，`overwrite`、`resume` 可选（默认 true）；递归上传本地目录并自动创建远端目录，返回 `files`、`bytes`。
- `zft_download_tree`：`remotePath` 必填，`localPath` 可选（省略时取远端目录名），`overwrite`、`resume` 可选（默认 true）；递归下载远端目录，返回 `files`、`bytes`。
- `zft_read_text`：`path` 必填，`maxBytes` 可选（默认 65536，上限 1048576）；读取远端 UTF-8 文本，返回 `size`、`bytesRead`、`truncated`、`encoding`、`text`。
- `zft_write_text`：`path`、`content` 必填，`overwrite` 可选（默认 true）；把 UTF-8 文本写入远端文件，返回 `bytes`。
- `zft_search`：`path` 可选（默认根），`pattern` 可选（名称子串，不区分 ASCII 大小写，支持中文），`maxResults` 可选（默认 200，上限 1000）；递归搜索（深度 ≤16，目录 ≤2000，结果 ≤1000），返回 `entries`、`truncated`、`visitedDirs`。

安全约束：`TFTMCPCore` 用 `ResolveLocalPath`/`IsWithinRoot` 检查本地路径，拒绝 `..` 逃逸与绝对路径越界；`--readonly` 或服务端只读时禁止 `mkdir/rename/remove/upload/download`（读取类工具仍可用）；所有工具调用在临界区内串行访问 `TFTClient`。

## 依赖与版本

协议实现只依赖仓库内 `dep/lingofuse`（`Z.LingoFuse_Export` 等）、`dep/zNetV2` 与 `dep/zIPC`；`Z.FileTunnel.LingoFuse` 通过 `LF_RegisterCall` 注册回调，使用 `TDataHnd___` 读写二进制句柄。未定义独立的跨语言 ABI 版本号，线协议版本常量为 `C_FT_PROTOCOL_VERSION = 1`。