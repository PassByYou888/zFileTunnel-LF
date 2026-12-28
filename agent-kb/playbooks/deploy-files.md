# Playbook：用 MCP 部署一个发布目录

目标：把本机沙箱内的 `build/release` 目录上传到服务器 `/releases/v5.1.0`，校验每个文件并输出报告。

## 步骤

1. `zft_ping`：确认 `ok=true`、`readonly=false`；若 `readonly=true` 立即停止。
2. `zft_list`（`path="releases"`）：查看是否已有 `v5.1.0`；存在时先 `zft_search` 确认内容或改用新路径。
3. `zft_upload_tree`：`localPath="build/release"`，`remotePath="releases/v5.1.0"`，记录返回的 `files`/`bytes`。
4. 校验：对每个关键产物调用 `zft_hash`（例如 `path="releases/v5.1.0/app.bin"`），与本地 SHA-256 比对。
5. `zft_list`（`path="releases/v5.1.0"`）：确认目录结构与文件存在。
6. 回报：上传文件数、总字节、关键文件 SHA-256 与任何失败项。

## 回滚

- 不要直接覆盖正在使用的目录；使用版本化路径（`releases/v5.1.0`、`releases/v4.0.1`）。
- 需要撤回时用 `zft_rename` 将目录移到 `releases/rollback-<时间>`，或 `zft_remove` 删除指定版本目录前先
  `zft_search` 列出全部条目并取得确认。

## 注意

- 本地目录必须在 `--local-root` 沙箱内；建议先复制到沙箱再调用。
- `zft_upload_tree` 会自动创建远端目录，不需要逐个 `zft_mkdir`。
- 上传中断后重试可保持 `resume=true`、`overwrite=true`。