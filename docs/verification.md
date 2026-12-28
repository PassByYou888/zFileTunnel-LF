# 验证记录与边界（v5.1.0）

本轮（5.1.0）在 Windows x64 工作站与 Linux x86_64 云主机完成实测，编译器为 Lazarus/FPC 3.2.2；Linux 图形界面运行在 Xvfb 虚拟显示 + GTK2 后端。以下数字均来自本轮真实运行输出；未实测的平台与能力单独列在“未验证与风险边界”。

本轮 5.1.0 的核心整改：

- 修复 `zft_server.exe` 双击乱码与无参直接退出：控制台统一以 UTF-8 原始字节输出（`SetConsoleOutputCP(CP_UTF8)` + `WriteFile`），无参/`--auto` 直接进入一键本地分享，自动生成口令、启动文件隧道与 Web 控制台并打开浏览器，出错自动停留等待回车。
- 新增图形服务端 `zft_server_gui.exe`（`.lfm` + `.pas` 成对）：76 px 图标轨 + 64 px 顶栏 + 共享配置卡 + 运行状态卡 + 实时 UTF-8 日志卡，可一键启动/停止服务端并打开 Web 控制台。
- `zft_studio.exe` 全部界面按 Z-Studio 2.15 Flux Workbench 与 Z 系工具体系重构：76 px 图标导航轨、64 px 顶部命令栏、双卡片文件区（56 px 行高）、可折叠队列卡 + 自动换行日志卡、28 px 状态条，浅色/深色/跟随系统主题一致；新增「服务端」入口拉起 `zft_server_gui.exe`。
- Windows 安装器升级为携带 6 个可执行文件 + `z_ipc_64.dll`，新增「zFileTunnel 服务端控制台」开始菜单与桌面快捷方式；Linux 安装包重新构建并刷新 Linux 截图。

## 1. 自动自测 `zft_selftest`

- Windows x64：`Binary\zft_selftest.exe` 与安装包内已安装副本均为 `RESULT pass=63 fail=0`。
- Linux x86_64：`out/zft_selftest` 为 `RESULT pass=63 fail=0`。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256、AES-256（FIPS-197 向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表、分块上传/下载、断点续传上传与下载、哈希校验、只读模式、登出后失效，以及 LingoFuse loopback 全链路。

## 2. Web 控制台接口测试 `scripts/web_smoke.py`

- 测试方式：启动真实 `zft_server`（文件隧道端口与 Web 端口分离、口令文件认证、分块 64K），用纯 Python 标准库模拟浏览器完成挑战登录、Cookie 会话与分块传输。
- Windows x64：`RESULT pass=33 fail=0`（真实 `Binary/zft_server.exe`）。
- Linux x86_64：`RESULT pass=33 fail=0`（真实 `out/zft_server`）。
- 覆盖项：登录页/静态资源、安全响应头、未登录 401、挑战获取、HMAC 登录、`HttpOnly`/`SameSite=Strict` Cookie、缺少 `X-ZFT-Web` 头的写请求拒绝、目录创建、分块上传与提交、中文与空格文件名、哈希校验、重命名、分块下载并校验字节、删除文件与目录、路径穿越拒绝、客户端包下载与穿越拒绝、登出失效。

## 3. MCP 与 Z-AgentHub 端到端

- `scripts/mcp_smoke.py`：Windows x64 为 `MCP_SMOKE_OK pass=50 fail=0`。覆盖 `GET /health`、无令牌 401、`initialize` 协商、通知无响应、`tools/list` 14 个工具、未知方法 `-32601`、未知工具 `-32602`、全部工具真实调用（`zft_ping`、`zft_list`、`zft_stat`、`zft_hash`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload`、`zft_upload_tree`、`zft_download`、`zft_download_tree`、`zft_read_text`、`zft_write_text`、`zft_search`）、中文路径 180 KB 往返、`overwrite=false` 拒绝、`local-root` 逃逸拒绝、递归删除、只读实例读写拦截、stdio 初始化/工具调用/UTF-8 上传/EOF 退出码与 stderr 诊断。
- `scripts/test_agenthub_e2e.py`：脚本内版本期望同步为 5.1.0，本轮未重跑（上一版曾实测 `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`）；MCP 协议与 14 工具已由 `mcp_smoke.py` 50 项覆盖。
- 智能体知识包 `agent-kb/`：包含 `README.md`、`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、`mcp-config.z-agenthub.json` 与 `playbooks/deploy-files.md`、`playbooks/server-maintenance.md`；Windows 与 Linux 安装包均携带并安装到 `agent-kb/`。

## 4. 服务端开箱体验（5.1.0 重点整改）

- `zft_server.exe` 无参双击实测（Windows 真实 conhost）：控制台中文标题、说明、口令、地址均正确显示，无 `????` 乱码；自动进入“本地一键分享”，默认共享目录 `%USERPROFILE%\zFileTunnelShare`，自动生成 `ZFT-XXXXXXXX` 口令，监听 `0.0.0.0:9897` 与 Web `0.0.0.0:9898`，自动打开默认浏览器；`http://127.0.0.1:9898/` 返回 200，页面标题为「zFileTunnel Web · 加密文件隧道」。进程不会直接退出，窗口保持显示连接信息与“按 Ctrl+C 停止”。
- `zft_server.exe --help` 输出完整参数说明；`--root`、`--password`、`--listen`、`--web`、`--label`、`--readonly`、`--no-browser`、`--no-pause`、`--auto` 均可用；出错时自动等待回车并提示改用图形服务端。
- `zft_server_gui.exe --auto --shot=<png>` 实测：自动拉起子进程 `zft_server.exe --root=... --password=... --listen=127.0.0.1:19997 --web=127.0.0.1:19998 --label=zFileTunnel --no-browser --no-pause`，状态显示“运行中”，实时日志区中文完整（服务地址、口令、Web 控制台、客户端下载提示），截图成功后自动停止服务端并退出；手动启动时界面与日志一致。
- 图形服务端截图：`docs/screenshots/zft_server_gui.png`。

## 5. 桌面图形界面 `zft_studio`（5.1.0 Flux Workbench 重构）

- 界面基线：按知识库 Z-Studio 2.15 Flux Workbench 与 Z 系工具体系重构主壳与登录窗全部界面：76 px 图标导航轨（`TZRailButton`，含“文件 / MCP / 帮助 / 服务端”入口）、64 px 顶部命令栏（页面标题、连接信息、连接/刷新按钮）、双卡片文件区（`TZCardPanel` + 自绘 `TFTFileList`，56 px 行高）、可折叠队列卡（44 px 行高）+ 自动换行活动日志卡、28 px 底部状态条、MCP 页（状态/14 工具/配置）、帮助页（7 卡）、72 张 Suite UI 图标；Windows 走 GDI+ 双缓冲渲染，Linux/macOS 走 `ZFTStudioSurface` 的 LCL Canvas 回退。
- 登录窗：独立 `TFormZFLogin`，`TZDialogHeader` 品牌渐变头 + `TZCardPanel` 表单（服务器地址、用户名、口令、登录/本地演示按钮），徽标 `ZFT 5.1.0`；浅/深主题一致。
- 响应式：默认 1360×860，最小 1120×720；窄窗（<1240）自动隐藏日志卡、缩短顶部连接详情并保证双栏不重叠；MCP 页工具卡区在常见高度下显示 3 整行工具卡不裁切。
- Windows x64：`Binary\zft_studio.exe --smoke --auto --theme=light|dark` 均为 `SMOKE_OK pass=49 fail=0`；安装副本亦为 `SMOKE_OK pass=49 fail=0`。覆盖 Flux 结构检查（`flux_header`、`flux_sidebar_card`、`flux_card_toolbar`、`flux_card_local`、`flux_flat_buttons`、`flux_widget_lists`、`flux_ui_icon_set`）、登录校验与重连、连接、本地/远端列表、上传/下载与 SHA-256、目录管理、队列折叠/展开、MCP 页 14 工具、帮助页、主题切换、窄窗响应式与 4 张截图输出。
- Linux x86_64（GTK2 + Xvfb 1440×900）：`out/zft_studio --smoke --auto --theme=light|dark` 均为 `SMOKE_OK pass=49 fail=0`。LCL 在 Linux 按字体度量整体缩放约 4%，因此 `flux_header` 检查采用 64–72 px 与 76–82 px 结构区间（Windows 为精确 64/76 px），窄窗检查以日志卡隐藏且 `ClientWidth < 1240` 判定。
- 截图（`docs/screenshots/` 共 23 张：6 张 Web 控制台 + 17 张桌面端）：
  - Windows：`zft_studio_light.png`、`zft_studio_dark.png`、`zft_studio_login_light.png`、`zft_studio_login_dark.png`、`zft_studio_mcp_light.png`、`zft_studio_mcp_dark.png`、`zft_studio_narrow_light.png`、`zft_studio_narrow_dark.png`、`zft_server_gui.png`。
  - Linux：`zft_studio_linux_light.png`、`zft_studio_linux_dark.png`、`zft_studio_linux_login_light.png`、`zft_studio_linux_login_dark.png`、`zft_studio_linux_mcp_light.png`、`zft_studio_linux_mcp_dark.png`、`zft_studio_linux_narrow_light.png`、`zft_studio_linux_narrow_dark.png`。
- 目检：Windows 与 Linux 的浅色/深色主窗、登录、MCP、窄窗截图均为 Flux Workbench 卡片化布局（图标轨 + 顶栏 + 双卡片文件区 + 队列/日志卡片）；无 ListBox，无深色白块；窄窗下日志卡自动隐藏、双栏不重叠；活动日志自动换行不裁切；截图只抓程序窗体客户区，演示本地路径清洗为相对路径，无盘符绝对路径、无机器名、无鼠标指针与其他窗口。
- 应用图标：`assets/zft.ico` 为多尺寸 BMP ICO，Windows 通过 `zft_studio.rc` + `windres` 生成的 `.res` 内嵌进 exe；Linux 桌面入口使用 `assets/zft_icon_256.png`，macOS 打包脚本使用 `assets/zft.icns`。

## 6. 安装程序测试（5.1.0）

- Windows x64（Inno Setup 6，`installers/windows/zFileTunnel-LF.iss` + `scripts/build_windows_installer.ps1`）：
  - 产物：`zFileTunnel-LF_v5.1.0_windows-x64-setup.exe`（8,062,995 字节，SHA-256 `3874cb96f16efa2e46d3989904a582cfdfbd9517e3bdee998c243e1176a49e42`）与 `zFileTunnel-LF_v5.1.0_windows-x64-portable.zip`（9,836,324 字节，SHA-256 `b79534e987f693aeb994152f6c33ec60d7f56515ec8632726c29c4ad5f69d4c6`），校验和见 `installers/dist/SHA256SUMS-windows-v5.1.0.txt`。
  - `setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-` 静默安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`，退出码 0；校验 18 项关键文件全部存在：`bin/` 下 6 个可执行文件（`zft_studio.exe`、`zft_server_gui.exe`、`zft_server.exe`、`zft_cli.exe`、`zft_mcp.exe`、`zft_selftest.exe`）+ **`z_ipc_64.dll`**、`web/index.html`、`docs/UI_DESIGN.md`、`assets/zft.ico`、`assets/icons/ui/projects_d.png`、`agent-kb/`（README/TOOLS/mcp-config）、`deps-manifest.json`、`build-info.json`、`README.md`、`llms.txt`；安装副本含 72 张 UI 图标与全部 `docs/screenshots/` 截图。
  - 开始菜单 5 个快捷方式：`zFileTunnel Studio`、`zFileTunnel 服务端控制台`、`README`、`Agent KB (Z-AgentHub)`、`Uninstall zFileTunnel-LF` 等；桌面创建 `zFileTunnel Studio.lnk` 与 `zFileTunnel 服务端控制台.lnk`；HKCU 卸载项显示 `zFileTunnel-LF 加密文件隧道 5.1.0`。
  - 已安装副本实测：`bin\zft_selftest.exe` → `RESULT pass=63 fail=0`；`bin\zft_studio.exe --smoke --auto --theme=light` → `SMOKE_OK pass=49 fail=0`；`bin\zft_server_gui.exe --auto --shot=<png>` 正常启动子进程、输出中文日志、生成截图并退出。
  - 执行 `unins000.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` 退出码 0；等待异步清理后安装目录、开始菜单目录、桌面快捷方式与注册表项全部消失。
- Linux x86_64：
  - 产物：`zFileTunnel-LF_v5.1.0_linux-x86_64.tar.gz`（约 29 MB，SHA-256 `e757c4541c7f6bea9b28225c0fbff6a4f83a82d70cb453c9be6baf3aff1a2018`，见 `installers/dist/SHA256SUMS-linux-v5.1.0.txt`）；由 `installers/linux/build_linux_package.sh` 从 5 个 Linux 可执行文件（`zft_studio`、`zft_server`、`zft_cli`、`zft_mcp`、`zft_selftest`）一键生成。`zft_server_gui` 为 Windows 图形服务端；Linux 使用 `zft_studio` + `zft_server`（无参一键分享同样可用）。
  - 本轮在 Linux 构建树实测：控制台 4 程序与 LCL GTK2 版 `zft_studio` 全部编译通过；`zft_selftest` 63/0、`web_smoke.py` 33/0、`zft_studio --smoke --auto --theme=light|dark` 均 49/0 并刷新 8 张 Linux 截图。`installers/linux/install.sh` 的隔离 `HOME` 安装/卸载链路本轮未重跑（脚本仅版本号更新为 5.1.0，沿用 v5.0 已验证逻辑）。
- 依赖清单：`installers/deps-manifest.json` 记录三平台内置组件、系统要求与外部运行时（Windows/Linux 零外部运行时，Linux GUI 需系统 GTK2 库；macOS 为 L3 源码构建，需 FPC/Lazarus）。

## 7. 构建与工程门禁

- Windows：`scripts\build_windows_installer.ps1` 按 `Binary/`（或 `%TEMP%\zft_build`）的 6 exe + `z_ipc_64.dll` 暂存并调用 Inno Setup 6 编译器（`ISCC.exe`）生成安装器；`build.ps1` 一键编译 4 个控制台 demo + `lazbuild` 编译 `zft_studio`、`zft_server_gui`（6/6 成功），复制全部 6 个 exe 到 `Binary/`。
- Linux：控制台 4 个程序与 LCL GTK2 版 `zft_studio` 使用 FPC 3.2.2 分别编译到独立单元目录全部通过；`zft_studio` 需将 `fpcres`/`ppcx64` 所在目录加入 `PATH`；`installers/linux/*.sh` 与 `installers/macos/build_and_install.sh` 统一 LF 行尾。
- `scripts/embed_web.py`：Web 前端版本更新后重新生成 `source/Z.FileTunnel.WebAssets.pas`。
- `scripts/build_windows_installer.ps1`、`installers/linux/build_linux_package.sh`：5.1.0 三份分发产物与校验和已生成并完成安装/卸载或构建树实测。
- 仓库门禁：`scripts/verify-selfcontained.ps1`、`audit_repo.py`、`check-md-layout.ps1`、`check-submit-privacy.ps1` 与 `git diff --check` 结果见本轮 WorkLog；公开内容不含机器名、盘符绝对路径、内网地址或令牌。

## 8. 未验证与风险边界

- **macOS**：无真机与交叉编译工具链，仅完成源码级跨平台适配（POSIX 路径、`DARWIN` 字体回退、Unix 截图分支）、`.icns` 生成与 `installers/macos/build_and_install.sh` 脚本，未在 Mac 上编译/运行，不宣称已验证，也不提供 Mach-O 安装包；状态为 L3 源码级支持。
- **Delphi**：源码保持 Delphi 兼容写法，但未用 Delphi 编译器实测。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准向量与自身回环，未与 OpenSSL/.NET 做互操作测试。
- **Web 与 MCP 传输安全**：Web 控制台与 MCP HTTP 默认明文 HTTP（Web 登录为挑战-响应，文件分块为 HTTP body 明文；MCP HTTP 未设 `--token` 时无鉴权）；仅建议绑定内网或回环，公网部署必须置于 HTTPS 反向代理并启用强令牌。
- **并发与规模**：服务端业务以单一临界区串行处理，未做多客户端并发压测；GB 级文件、断网重连与 `ipc:` 本地端点未验证。
- **图形界面交互**：`--smoke` 自动流程覆盖了登录、双栏列表、上传/下载、目录管理、队列、日志、MCP 页、主题与窄窗布局，但未逐一模拟人工鼠标双击、拖拽与系统剪贴板粘贴等全部手势。
- **Linux 包安装脚本**：v5.1.0 Linux `install.sh` 安装/卸载未重跑，仅确认 tar 包构建与构建树运行；`zft_server_gui` 仅提供 Windows 版本。
- **非 ASCII 服务口令跨平台**：认证密钥派生直接使用口令原生字节，建议跨平台部署使用 ASCII 强口令（至少 16 位）。