# zFileTunnel-LF MCP 工具参考（14 个）

协议：MCP `2025-06-18`，JSON-RPC 2.0；HTTP 端点 `POST /mcp`，健康检查 `GET /health`。
鉴权：`Authorization: Bearer <token>` 或 `X-MCP-Token: <token>`。
所有工具返回 `content[0].text`（JSON 字符串）与 `isError`；外层 JSON 通常含 `ok` 字段。

- `zft_ping`（无参数）：检查加密隧道；返回 `serverInfo`、`label`、`user`、`readonly`、`chunkSize`。
- `zft_list`（`path`）：列出远端目录；`path` 为空或 `.` 表示根；条目含 `name/isDir/size/mtime`。
- `zft_stat`（`path`）：返回 `isDir`、`size`、`mtime`。
- `zft_hash`（`path`）：返回远端文件 `sha256` 与 `size`。
- `zft_mkdir`（`path`）：创建远端目录（需可写）。
- `zft_rename`（`oldPath`, `newPath`）：重命名或移动远端文件/目录（需可写）。
- `zft_remove`（`path`，可选 `recursive=false`）：删除远端文件或目录；删除非空目录需 `recursive=true`（需可写）。
- `zft_upload`（`localPath`, `remotePath`，可选 `overwrite=true`, `resume=true`）：上传单个本地文件（需可写）。
- `zft_download`（`remotePath`，可选 `localPath`, `overwrite=true`, `resume=true`）：下载单个远端文件到沙箱（需可写）。
- `zft_upload_tree`（`localPath`, `remotePath`，可选 `overwrite=true`, `resume=true`）：递归上传本地目录并自动创建远端目录；返回 `files`、`bytes`（需可写）。
- `zft_download_tree`（`remotePath`，可选 `localPath`, `overwrite=true`, `resume=true`）：递归下载远端目录；`localPath` 默认取远端目录名；返回 `files`、`bytes`（需可写）。
- `zft_read_text`（`path`，可选 `maxBytes=65536`）：读取远端 UTF-8 文本；上限 1048576；返回 `size`、`bytesRead`、`truncated`、`text`。
- `zft_write_text`（`path`, `content`，可选 `overwrite=true`）：把 UTF-8 文本写入远端文件（需可写）；返回 `bytes`。
- `zft_search`（`path`，可选 `pattern=""`, `maxResults=200`）：递归按名称子串搜索（不区分大小写，支持中文）；`maxResults` 上限 1000；返回 `entries`、`truncated`、`visitedDirs`。
## 错误语义

- 失败时 `isError=true`，`content[0].text` 以 `Error:` 开头，说明原因（路径越界、只读模式、未连接、
  文件不存在、覆盖被拒绝等）。
- `zft_read_text` 截断不是错误：检查 `truncated=true` 并说明只读取了前 `bytesRead` 字节。
- `zft_search` 列表失败时返回 `ok=false` 与 `error` 字段。

## 安全边界

- `localPath` 只能落在 `zft_mcp --local-root` 沙箱内；`../` 等越界路径被拒绝。
- 远端路径在 `zft_server --root` 沙箱内；路径穿越被服务器拒绝。
- `--readonly` 桥接或 `--readonly` 服务器会拒绝所有写入类工具。
- HTTP 仅监听 `127.0.0.1` 时不需 TLS；对外暴露必须置于 TLS 反向代理并更换强令牌。