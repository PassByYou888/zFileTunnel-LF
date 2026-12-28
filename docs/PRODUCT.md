# 产品定义 · zFileTunnel-LF 5.2.3

## 1. 一句话定位

**zFileTunnel-LF 是基于 LingoFuse 网格的加密文件隧道，是面向服务器文件部署与日常维护的「客户端 + 服务器 + Web 控制台 + MCP 智能体工具」一体化开源工具，用来替代明文 FTP。**

## 2. 目标用户与核心任务

- **运维 / 独立开发者**：把本地发布目录同步到服务器、改配置、清理旧版本；用桌面端 `zft_studio` 双栏拖放传输、队列与哈希校验，或用浏览器 `zft_server --web` 管理。
- **不愿开放 FTP 的管理员**：需要加密认证、路径沙箱、低暴露面；以 LingoFuse 认证 + AES-256-CBC/HMAC-SHA256 分块加密 + 路径沙箱替代明文 FTP，Web 只做同源会话。
- **AI 智能体 / 自动化**：让 agent 上传、下载、搜索、改文本、校验发布；`zft_mcp` 提供 14 个 MCP 工具（stdio + Streamable HTTP），可接入 Z-AgentHub。
- **跨平台桌面用户**：Windows、Linux（含 macOS 兼容目标）一致体验；LCL 标准控件 + `.lfm` 设计文件，默认浅色（深色仅会话内切换），窗口可自由缩放。

## 3. 核心能力（5.2.3）

- **加密文件隧道**：控制与数据同一加密会话；分块传输、断点续传、SHA-256 校验、覆盖/续传策略。
- **桌面工作室 `zft_studio`**：独立登录对话框（5.2.1 默认聚焦口令框，支持粘贴服务端「复制信息」自动解析地址与口令，误填地址/口令给出中文提示）；76 px 图标导航轨 + 64 px 顶部命令栏；双栏本地/远端文件表（60 px 行高）；工具栏与右键菜单；拖放/复制粘贴；可折叠传输队列与自动换行日志；MCP/帮助/服务端快捷入口；默认浅色（深色仅会话内切换）；默认 1360×860，窗口自由缩放（<1240 px 自动隐藏日志与快捷键提示）。
- **图形服务端控制台 `zft_server_gui`（5.1.0 新增、5.2.0 重设计）**：与 Z 系工具同款 Flux Workbench 界面，双击即用——选择共享文件夹、生成口令、端口与只读开关、一键启动/停止服务、查看实时中文日志、复制连接信息、打开 Web 控制台。
- **开箱即用的命令行服务端 `zft_server`**：Windows 控制台 UTF-8 中文输出无乱码；无参双击进入「一键本地分享」并自动打开 Web 控制台；出错有中文引导并停留等待回车（`--no-pause` 可关闭），不再打开即闪退。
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

1. 新用户在 Windows 双击安装包即可在开始菜单/桌面看到带自定义图标的 `zFileTunnel Studio` 与 `zFileTunnel 服务端控制台`，三步内完成连接或启动服务。
2. 任意 1360×860 ↔ 1120×720 缩放不出现遮挡、溢出或裁切；浅/深两套主题对比度可读，界面与 Z 系工具体系 Flux Workbench 一致。
3. 智能体通过 Z-AgentHub 能发现并调用 14 个 `zft_*` 工具完成上传目录、读文本、搜索与校验闭环。
4. 发布门禁全绿：自检、Web 冒烟、MCP 冒烟、AgentHub 端到端、桌面端双主题冒烟、仓库审计。

## 6. 版本与分发

- 版本：`5.2.3`；许可证：MIT。
- 仓库：GitHub / Gitee `PassByYou888/zFileTunnel-LF`；项目页 `https://zpascal.net/project.html?id=zfiletunnel-lf`。
- 安装包：`installers/dist/zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`、
  `...portable.zip`、`...linux-x86_64.tar.gz` 及 SHA256 校验文件。