# 协议说明（zFileTunnel-LF wire protocol v1）

本文只描述应用层协议与载荷密封规则。底层的 TCP 连接、应用注册、调用分发由 LingoFuse 完成，见 [lingofuse 依赖说明](#依赖与版本) 与 `dep/lingofuse`。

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

- `ping`：不经应用认证，返回 `Ok` 与 `Text = 'PONG zFileTunnel-LF/1.0'`。CLI 的 `ping` 走低层 LingoFuse 调用。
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

## 依赖与版本

协议实现只依赖仓库内 `dep/lingofuse`（`Z.LingoFuse_Export` 等）、`dep/zNetV2` 与 `dep/zIPC`；`Z.FileTunnel.LingoFuse` 通过 `LF_RegisterCall` 注册回调，使用 `TDataHnd___` 读写二进制句柄。未定义独立的跨语言 ABI 版本号，线协议版本常量为 `C_FT_PROTOCOL_VERSION = 1`。