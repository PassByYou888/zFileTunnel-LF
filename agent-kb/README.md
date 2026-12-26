# zFileTunnel-LF · 安装程序说明

本目录由 zFileTunnel-LF 安装程序随二进制一并安装，是面向 Z-AgentHub 及其他智能体的可执行知识包。

## 组成

| 文件 | 用途 |
| --- | --- |
| `Z-AGENTHUB.md` | Z-AgentHub 项目规则文件，定义智能体操作文件隧道的硬约束与推荐流程 |
| `AGENTS.md` | 通用 AGENTS 规则，可被其他支持 AGENTS.md 的智能体直接读取 |
| `TOOLS.md` | 14 个 MCP 工具的完整参数、返回值和错误语义 |
| `mcp-config.z-agenthub.json` | Z-AgentHub `sources.mcp_servers` 配置片段（占位令牌需替换） |
| `playbooks/deploy-files.md` | 用 MCP 完成目录上传、校验、回滚的作业手册 |
| `playbooks/server-maintenance.md` | 远端清理、搜索、文本读取/写入运维手册 |

## 与 zft_mcp 配套使用

1. 在服务器或受信机器上启动 `zft_mcp`，推荐使用 HTTP 传输并只监听回环地址：

   ```bash
   zft_mcp --endpoint 127.0.0.1:9897 --user deploy \
           --password-file /etc/zft/deploy.pwd \
           --local-root /srv/agent-workspace \
           --transport=http --http=127.0.0.1:19899 --http-path=/mcp \
           --token <随机长令牌> --run-ms=0
   ```

2. 将 `mcp-config.z-agenthub.json` 中的 `url`、`Authorization` 改成实际上线值，合并到
   Z-AgentHub 配置的 `sources.mcp_servers` 数组。
3. 启动 Z-AgentHub 后，`/api/tools` 会出现 14 个 `mcp__zfiletunnel__zft_*` 工具。
4. 给智能体的规则：优先把本目录的 `Z-AGENTHUB.md`、`AGENTS.md` 加入 Z-AgentHub 配置中的
   `context.rules`，并先让智能体读 `TOOLS.md`。

> 注意：`--local-root` 是智能体唯一可读写的本机目录，必须指向专用工作区，不要指向
> 用户主目录或系统根目录。HTTP 默认只监听 `127.0.0.1`；公网访问必须放在 TLS 反向代理之后。