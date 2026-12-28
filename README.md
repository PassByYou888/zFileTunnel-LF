# zFileTunnel-LF

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

**zFileTunnel-LF 是一个基于 LingoFuse 网格的加密文件隧道，用「服务器 + 桌面客户端 + 命令行 + 内置 Web 控制台 + MCP 智能体桥接」替代明文 FTP，用于服务器文件部署、日常维护与 AI 工具接管（Pascal / Lazarus / Free Pascal，MIT 许可证，当前版本 5.2.3）。**

## 这个仓库有什么用

- **加密替代明文 FTP**：所有分块都以 AES-256-CBC + HMAC-SHA256 密封传输，口令不落网，经 PBKDF2-HMAC-SHA256 派生后做挑战-响应认证。
- **服务端 + 客户端 + Web 控制台成套**：`zft_server` 在目标服务器上限定一个根目录作为沙箱，启动后同时提供 LingoFuse 加密端口与内置 Web 控制台；`zft_cli` 提供脚本化维护命令；`zft_studio` 提供跨平台 LCL 桌面客户端；浏览器打开 Web 控制台即可完成登录、浏览、上传、下载、重命名、删除、目录管理与桌面客户端下载。
- **产品级桌面客户端（5.2.0 Flux Workbench 整体重设计）**：按知识库最新 Z-Studio 2.15 Flux Workbench 与浅色规范重做全部界面——76 px 图标导航轨（渐变 Z 品牌瓦片 + 文件 / MCP / 帮助 / 服务端快捷 / 主题）、64 px 顶部命令栏、双 `TZCardPanel` 圆角 16 文件卡与 60 px 行高自绘列表、可折叠传输队列卡 + YaHei 活动日志卡、靛紫渐变主按钮、`TZToggleSwitch` 胶囊开关、MCP 14 工具卡片页、帮助页、72 张 Suite UI 图标；Windows GDI+ 切换 `AntiAliasGridFit` 文本渲染消除彩边/发虚；启动恒浅色（深色仅会话内临时切换），日志路径脱敏；默认 1360×860，窄窗 1120×720 自适应。
- **登录修复（5.2.1）**：修复打开登录窗后焦点落在「服务器地址」、直接输入服务端随机口令会覆盖地址导致无法连接的问题；登录窗默认聚焦「口令」框，支持在地址框或口令框直接粘贴服务端控制台「复制信息」自动解析地址与口令，并对误填 Web 控制台地址、把口令填进地址框、缺少端口等常见误操作给出中文提示；连接中显示进度并明确提示口令错误或服务端未启动。
- **全界面真机 UI 验收与一致性修复（5.2.3）**：Studio 5 处原生消息/输入/确认框统一替换为 Flux Workbench 模态框（`zftstudio.modal.lfm/.pas`），默认浅色、按钮/校验/危险确认全部与 Z-Studio 2.15 一致；修复帮助页与 MCP 页文本卡片高度测量过早导致的文字裁剪；修复单击按钮双触发；补齐帮助页列出的 F1/F5/Ctrl+N/Ctrl+Shift+N/Ctrl+Shift+U/Ctrl+J/Ctrl+Q 快捷键；点击「服务端」复用已打开的图形服务端窗口并前置，不再重复启动隐藏实例；图形服务端深色日志去掉系统白滚动条；中文文件名上传（UTF-8 路径令牌 + `u8hex:` AAD + 旧客户端兼容）修复；Web 控制台补空名校验与移动侧栏关闭复位。
- **Web 控制台弹窗修复（5.2.2）**：修复下载客户端、关于、文件详情等弹窗中「关闭」「知道了」按钮点击报 `b.onClick is not a function` 且弹窗不关闭的问题；没有回调的页脚按钮现在默认关闭弹窗。新增 `scripts/web_ui_click_smoke.py` 真实浏览器点击回归（48 项），并完成控制台服务端、图形服务端与桌面客户端的全系统模拟点击测试。
- **图形化服务端控制台（5.1.0 新增、5.2.0 重设计）**：`zft_server_gui` 与客户端同一套 Flux Workbench 浅色界面（1120×820，圆角输入壳、胶囊开关、状态详情不裁切、YaHei 日志与路径脱敏），双击即可选择共享文件夹、生成口令、一键启动加密服务、查看运行日志、复制连接信息并打开 Web 控制台；不熟悉命令行的用户不再需要面对 CLI。原 `zft_server` 同时修复 Windows 控制台中文乱码与无参直接退出问题：不带参数双击进入「一键本地分享」并自动打开 Web 控制台，`--help`/出错均有中文提示且防闪退。
- **自有品牌图标**：`assets/` 提供青绿底白色上下箭头图标（`.ico` / `.icns` / PNG / SVG）；Windows exe 与快捷方式、Linux 桌面入口、macOS `.app` 均使用该图标。
- **MCP 支持（5.1.0 扩展到 14 个工具，5.2.0 延续）**：`zft_mcp` 支持 stdio 与 Streamable HTTP（`POST /mcp`），内置 `zft_ping`、`zft_list`、`zft_stat`、`zft_hash`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload`、`zft_download`、`zft_upload_tree`、`zft_download_tree`、`zft_read_text`、`zft_write_text`、`zft_search`；提供 `--local-root` 沙箱、`--readonly` 与 Bearer/`X-MCP-Token` 鉴权；已与真实 Z-AgentHub 端到端打通。
- **安装程序内置智能体知识体系**：安装包携带 `agent-kb/`（`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、`mcp-config.z-agenthub.json` 与 playbooks），安装后智能体可直接按规则调用 MCP 完成上传、下载、搜索、文本维护与发布校验。
- **独立安装程序**：Windows x64 Inno Setup 6 `setup.exe`（开始菜单/桌面快捷方式、Agent KB 快捷方式、卸载项、内嵌图标，支持 `/Q` 静默安装）与便携版 zip、Linux x86_64 `tar.gz`（`install.sh` 自动检测 GTK2 并安装桌面入口）、macOS 源码构建脚本（生成 `.app` 包与 `.icns` 图标）。
- **安全边界在服务端**：拒绝绝对路径、`..`、ADS 冒号、Windows 保留设备名与符号链接/重解析点，写操作在只读模式下直接拒绝；Web 端使用 HMAC 挑战登录、HttpOnly + SameSite=Strict 会话 Cookie 与自定义请求头 CSRF 防护；MCP 的本地文件读写被限制在 `--local-root` 沙箱内。
- **可复用核心库与开源工具**：`source/` 下分层清楚的 Pascal 单元，既可嵌入自己的 Pascal 程序，也可把整个仓库当作开箱即用的运维工具；Web 前端与静态资源内嵌进服务端二进制，不依赖 Python、Node 或外置 Web 服务器。

### 适用场景

- 给没有图形化部署工具的服务器做加密文件发布与回滚。
- 在同一局域网或可信网络中维护多台机器的目录，替代配置繁琐、明文传输的 FTP。
- 团队里有人用 Windows / Linux 桌面客户端、有人临时用浏览器时，通过同一套服务端权限与文件沙箱协作。
- 让 Claude Desktop、Cursor、Z-AgentHub 等 MCP 客户端通过 `zft_mcp` 安全地读写服务器文件、搜索目录或部署产物。
- 作为 LingoFuse 网络能力的示例工程：学习如何把一组文件操作注册成 LingoFuse API，并在同一进程内提供 Web 与 MCP 管理入口。

## 工作原理与安全模型

``mermaid
flowchart LR
  Studio["zft_studio（LCL 桌面端）"] --> Client["TFTClient 高层客户端"]
  Cli["zft_cli（命令行）"] --> Client
  Mcp["zft_mcp（MCP stdio/HTTP）"] --> Client
  Browser["浏览器（内置 Web 控制台）"] --> Web["TFTWebServer<br/>HTTP API + 内嵌前端"]
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE 请求/响应帧"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 个 LingoFuse API"]
  LF --> Mesh["LingoFuse TCP 网格（默认 9897）"]
  Web --> Service["TFileTunnelService<br/>认证、路径沙箱、分块与哈希"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service
  Service --> Disk["服务器沙箱根目录"]
``

- **传输层**：LingoFuse 负责 TCP 建链、应用注册与 API 回调分发；`Z.FileTunnel.LingoFuse` 把 17 个操作注册为同名 LingoFuse API：`ping`、`challenge`、`auth`、`logout`、`list`、`stat`、`mkdir`、`remove`、`rename`、`hash`、`upload_begin`、`upload_chunk`、`upload_commit`、`upload_abort`、`download_begin`、`download_chunk`、`download_end`。
- **应用层协议**：请求与响应都走 TDFE 帧，标量字段在前、可选的二进制载荷在后；上传/下载分块载荷经 `SealPayload` 密封为 `IV(16) || ciphertext || HMAC-SHA256(32)`。
- **认证与会话**：`challenge` 返回 32 字节随机 nonce；客户端用 `PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` 派生 `AuthKey`，再以 `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))` 应答；成功后服务端发放会话令牌，并派生分块加密与 MAC 密钥。
- **Web 控制台**：`Z.FileTunnel.Web` 基于 FPC `fphttpserver`，在后台线程监听（默认 `0.0.0.0:9898`），复用同一个 `TFileTunnelService` 实例与服务端口令；会话为随机 Cookie，写操作要求 `X-ZFT-Web: 1` 头；前端源码在 `web/`，经 `scripts/embed_web.py` 生成 `Z.FileTunnel.WebAssets.pas` 后编入二进制。Web 端还提供 `/downloads/client/<文件名>` 下载 `--client-dir` 指定的桌面客户端包。
- **MCP 桥接**：`Z.FileTunnel.MCP` 在 `TFTClient` 之上实现 JSON-RPC 2.0 / MCP `2025-06-18`（兼容 `2025-03-26`、`2024-11-05`），`zft_mcp` 同时提供 stdio 与 HTTP（默认 `127.0.0.1:19899/mcp`）两种传输；工具级错误以 `isError:true` 返回，未知工具返回 `-32602`，
otifications/initialized` 返回 HTTP 202 空体；HTTP 模式校验 `Authorization: Bearer` 或 `X-MCP-Token`，`GET /health` 返回就绪状态与动态工具数量。
- **完整性与续传**：每个分块都有 AAD 绑定（上传绑定 uploadId、序号、偏移、明文长度与远端相对路径；下载绑定 downloadId 等），任何替换、重排或截断都会被 HMAC 拒绝。上传先写 `<目标>.zft.part`，提交时流式计算 SHA-256 并与客户端声明比对后再原子重命名；下载按本地 `.zft.part` 续传，完成后本地 SHA-256 与服务端一致才落成目标文件。
- **路径沙箱**：服务端只接受相对于沙箱根目录的路径，拒绝绝对路径、`..`、冒号与 ADS、Windows 尾部点/空格、`CON/PRN/AUX/NUL/COM1-9/LPT1-9` 等保留设备名；拒绝符号链接与重解析点；不允许删除根目录。

更多细节见 [docs/PRODUCT.md](docs/PRODUCT.md)、[docs/DESIGN.md](docs/DESIGN.md)、[docs/architecture.md](docs/architecture.md)、[docs/protocol.md](docs/protocol.md) 与 [docs/security.md](docs/security.md)。

## 仓库结构与快速开始

- `source/` — 8 个核心单元：`Z.FileTunnel.Crypto`、`Z.FileTunnel.Protocol`、`Z.FileTunnel.Service`、`Z.FileTunnel.LingoFuse`、`Z.FileTunnel.Client`、`Z.FileTunnel.Web`、`Z.FileTunnel.WebAssets`（内嵌前端资源，由脚本生成）、`Z.FileTunnel.MCP`。
- `web/` — Web 控制台自包含前端：`index.html`、`app.css`、`app.js`、`logo.svg`（无外部 CDN 依赖）。
- `demos/zft_server/` — 服务端命令行程序：根目录、监听地址、口令、只读、分块大小与内置 Web 控制台参数；无参双击进入「一键本地分享」并自动打开 Web 控制台。
- `demos/zft_server_gui/` — 图形化服务端控制台（5.1.0 新增、5.2.0 重设计）：同一套 Flux Workbench 界面，管理共享文件夹、口令、端口、只读、启动/停止与实时日志。
- `demos/zft_cli/` — 操作命令行程序：`ping`、`ls`、`stat`、`mkdir`、`mv`、`rm`、`hash`、`upload`、`download`。
- `demos/zft_selftest/` — 63 项自动自测：密码学向量、协议帧、服务层、路径沙箱、续传与 LingoFuse 回环。
- `demos/zft_studio/` — 跨平台 LCL 桌面客户端：`zftstudio.main.lfm/.pas`、`zftstudio.login.lfm/.pas`、`zftstudio.theme.pas`、`zft_studio.lpi/.lpr/.rc/.res`，标准 LCL 控件 + `.lfm` 窗体设计。
- `demos/zft_mcp/` — MCP 桥接程序：stdio 与 HTTP 两种传输、14 个文件管理工具。
- `assets/` — 应用图标（`zft.ico`、`zft.icns`、`zft_icon_256.png`、`zft_icon.svg`）与主题 glyph（`assets/icons/`）。
- `agent-kb/` — Z-AgentHub 智能体知识体系：规则文件、14 工具参数表、MCP 配置片段、部署与维护 playbooks。
- `installers/` — Windows/Linux/macOS 安装与打包脚本、`deps-manifest.json` 依赖清单、`mcp-config.example.json` 示例与构建产物目录 `installers/dist/`。
- `demos/pmmake.pms` 与六个 `.lpi` — Pascal Make 工程描述与 Lazarus 工程文件。每个 demo 目录下的 `Z.Define.inc` 是编译 include 的随仓副本，与 `dep/zNetV2/source/Z.Define.inc` 一致。
- `dep/` — 随仓的 LingoFuse、zNetV2、zIPC 源码与运行库副本，克隆即可编译。
- `docs/` — 产品定义、设计说明、架构、协议、安全、界面设计、验证记录与实机截图。
- `scripts/embed_web.py` — 把 `web/` 前端打包生成 `Z.FileTunnel.WebAssets.pas`（改前端后重新生成并重编服务端）。
- `scripts/web_smoke.py` — 纯 Python 标准库 Web 控制台接口冒烟测试。
- `scripts/mcp_smoke.py` — 纯 Python 标准库 MCP 端到端测试（HTTP + stdio + 只读 + 中文路径 + 递归树/文本/搜索）。
- `scripts/test_agenthub_e2e.py` — 拉起真实 Z-AgentHub 验证 14 个 MCP 工具的端到端测试。
- `scripts/make_icons.py` — 用 Pillow 确定性生成 `.ico`、PNG 与主题 glyph 图标。
- `scripts/build_windows_installer.ps1` — 生成 Windows 便携包与 Inno Setup 6 安装程序（标准向导/静默安装，完整携带 6 个 exe（含 `zft_server_gui.exe`）、`z_ipc_64.dll`、`assets/`（含 72 张 UI 图标）、`agent-kb/`、`web/`、`docs/` 与依赖清单）。
- `scripts/verify-selfcontained.ps1` — 自包含与绝对路径核验脚本。
- `build.ps1` / `build.cmd` — Windows 一键构建脚本。

### 生成工程并构建

``powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
``

Windows 桌面端图标由 `demos/zft_studio/zft_studio.rc` 与随仓 `zft_studio.res` 在链接时嵌入；修改 `assets/zft.ico` 后可用 FPC 自带 `windres` 重新生成 `.res`。也可以在 Linux 用 FPC 直接编译控制台/MCP 工程与 LCL GTK2 版本；Lazarus 工程同样可在 macOS 的 Lazarus 中打开（macOS 为 L3 源码级适配，未在实机编译验证，`installers/macos/build_and_install.sh` 提供本机构建、`.app` 打包与安装脚本）。修改 `web/` 前端后先执行：

``powershell
python scripts\embed_web.py
``

生成的可执行文件位于 `Binary/`：`zft_server.exe`、`zft_server_gui.exe`、`zft_cli.exe`、`zft_selftest.exe`、`zft_studio.exe`、`zft_mcp.exe`（Linux 下同名无后缀）。Windows 安装程序：

``powershell
powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1
``

产物位于 `installers/dist/`：`zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`、`...portable.zip` 与 `SHA256SUMS-windows-v5.2.3.txt`。

### 安装与依赖

- **Windows x64**：双击 `zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`。安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`，创建带自有图标的开始菜单/桌面快捷方式、Agent KB 快捷方式与用户级卸载项，可在「设置 → 应用」或开始菜单卸载。安装包内含 6 个可执行文件（客户端 `zft_studio.exe`、图形服务端 `zft_server_gui.exe` 与命令行服务端/CLI/MCP/自测）、Web 资源、文档、许可证、`assets/` 图标、`agent-kb/` 智能体知识体系与 `deps-manifest.json`；安装后开始菜单/桌面同时提供「zFileTunnel Studio」与「zFileTunnel 服务端控制台」快捷方式；**无需 Python / Node.js / .NET / Java / VC++ 运行库**，Pascal 运行时与 LCL 已静态链接，仅依赖 Windows 自带系统 DLL。参数：`/Q` 静默安装；卸载脚本支持 `-Quiet` 与 `-InstallDir`。
- **Linux x86_64**：解压 `zFileTunnel-LF_v5.2.3_linux-x86_64.tar.gz`，执行 `./install.sh`（可用 `ZFT_INSTALL_DIR`、`ZFT_BIN_DIR` 自定义目录）。`install.sh` 会检查 GTK2 运行库（Debian/Ubuntu：`sudo apt-get install libgtk2.0-0 libgdk-pixbuf2.0-0 libpango-1.0-0 libx11-6`），安装 `~/.local/bin` 符号链接、带 `assets/zft_icon_256.png` 图标的桌面入口、`assets/` 与 `agent-kb/`；`zft_server / zft_cli / zft_mcp / zft_selftest` 只依赖 glibc。卸载执行 `~/.local/opt/zFileTunnel-LF/uninstall.sh`。
- **macOS**：当前为 L3 源码级适配，未在真机编译；具备 Xcode CLT 与 Lazarus/FPC 后可在源码包运行 `installers/macos/build_and_install.sh`，本地构建 Cocoa 桌面端、生成带 `zft.icns` 图标的 `zFileTunnel Studio.app`，并安装到 `~/.local/opt/zFileTunnel-LF`（含 `assets/` 与 `agent-kb/`），运行 `zft_selftest` 复核。

### 启动服务端（含 Web 控制台）

``powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --web 0.0.0.0:9898 --client-dir .\clients
``

推荐直接双击 `zft_server_gui.exe` 使用图形服务端控制台；也可以不带任何参数双击 `zft_server.exe` 进入「一键本地分享」（自动选择 `%USERPROFILE%\zFileTunnelShare`、生成 `ZFT-XXXXXXXX` 口令、启动服务并打开 Web 控制台，控制台中文使用 UTF-8 正常显示且不会启动后闪退）。命令行方式下口令也可以来自环境变量 `ZFT_PASSWORD`；不传 `--password` 时启动前会交互询问。无参/独占控制台出错时会等待回车，脚本可用 `--no-pause` 关闭；按回车停止服务。

- `--web=0.0.0.0:9898` 指定 Web 控制台监听地址（默认 `0.0.0.0:9898`，只填端口时绑定所有网卡）；`--no-web` 可关闭 Web 控制台，仅保留 LingoFuse 加密端口。
- `--client-dir=<目录>` 指定桌面客户端安装包目录，Web 控制台「下载桌面客户端」会列出该目录里的文件并通过 `/downloads/client/<文件名>` 提供下载；未设置时该区域提示未提供客户端包。可将 `installers/dist/` 中的 Windows 安装程序与 Linux 压缩包放进该目录供浏览器下载。
- Web 控制台与客户端共用同一口令、同一沙箱根目录与同一只读开关；浏览器与 `zft_studio`/`zft_cli`/`zft_mcp` 可以同时在线。

### 使用命令行客户端

``powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
``

`ping` 直接走低层 LingoFuse，不需要应用层认证，可用来确认服务在线。

### 图形界面

直接运行 `zft_studio.exe`（Linux 下为 `zft_studio`）。启动后先弹出独立登录窗口（Flux Workbench 渐变头 + 卡片表单）：可填写服务器地址/用户名/口令并连接，或点击「启动本地演示」在本机起一个回环演示服务（127.0.0.1:19897）并自动连接。进入主界面后：左侧 76 px 图标导航轨切换「文件 / MCP / 帮助 / 服务端」；顶部 64 px 命令栏显示当前页面标题、连接信息与连接/刷新按钮；双击文件夹进入；双击本地文件上传、双击远端文件下载；把系统文件拖进窗口即可上传到当前远端目录；支持 `Ctrl+C` / `Ctrl+V` 复制粘贴、`F5` 刷新、右键菜单（上传/下载/新建文件夹/重命名/删除/校验 SHA-256）；底部队列卡可折叠并与自动换行的日志卡拖动分栏。`--smoke --auto` 可自动完成一次端到端演示（49 项断言）并退出；`--theme=light|dark|system` 切换主题；`--shot=<png>`、`--shot-login=<png>`、`--shot-mcp=<png>`、`--shot-narrow=<png>` 输出各状态真实客户区截图。

### 使用 MCP Server

stdio 模式（Claude Desktop / Cursor 等本地 MCP 客户端常用；口令建议来自 `--password-file` 或环境变量 `ZFT_PASSWORD`）：

``powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=stdio
``

HTTP 模式（默认监听 `127.0.0.1:19899/mcp`，可用 `--http`、`--http-path` 覆盖；生产环境请设置 `--token`）：

``powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=http --http=127.0.0.1:19899 --http-path=/mcp --token=change-me-mcp-token
``

- 客户端配置示例见 `installers/mcp-config.example.json`；Z-AgentHub 专用配置片段与规则见安装目录 `agent-kb/`（`mcp-config.z-agenthub.json`、`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`）。
- 可用工具（14 个）：`zft_ping`、`zft_list`、`zft_stat`、`zft_hash`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload`、`zft_download`、`zft_upload_tree`、`zft_download_tree`、`zft_read_text`、`zft_write_text`、`zft_search`。
- 安全约束：所有本地路径限定在 `--local-root` 内（拒绝 `../` 逃逸）；`--readonly` 或服务端只读时禁止写操作（只读仍允许读文本与搜索）；HTTP 未带正确令牌返回 401。
- 健康检查：`GET http://127.0.0.1:19899/health` 返回 `ok/server/version/transport/path/authRequired/tools/calls`。

### 使用 Web 控制台

用浏览器打开 `http://<服务器地址>:9898/`，输入服务端口令登录后即可：

- 浏览目录、点击文件夹进入、回上级、刷新；
- 拖拽或点击上传文件（分块上传，支持中文文件名与带空格文件名）；
- 下载、重命名、删除文件与目录，查看文件大小/修改时间并触发 SHA-256 校验；
- 在「下载桌面客户端」中查看并下载 `--client-dir` 提供的客户端包；
- 切换浅色/深色主题，桌面端与 Web 端配色保持一致。

## 验证与边界

- **自动自测**：`zft_selftest` 覆盖 SHA-256、HMAC（RFC 4231）、PBKDF2、AES-256（FIPS-197 C.3 向量）、空明文/篡改/AAD 拒绝、TDFE 往返、认证、路径沙箱、分块上传下载、断点续传、只读、登出与 LingoFuse 回环；Windows 与 Linux 实测均为 `RESULT pass=63 fail=0`。
- **Web 控制台实测**：`scripts/web_smoke.py` 覆盖控制台与静态资源、安全响应头、挑战登录、Cookie 属性、未登录拒绝、CSRF 头校验、目录创建/上传分块/中文空格文件名/哈希/重命名/分块下载/删除/越界路径拒绝/客户端包下载/登出等；Windows 与 Linux 实测 `RESULT pass=33 fail=0`。
- **MCP 实测**：`scripts/mcp_smoke.py` 覆盖 `/health`、401 鉴权、`initialize` 协议版本协商、202 通知、14 个工具 schema 与调用、中文空格文件名上传/哈希/下载往返、UTF-8 文本读写与截断、目录递归上传下载、中文搜索、`local-root` 逃逸拒绝、递归/非递归删除、未知工具 `-32602`、只读拦截、stdio 逐行交互；实测 `MCP_SMOKE_OK pass=50 fail=0`。
- **真实 Z-AgentHub 端到端**：`scripts/test_agenthub_e2e.py` 拉起真实 Z-AgentHub 与 `zft_server`/`zft_mcp`，验证 `/api/tools` 暴露 14 个 `mcp__zfiletunnel__zft_*` 工具并成功调用 ping/write_text/read_text/upload_tree/search/download_tree/hash，实测 `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`。
- **桌面图形界面实测**：`zft_studio --smoke --auto` 在 Windows x64（浅/深色）与 Linux x86_64 + GTK2 + Xvfb（浅/深色）均 `SMOKE_OK pass=58 fail=0`，覆盖 Flux Workbench 结构（76 px 图标导航轨、64 px 顶部命令栏、双卡片文件区、自绘列表、72 张 UI 图标）、登录焦点默认在口令框、连接信息摘要粘贴解析、地址校验与错误口令提示、登录对话框连接认证、本地/远端列表、上传/下载与 SHA-256 校验、目录管理、队列折叠/展开、MCP 14 工具页、帮助页、主题切换、窄窗布局与真实客户区截图；并在真实外部 `zft_server.exe` 上完成「打开服务端 → studio 直接输入口令回车登录」实测。
- **安装程序实测**：Windows 使用 Inno Setup 6 安装器（`/VERYSILENT` 实测）安装 6 个 exe（含 `zft_server_gui.exe`）+ `z_ipc_64.dll` + `assets/` + `agent-kb/`，校验开始菜单/桌面快捷方式、卸载注册表项、已安装 `zft_selftest` 63/0、已安装 `zft_studio --smoke` 58/0 与卸载清理；Linux 安装包在 Linux x86_64 完成安装、GTK2 检测、桌面入口图标、Agent KB、已安装 selftest 与 studio smoke 及卸载实测。
- **跨进程 CLI 实测**：Windows x64 与 Linux x86_64 下 `zft_server` + `zft_cli` 使用中文目录、中文带空格文件名完成 `mkdir`、`upload`、`hash`、`ls`、`download`、`mv`、`rm --recursive`，上传和下载文件 SHA-256 一致。
- **平台覆盖**：Windows x64 与 Linux x86_64 为完整验证平台（服务端、CLI、MCP、自测、LCL 图形界面、Web 控制台与安装脚本均已实测）。**macOS 当前为源码级适配（L3）**：POSIX 路径、`DARWIN` 字体与 Unix 截图分支已写好，LCL 工程可直接在 macOS Lazarus 中打开，并提供 `installers/macos/build_and_install.sh`（含 `.app`/`.icns`），但本仓库没有 macOS 真机/交叉编译环境，未编译、未运行；Delphi 未实机验证。AES 只做了标准单块向量与本地回环，未与 OpenSSL/.NET 做外部互操作测试。`ipc:` 本地端点、多客户端并发、超大文件（GB 级）与断网重连属于未验证边界。
- **不是什么东西**：本项目不是完整的 FTP 协议兼容实现，不主动监听被动端口做数据连接，也不做用户权限分级；它把单个服务端进程可访问的文件范围限定在一个沙箱根目录内，认证为单口令模型。Web 控制台与 MCP HTTP 默认走明文 HTTP，请仅在可信内网使用或置于 HTTPS 反向代理之后；对外暴露时务必设置 MCP `--token` 并通过防火墙限制服务端口。

## 项目依赖与代码统计

- **依赖关系**：核心库依赖随仓的 `dep/lingofuse`、`dep/zNetV2`（含 `source/sec`）与 `dep/zIPC`；LingoFuse 依赖 zNetV2 的 `Z.Core`、`Z.DFE` 与网络单元；Web 控制台与 MCP HTTP 只依赖 FPC 自带 `fphttpserver` 与 `fcl-json`，前端零外部依赖。运行已编译程序不需要 Python/Node。`dep/zNetV2/binary/` 保留上游随附的 zIPC 运行库与第三方内存分配器二进制（仅使用 IPC 时需要）。
- **代码规模**：`source/` 8 个核心单元（含 Web 服务、内嵌前端资源与 MCP 桥接）；`web/` 前端 4 个文件；`demos/` 5 个示例（服务端、命令行、自测、LCL 界面、MCP）与 `demos/pmmake.pms`；`assets/` 图标与 glyph；`agent-kb/` 智能体知识体系；`installers/` 含 Windows/Linux/macOS 安装脚本与依赖清单；`docs/` 含产品、设计、架构、协议、安全、界面、验证、自构建与依赖补丁说明及实机截图。
- **AI 重生成成本估算**：核心库、Web 前端、MCP 与示例按上下文约 60 万 token 估算（假设值，实际随模型与上下文裁剪方式浮动），随仓依赖不计入。

## Z 系工具体系与仓库互链

- 工具体系底座：Z-AgentHub（含 Z-AgentHub RAG 信息支持子系统）。
- 依赖 Z-AgentHub 的工具：Z-AgentHub RAG、Z-AgentChat、ZSearch Studio、zWiki-LF。
- 层级关系：Z-AgentChat 是最高层应用；其下为中间层 ZSearch Studio；底座为 Z-AgentHub（含 RAG）。
- 检索链路：Z-AgentChat 触发搜索时，把搜索请求转给 ZSearch Studio；ZSearch Studio 按当前环境决定是否检索 zWiki-LF，并同时把查询转给 Z-AgentHub RAG。
- 本仓库定位：本仓库是 Z 系工具体系中的工具之一，不直接参与 Z-AgentChat → ZSearch Studio → zWiki-LF / Z-AgentHub RAG 的检索链。

### 其他 Z 系工具仓库

- Z-Studio Desktop：https://github.com/PassByYou888/Z-Studio
- Z-AgentHub（含 RAG）：https://github.com/PassByYou888/Z-AgentHub
- Z-AgentChat：https://github.com/PassByYou888/Z-AgentChat
- ZSearch Studio：https://github.com/PassByYou888/ZSearch-Studio
- Z-MediaStudio：https://github.com/PassByYou888/Z-MediaStudio
- Z.ImLang Studio：https://github.com/PassByYou888/Z-ImLang
- zCaption Studio（zCaption-LF）：https://github.com/PassByYou888/zCaption-LF
- zWiki-LF：https://github.com/PassByYou888/zWiki-LF
- Z-Snap：https://github.com/PassByYou888/Z-Snap
- zSDCPP-LF（zSDStudio）：https://github.com/PassByYou888/zSDCPP-LF
- zShell（远程执行工作室）：https://github.com/PassByYou888/zShell

## 运行截图与演示

### LCL 桌面端 `zft_studio`（Windows）

`zft_studio` 是本仓库的图形界面客户端（5.2.0 在 Z-Studio 2.15 Flux Workbench 上整体重设计）：独立登录窗口（靛紫渐变品牌头 + 白色圆角卡片 + 站点菜单按钮 + 紫色胶囊开关）；主界面为 76 px 图标导航轨 + 64 px 顶部命令栏 + 双卡片本地/服务器文件列表（60 px 行高、圆角选中条）+ 可折叠队列卡与 YaHei 活动日志卡 + 28 px 底部状态条；窗体在 `.lfm` 中声明、事件在 `.pas` 中绑定，自绘控件基于 `ZFTStudio*` 跨平台表面（Windows GDI+ `AntiAliasGridFit` / Linux LCL Canvas），启动恒浅色（深色仅会话内切换），布局不再暴露绝对路径，窗口可自由缩放。

Windows 浅色主界面（1360×860，自动完成上传与下载校验后）：

![zft_studio Windows 浅色主界面](docs/screenshots/zft_studio_light.png)

Windows 深色主界面：

![zft_studio Windows 深色主界面](docs/screenshots/zft_studio_dark.png)

独立登录对话框（浅色 / 深色）：

![zft_studio 登录对话框浅色](docs/screenshots/zft_studio_login_light.png)

![zft_studio 登录对话框深色](docs/screenshots/zft_studio_login_dark.png)

MCP 与自动化页（14 个智能体工具，浅色 / 深色）：

![zft_studio MCP 页浅色](docs/screenshots/zft_studio_mcp_light.png)

![zft_studio MCP 页深色](docs/screenshots/zft_studio_mcp_dark.png)

1120×720 窄窗口布局（浅色 / 深色，日志卡自动隐藏、类型列隐藏、双栏不重叠）：

![zft_studio 窄窗口浅色](docs/screenshots/zft_studio_narrow_light.png)

![zft_studio 窄窗口深色](docs/screenshots/zft_studio_narrow_dark.png)

图形化服务端控制台 `zft_server_gui`（5.2.0 重设计：1120×820、圆角输入壳、紫色胶囊开关、完整状态详情与 YaHei 日志，一键启动服务）：

![zft_server_gui 服务端控制台](docs/screenshots/zft_server_gui.png)

### LCL 桌面端 `zft_studio`（Linux GTK2）

Linux 浅色 / 深色主界面：

![zft_studio Linux 浅色主界面](docs/screenshots/zft_studio_linux_light.png)

![zft_studio Linux 深色主界面](docs/screenshots/zft_studio_linux_dark.png)

Linux 登录对话框（浅色 / 深色）：

![zft_studio Linux 登录浅色](docs/screenshots/zft_studio_linux_login_light.png)

![zft_studio Linux 登录深色](docs/screenshots/zft_studio_linux_login_dark.png)

Linux MCP 页（浅色 / 深色）：

![zft_studio Linux MCP 浅色](docs/screenshots/zft_studio_linux_mcp_light.png)

![zft_studio Linux MCP 深色](docs/screenshots/zft_studio_linux_mcp_dark.png)

Linux 1000×667 窄窗（浅色 / 深色）：

![zft_studio Linux 窄窗浅色](docs/screenshots/zft_studio_linux_narrow_light.png)

![zft_studio Linux 窄窗深色](docs/screenshots/zft_studio_linux_narrow_dark.png)

### 内置 Web 控制台

服务端启动后浏览器直接访问即可，无需外置 Web 服务。5.2.0 起 Web 控制台与桌面端统一为靛紫浅色 Flux Workbench：默认浅色（深色仅会话内切换），白卡、蓝灰阴影、76 px 半透明顶栏与靛紫渐变主按钮/Logo；登录页为品牌说明 + 口令表单，控制台包含目录统计、文件表格、上传队列、传输进度浮层、桌面客户端下载入口与操作弹窗。

浅色 / 深色登录页：

![Web 控制台浅色登录页](docs/screenshots/web_login_light.png)

![Web 控制台深色登录页](docs/screenshots/web_login_dark.png)

浅色 / 深色控制台主界面（文件列表与桌面客户端入口）：

![Web 控制台浅色主界面](docs/screenshots/web_console_light.png)

![Web 控制台深色主界面](docs/screenshots/web_console_dark.png)

「下载桌面客户端」弹窗与「新建文件夹」操作弹窗：

![Web 下载桌面客户端弹窗](docs/screenshots/web_clients_light.png)

![Web 新建文件夹弹窗](docs/screenshots/web_newfolder_light.png)

## 许可证

本项目原创部分采用 MIT License，全文见 [LICENSE](LICENSE)；第三方依赖的归属与许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)。

## 关于作者

作者：老张（PassByYou888）。做这个项目是想把 LingoFuse 的加密传输能力落到一个真正能替代 FTP 的日常工具上，让部署与维护文件既安全又省心；5.2.0 起桌面端按最新 UI 规范与成熟 FTP 客户端习惯重做，5.2.1 修复登录窗焦点与连接引导，5.2.2 修复 Web 控制台弹窗按钮异常，5.2.3 完成全界面真机 UI 验收与统一模态框、文本卡片、快捷键与服务端唤起修复，MCP 扩展为 14 个智能体工具，安装程序内置图标与 Z-AgentHub 知识体系，让 Windows、Linux 与浏览器都能随手管理服务器文件，也能被 AI 工具安全接管。欢迎 Issue 与 PR；采用前请自行编译验证，尤其是生产环境请先评估口令管理、端口暴露面与备份策略。2026 年起维护，状态以仓库提交与 Issue 为准。