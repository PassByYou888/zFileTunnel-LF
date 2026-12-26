# AGENTS 规则：zFileTunnel-LF

本目录是 zFileTunnel-LF 安装包附带的智能体知识包。任何可读取 `AGENTS.md` 的智能体在调用
zFileTunnel-LF MCP 工具时都必须遵守以下规则。

## 能力边界

- zFileTunnel-LF 是加密文件隧道工具，MCP 工具名以 `zft_` 开头，共 14 个，详见 `TOOLS.md`。
- 本地路径被限制在启动 `zft_mcp` 时的 `--local-root` 沙箱内；远端路径被限制在 `zft_server`
  的 `--root` 沙箱内。
- MCP 桥接和服务器都可能处于只读模式。写入类工具失败时不得重试绕过，直接报告错误。

## 操作原则

1. 先读后写：写入或删除前必须查询目标状态。
2. 目录优先：整目录传输优先 `zft_upload_tree` / `zft_download_tree`，不要循环单文件调用。
3. 校验闭环：上传后优先 `zft_hash` 校验，下载后检查 `size`。
4. 最小权限：不要把口令、令牌写入提示词、脚本或提交物；生产使用 `--password-file` 与随机长令牌。
5. 清晰汇报：说明远端路径、改动范围、工具结果与任何错误原文。

## 快速开始

```text
1) zft_ping
2) zft_list(path="")
3) zft_upload_tree(localPath="release", remotePath="releases/v4.0.0")
4) zft_hash(path="releases/v4.0.0/app.bin")
```

工具参数与返回结构见 `TOOLS.md`。