# 产品定义 · zFileTunnel-LF 5.0.0

## 1. 一句话定位

**zFileTunnel-LF 是基于 LingoFuse 网格的加密文件隧道，是面向服务器文件部署与日常维护的「客户端 + 服务器 + Web 控制台 + MCP 智能体工具」一体化开源工具，用来替代明文 FTP。**

## 2. 目标用户与核心任务

- **运维 / 独立开发者**：把本地发布目录同步到服务器、改配置、清理旧版本；用桌面端 `zft_studio` 双栏拖放传输、队列与哈希校验，或用浏览器 `zft_server --web` 管理。
- **不愿开放 FTP 的管理员**：需要加密认证、路径沙箱、低暴露面；以 LingoFuse 认证 + AES-256-CBC/HMAC-SHA256 分块加密 + 路径沙箱替代明文 FTP，Web 只做同源会话。
- **AI 智能体 / 自动化**：让 agent 上传、下载、搜索、改文本、校验发布；`zft_mcp` 提供 14 个 MCP 工具（stdio + Streamable HTTP），可接入 Z-AgentHub。
- **跨平台桌面用户**：Windows、Linux（含 macOS 兼容目标）一致体验；LCL 标准控件 + `.lfm` 设计文件，浅/深/跟随系统主题，窗口可自由缩放。

## 3. 核心能力（5.0.0）

- **加密文件隧道**：控制与数据同一加密会话；分块传输、断点续传、SHA-256 校验、覆盖/续传策略。
- **桌面工作室 `zft_studio`**：独立登录对话框；双栏本地/远端文件表；工具栏与右键菜单；拖放/复制粘贴；
  可折叠传输队列与日志；浅色/深色/跟随系统三态主题；窗口自由缩放（<1120 px 自动隐藏日志与快捷键提示）。
- **Web 控制台**：`zft_server --web` 启动后浏览器登录，可浏览、上传、下载、新建/重命名/删除、
  下载客户端；无需安装桌面端即可管理服务器。
- **命令行 `zft_cli`**：脚本化列目录、上传、下载、删除，适合发布流水线。
- **MCP 桥接 `zft_mcp`**：14 个工具覆盖目录浏览、递归上传/下载、文本读写、搜索、重命名、删除、
  SHA-256 校验；`--local-root` 本地沙箱、`--readonly`、Bearer/`X-MCP-Token` 鉴权、stdio/HTTP。
- **智能体知识体系**：安装包 `agent-kb/` 内置 `Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、
  `mcp-config.z-agenthub.json` 与作业手册 playbooks。
- **安装与交付**：Windows 自解压安装程序（开始菜单/桌面快捷方式、卸载项、图标）、
  Linux `tar.gz + install.sh`（桌面入口与 PNG 图标）、macOS L3 源码构建脚本（`.app` 包与 `.icns`）。

## 4. 非目标

- 不实现匿名 FTP、FTPS/SFTP 协议兼容；不对接外部 FTP 服务器。
- 不提供多租户细粒度 ACL、账号数据库或云盘同步；账号来自服务器启动参数/口令文件。
- 不替代对象存储/CDN；Web 控制台只面向单节点服务器文件管理。
- macOS 仅为 L3 源码级安装脚本，未做代码签名与公证。

## 5. 成功标准

1. 新用户在 Windows 双击安装包即可在开始菜单看到带自定义图标的 `zFileTunnel Studio`，三步内完成连接。
2. 任意 1280×800 ↔ 960×640（Linux 1000×667）缩放不出现遮挡、溢出或白色滚动条；浅/深两套主题对比度可读，界面与 Z 系工具体系 Flux Workbench 一致。
3. 智能体通过 Z-AgentHub 能发现并调用 14 个 `zft_*` 工具完成上传目录、读文本、搜索与校验闭环。
4. 发布门禁全绿：自检、Web 冒烟、MCP 冒烟、AgentHub 端到端、桌面端双主题冒烟、仓库审计。

## 6. 版本与分发

- 版本：`5.0.0`；许可证：MIT。
- 仓库：GitHub / Gitee `PassByYou888/zFileTunnel-LF`；项目页 `https://zpascal.net/project.html?id=zfiletunnel-lf`。
- 安装包：`installers/dist/zFileTunnel-LF_v5.0.0_windows-x64-setup.exe`、
  `...portable.zip`、`...linux-x86_64.tar.gz` 及 SHA256 校验文件。