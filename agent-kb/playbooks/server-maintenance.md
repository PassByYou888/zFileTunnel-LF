# Playbook：服务器文件巡检与文本维护

目标：用只读工具巡检服务器，再按需做受控文本写入与清理。

## 只读巡检

1. `zft_ping`：记录 `label`、`readonly`、`chunkSize`。
2. `zft_search`（`path=""`，`pattern=".log"`，`maxResults=50`）：定位日志文件。
3. `zft_stat`：查看大小与修改时间；大文件用 `zft_read_text`（`maxBytes=8192`）只读开头，关注 `truncated`。
4. 需要完整内容时用 `zft_download` 下载到 `--local-root` 沙箱，再由本地工具分析。

## 受控文本写入

1. 先 `zft_stat` 确认目标是否存在；存在时用 `zft_read_text` 读旧内容。
2. `zft_write_text`：`path="config/app.conf"`，`content="..."`，`overwrite=true`；记录返回 `bytes`。
3. `zft_read_text` 回读确认内容；`zft_hash` 记录新 SHA-256。

## 受控清理

1. `zft_search`（`path="tmp"`）列出候选，逐条 `zft_stat` 确认。
2. 删除单个文件：`zft_remove(path="tmp/a.tmp")`。
3. 删除空目录或已确认的临时目录树：`zft_remove(path="tmp/old", recursive=true)`。
4. 删除后 `zft_list` 验证；汇报删除路径与剩余项。

## 异常处理

- `client is not connected`：确认 `zft_server` 与 `zft_mcp` 仍在运行，重新 `zft_ping`。
- `read-only mode`：说明当前为只读模式，不执行写入；仅提交巡检报告。
- `local path escapes local-root sandbox`：改用沙箱内相对路径，不要尝试绝对路径或 `../`。