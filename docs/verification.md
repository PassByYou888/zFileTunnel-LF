# 验证记录与边界（v5.2.2）

本轮（5.2.2）在 Windows x64 工作站与 Linux x86_64 云主机完成实测，编译器为 Lazarus/FPC 3.2.2；Linux 图形界面运行在 Xvfb 虚拟显示 + GTK2 后端。以下数字均来自本轮真实运行输出；未实测的平台与能力单独列在“未验证与风险边界”。

本轮 5.2.2 的核心整改（在 5.2.0 全端 Flux Workbench 重设计与 5.2.1 登录修复基础上）：

- **修复控制台 Web 弹窗按钮异常（P0）**：`web/app.js` 的 `openModal` 对没有 `onClick` 的页脚按钮仍调用 `await b.onClick()`，点击下载客户端弹窗「关闭」、关于弹窗「知道了」、文件详情弹窗「关闭」时弹出 `b.onClick is not a function` 错误 toast 且弹窗不关闭。修复为无回调按钮默认关闭弹窗，并保留显式回调与异常 toast。重新运行 `scripts/embed_web.py` 生成 `source/Z.FileTunnel.WebAssets.pas`。
- **真实浏览器模拟点击回归**：新增 `scripts/web_ui_click_smoke.py`（Playwright + Edge），对真实运行的 Windows `zft_server.exe` 5.2.2 执行登录页密码显示切换与下载客户端弹窗关闭、错误口令内联提示、正确登录、主题切换、关于/客户端弹窗关闭（含 X 与 Esc）、新建文件夹取消/空名校验/回车创建、进入文件夹与面包屑返回、重命名取消/保存、上传、文件详情 SHA-256/复制/关闭、搜索筛选、刷新、真实下载并校验字节、删除取消/确认、传输队列折叠、退出登录；48 项断言全部通过，无 pageerror、无错误 toast、无多余原生 dialog。
- **图形服务端真实点击实测**：在 Windows 桌面用 `gcu` 真实点击 `zft_server_gui.exe` 5.2.2：短口令 `abc` 点击「启动服务」弹出「访问口令至少需要 4 个字符。」警告，点击「OK」后正常关闭；填写有效共享夹/口令/端口并点击「启动服务」，日志出现服务就绪且 `http://127.0.0.1:19898/` 返回 200；点击「复制信息」后剪贴板得到包含服务地址、Web 地址与口令的连接摘要；点击「停止」后日志出现「服务已停止。」；点击「随机生成」口令更新；关闭窗口正常退出。
- **全系统回归**：Windows/Linux `zft_selftest` 63/0、`web_smoke.py` 33/0、`web_ui_click_smoke.py` 48/0（Windows）、`mcp_smoke.py` 50/0、Windows/Linux `zft_studio --smoke` 浅/深色 58/0；桌面客户端真实登录、外部服务端联动与安装包安装卸载均验证通过。
- **版本与发布链**：客户端/服务端/CLI/MCP/图形服务端/Web 统一 5.2.2；Windows 独立安装器（Inno Setup 6）与便携 zip、Linux 安装 tar.gz、双平台截图刷新、安装脚本版本同步。

5.2.1 登录交互修复（继续保留）：

- **修复 `zft_studio` 登录失败的真实缺陷**：5.2.0 登录窗默认把焦点放在「服务器地址」并全选 `127.0.0.1:9897`，用户打开服务端后直接输入/粘贴随机口令会覆盖服务器地址，随后连接超时或失败；5.2.1 登录窗默认聚焦「口令」框，保留地址与用户名。
- **连接信息一键粘贴**：在登录窗的地址框或口令框粘贴服务端控制台「复制信息」的多行摘要（含 `服务地址：… 口令：…`）时，自动解析服务地址与口令并填好，不再把整段摘要当口令。
- **地址校验与中文错误提示**：自动把没有端口的 `127.0.0.1` 规范化为 `127.0.0.1:9897`；识别 `http://…:9898` Web 控制台地址、误填口令到地址框、粘贴整段摘要等常见误操作并立即给出中文修正提示；口令错误、服务端未启动/不可达时显示明确中文说明，连接中显示「正在连接 …」并临时禁用按钮。
- **回归测试与真实服务端实测**：`zft_studio --smoke` 新增登录焦点、连接信息粘贴、端口规范化、错误口令提示、登录对话框成功路径等断言（Windows/Linux 浅/深色均 `SMOKE_OK pass=58 fail=0`）；真实外部 `zft_server.exe`（`127.0.0.1:9897` + Web 9898）实测登录成功，同时 Web 控制台可正常登录。

5.2.0 界面重设计基础（继续保留）：

- **全端浅色 Flux Workbench 整体重设计**：`zft_studio`、`zft_server_gui` 与 Web 控制台统一为 Z-Studio 2.15 靛紫浅色体系（`#F2F5FB` 画布 + 白卡 + `#4F46E5 → #7C3AED` 渐变强调），启动恒浅色（深色仅会话内临时切换）；新增 `TZToggleSwitch` 胶囊开关、`TZCardPanel.Gradient`、渐变主按钮/导航瓦片/弹窗头、60 px 文件列表行高、38 px 图标瓦片与圆角选中条；图形服务端重排为 1120×820（圆角输入壳、开关与状态详情不再裁切）；登录窗 480×590 重写（站点菜单按钮、圆角输入壳、紫色开关）。
- **Lazarus 字体失真修复**：Windows GDI+ 文本渲染由 `TextRenderingHintClearTypeGridFit` 改为 `TextRenderingHintAntiAliasGridFit`，消除离屏 DIB 上的 ClearType 彩色边缘/发虚；界面字体统一 Microsoft YaHei UI（日志不再用等宽字体显示中文），MCP 配置块保留等宽；日志/路径脱敏清洗（`demo\`、`~`、`<应用目录>`、`~\zFileTunnelShare`），截图不暴露盘符、用户目录或安装目录绝对路径；登录截图清理密码框选中高亮（含 GTK2）。
- **Web 控制台统一**：`web/app.css`/`app.js`/`index.html` 全量替换旧青绿配色为靛紫浅色系统，`initTheme()` 固定浅色，圆角 18/12、蓝灰阴影、76 px 半透明顶栏；重新生成内嵌 `source/Z.FileTunnel.WebAssets.pas`。
- 延续 5.1.0 已修复项：`zft_server.exe` 中文控制台不再乱码、无参双击进入一键本地分享不闪退；`zft_server_gui.exe` 图形服务端；14 个 MCP 工具。

## 1. 自动自测 `zft_selftest`

- Windows x64：`Binary\zft_selftest.exe` 与安装包内已安装副本均为 `RESULT pass=63 fail=0`。
- Linux x86_64：`out/zft_selftest` 与 Linux 安装包隔离安装后的 `~/.local/bin/zft_selftest` 均为 `RESULT pass=63 fail=0`。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256、AES-256（FIPS-197 向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表、分块上传/下载、断点续传上传与下载、哈希校验、只读模式、登出后失效，以及 LingoFuse loopback 全链路。

## 2. Web 控制台接口与界面测试

- 接口测试 `scripts/web_smoke.py`（真实 Windows/Linux `zft_server` 5.2.2，文件隧道端口与 Web 端口分离、口令认证）：Windows 与 Linux 均 `RESULT pass=33 fail=0`，其中 `/api/meta` 版本断言已同步 5.2.2。
- 覆盖项：登录页/静态资源、安全响应头、未登录 401、挑战获取、HMAC 登录、`HttpOnly`/`SameSite=Strict` Cookie、缺少 `X-ZFT-Web` 头的写请求拒绝、目录创建、分块上传与提交、中文与空格文件名、哈希校验、重命名、分块下载并校验字节、删除文件与目录、路径穿越拒绝、客户端包下载与穿越拒绝、登出失效。
- 实机界面截图：启动真实 `zft_server.exe`（独立演示共享根目录，客户端目录放 v5.2.2 Windows setup/portable/Linux tar 包），用 Playwright + Edge headless 在 1440×920 依次截取 `web_login_light.png`、`web_login_dark.png`、`web_console_light.png`、`web_console_dark.png`、`web_newfolder_light.png`、`web_clients_light.png`；目检页面为浅色靛紫统一风格，登录/主界面/新建文件夹弹窗/下载客户端弹窗无白块、无溢出，客户端弹窗列出 3 个 v5.2.2 包。
- 真实浏览器点击回归 `scripts/web_ui_click_smoke.py`：Windows `zft_server.exe` 5.2.2 + Playwright + Edge headless 实测 `WEB_UI_CLICK_SMOKE_OK pass=48 fail=0`；覆盖登录页与主界面全部弹窗、文件夹/重命名/上传/详情/下载/删除/退出等真实点击链路，`pageerror=0`、错误 toast=0、意外原生对话框=0；同时保留 V5.2.1 复现脚本现场输出 `toast text: b.onClick is not a function` 作为修复前对照。

## 3. MCP 与 Z-AgentHub 端到端

- `scripts/mcp_smoke.py`：Windows x64 与 Linux x86_64 均为 `MCP_SMOKE_OK pass=50 fail=0`。覆盖 `GET /health`、无令牌 401、`initialize` 协商、通知无响应、`tools/list` 14 个工具、未知方法 `-32601`、未知工具 `-32602`、全部工具真实调用、中文路径 180 KB 往返、`overwrite=false` 拒绝、`local-root` 逃逸拒绝、递归删除、只读实例读写拦截、stdio 初始化/工具调用/UTF-8 上传/EOF 退出码与 stderr 诊断；健康检查版本断言同步 5.2.2。
- `scripts/test_agenthub_e2e.py`：脚本内版本期望同步为 5.2.2，本轮未重跑（上一版曾实测 `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`）；MCP 协议与 14 工具已由 `mcp_smoke.py` 50 项覆盖。
- 智能体知识包 `agent-kb/`：包含 `README.md`、`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、`mcp-config.z-agenthub.json` 与 playbooks；Windows 与 Linux 安装包均携带。

## 4. 服务端开箱体验与 `zft_server_gui`

- `zft_server.exe --version` 输出 `5.2.2`；`--help` 输出完整中文参数说明；Windows 控制台 UTF-8 输出正常，无 `????` 乱码，无参双击进入“一键本地分享”，出错自动停留。
- `zft_server_gui.exe --auto --shot=<png>` 实测（1120×820 全新 LFM 布局，`-B`/`--build-all` 重新嵌入资源）：自动拉起子进程 `zft_server.exe`，状态卡显示“服务运行中”，四行详情（服务地址、Web 控制台、共享文件夹、局域网提示）完整不裁切；`TZToggleSwitch`（只读共享 / 启动后自动打开 Web 控制台）文案与开关完整；日志区为 YaHei 字体、路径已清洗为 `~\zFileTunnelShare` 与 `<安装目录>\clients`，未出现裁切。
- 图形服务端截图：`docs/screenshots/zft_server_gui.png`（单窗体客户区 1120×820）。
- 图形服务端真实点击（Windows 主机）：用桌面自动化按真实坐标/控件点击「启动服务」「复制信息」「停止」「随机生成」「关闭」及短口令警告弹窗「OK」，结果与上节一致；复制到剪贴板的摘要包含服务地址、Web 控制台地址、共享文件夹与口令，停止后按钮状态恢复。

## 5. 桌面图形界面 `zft_studio`（5.2.0 整体重设计，5.2.1 登录修复，5.2.2 延续并刷新截图）

- 界面基线：76 px 图标导航轨（`TZRailButton`，渐变品牌瓦片/激活瓦片、文件/MCP/帮助/服务端/主题入口）、64 px 顶部命令栏、双 `TZCardPanel` 圆角 16 文件卡（`TFTFileList` 60 px 行高/38 px 表头、38×38 图标瓦片、14.8 px 粗体名称、圆角选中条）、可折叠传输队列（48 px 行高）、YaHei 活动日志卡、28 px 底部状态条、MCP 14 工具卡片页、帮助页、72 张 Suite UI 图标；Windows 走 GDI+ `AntiAliasGridFit` 双缓冲渲染，Linux/macOS 走 `ZFTStudioSurface` 的 LCL Canvas 回退。
- 登录窗：独立 `TFormZFLogin`（480×590），`TZDialogHeader` 高 102 + 靛紫渐变图标瓦片 + 徽标 `ZFT 5.2.2` + 圆角 `CardBody`；`BtnSites` 站点菜单按钮替代原生 `TComboBox`，三个输入框包在圆角输入壳内，`TZToggleSwitch` 替代原生复选框；截图中密码框已无选中蓝底/黑底高亮。5.2.1 起启动后焦点默认在「口令」框（地址与用户名保持已填值），地址栏或口令栏粘贴服务端控制台「复制信息」摘要可自动解析地址与口令；`--smoke` 新增 `login_focus_password`、`login_paste_summary_host/password`、`login_password_not_in_host`、`login_web_url_hint`、`login_default_port_normalized`、`login_wrong_password_message`、`login_dialog_success` 等断言并通过。
- 主题：启动恒浅色（`FThemeMode := tmLight`，忽略持久化的深色主题），深色仅在会话内由主题按钮/菜单切换；Windows 与 Linux 的浅/深色 smoke 均通过。
- 响应式：默认 1360×860，最小 1120×720；窄窗（<1240）自动隐藏日志卡、缩短顶部连接详情并保证双栏不重叠；MCP 页工具卡区显示 3 整行工具卡不裁切。
- Windows x64：`Binary\zft_studio.exe --smoke --theme=light|dark` 均为 `SMOKE_OK pass=58 fail=0`；安装副本同样为 `SMOKE_OK pass=58 fail=0`。覆盖 Flux 结构检查（`TopBar` 64 / `PnlRail` 76 / `TZRailButton` / `flux_card_toolbar` / `flux_card_local` / `flux_flat_buttons` / `flux_widget_lists` / `flux_ui_icon_set`）、登录校验与重连、连接、本地/远端列表、上传/下载与 SHA-256、目录管理、队列折叠/展开、MCP 页 14 工具、帮助页、主题切换、窄窗响应式、日志路径清洗与截图输出。
- Linux x86_64（GTK2 + Xvfb 1440×920）：`out/zft_studio --smoke --theme=light|dark` 均为 `SMOKE_OK pass=58 fail=0`，8 张 Linux 截图已刷新（登录框密码选中高亮已修复）；LCL 在 Linux 按字体度量整体缩放约 4%，结构检查采用 64–72 px 与 76–82 px 区间，窄窗以日志卡隐藏且 `ClientWidth < 1240` 判定。
- 截图（`docs/screenshots/` 共 23 张：17 张桌面端 + 6 张 Web）：
  - Windows：`zft_studio_light.png`、`zft_studio_dark.png`、`zft_studio_login_light.png`、`zft_studio_login_dark.png`、`zft_studio_mcp_light.png`、`zft_studio_mcp_dark.png`、`zft_studio_narrow_light.png`、`zft_studio_narrow_dark.png`、`zft_server_gui.png`。
  - Linux：`zft_studio_linux_light.png`、`zft_studio_linux_dark.png`、`zft_studio_linux_login_light.png`、`zft_studio_linux_login_dark.png`、`zft_studio_linux_mcp_light.png`、`zft_studio_linux_mcp_dark.png`、`zft_studio_linux_narrow_light.png`、`zft_studio_linux_narrow_dark.png`。
  - Web：`web_login_light.png`、`web_login_dark.png`、`web_console_light.png`、`web_console_dark.png`、`web_newfolder_light.png`、`web_clients_light.png`。
- 目检：Windows 与 Linux 的浅色/深色主窗、登录、MCP、窄窗与图形服务端截图均为浅色靛紫 Flux Workbench 卡片化布局（或会话内深色变体）；无 ListBox、无旧青绿残留、无深色白块、无控件/文本裁切；活动日志自动换行；截图只抓程序窗体客户区，无盘符绝对路径、无机器名、无鼠标指针与其他窗口。
- 应用图标：`assets/zft.ico` 为多尺寸 BMP ICO，Windows 通过 `zft_studio.rc` + `windres` 生成的 `.res` 内嵌进 exe；Linux 桌面入口使用 `assets/zft_icon_256.png`，macOS 打包脚本使用 `assets/zft.icns`。

## 6. 安装程序测试（5.2.2）

- Windows x64（Inno Setup 6，`installers/windows/zFileTunnel-LF.iss` + `scripts/build_windows_installer.ps1`）：
  - 产物：`installers/dist/zFileTunnel-LF_v5.2.2_windows-x64-setup.exe`、`zFileTunnel-LF_v5.2.2_windows-x64-portable.zip` 与 `SHA256SUMS-windows-v5.2.2.txt`（完整 SHA-256 以校验和文件为准）。
  - `setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-` 静默安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`，退出码 0；校验关键文件存在：`bin/` 下 6 个可执行文件（`zft_studio.exe`、`zft_server_gui.exe`、`zft_server.exe`、`zft_cli.exe`、`zft_mcp.exe`、`zft_selftest.exe`）+ `z_ipc_64.dll`、`web/index.html`、`docs/UI_DESIGN.md`、`docs/screenshots/`（23 张 5.2.2 截图，含 `web_newfolder_light.png`）、`assets/zft.ico`、`assets/icons/ui/projects_d.png`、`agent-kb/`（README/TOOLS/mcp-config）、`deps-manifest.json`、`build-info.json`（version 5.2.2）、`README.md`、`llms.txt`。
  - 开始菜单/桌面快捷方式包含「zFileTunnel Studio」「zFileTunnel 服务端控制台」；HKCU 卸载项显示 `zFileTunnel-LF 加密文件隧道 5.2.2`。
  - 已安装副本实测：`bin\zft_selftest.exe` → `RESULT pass=63 fail=0`；`bin\zft_studio.exe --smoke --auto --theme=light` → `SMOKE_OK pass=58 fail=0`；`bin\zft_server_gui.exe --auto --shot=<png>` 正常启动子进程、输出中文日志、生成截图并退出。
  - 执行 `unins000.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` 退出码 0，等待异步清理后安装目录、开始菜单目录、桌面快捷方式与注册表项全部消失。
- Linux x86_64：
  - 产物：`installers/dist/zFileTunnel-LF_v5.2.2_linux-x86_64.tar.gz` 与 `SHA256SUMS-linux-v5.2.2.txt`（约 29 MB）；由 `installers/linux/build_linux_package.sh` 从 5 个 Linux 可执行文件（`zft_studio`、`zft_server`、`zft_cli`、`zft_mcp`、`zft_selftest`）一键生成。`zft_server_gui` 为 Windows 图形服务端；Linux 使用 `zft_studio` + `zft_server`（无参一键分享同样可用）。
  - 本轮在 Linux 构建树实测：控制台 4 程序与 LCL GTK2 版 `zft_studio` 全部编译通过；`zft_selftest` 63/0、`zft_studio --smoke --auto --theme=light|dark` 均 58/0 并刷新 8 张 Linux 截图；`scripts/web_smoke.py` 33/0、`scripts/mcp_smoke.py` 50/0。
  - Linux 安装包隔离 `HOME` 实测：解压后 `./install.sh` 安装至 `~/.local/opt/zFileTunnel-LF`，生成 `~/.local/bin` 符号链接与桌面入口；已安装 `zft_selftest` 63/0；`uninstall.sh` 先自复制到临时目录再执行清理（修复运行时脚本位于待删目录导致安装目录残留空文件夹的问题），实测安装目录、`~/.local/bin` 链接与桌面入口全部移除。
- 依赖清单：`installers/deps-manifest.json` 记录三平台内置组件、系统要求与外部运行时（Windows/Linux 零外部运行时，Linux GUI 需系统 GTK2 库；macOS 为 L3 源码构建，需 FPC/Lazarus）。

## 7. 构建与工程门禁

- Windows：`build.ps1 -Clean` 一键编译 4 个控制台 demo（`zft_server`、`zft_cli`、`zft_selftest`、`zft_mcp`）+ `lazbuild --build-all` 编译 `zft_studio`、`zft_server_gui`（6/6 成功）；`scripts\build_windows_installer.ps1 -Version 5.2.2` 按 `Binary/` 暂存并调用 Inno Setup 6 生成安装器/便携包/校验和。
- Linux：控制台 4 个程序与 LCL GTK2 版 `zft_studio` 使用 FPC 3.2.2 分别编译到独立单元目录全部通过；`installers/linux/*.sh` 与 `installers/macos/build_and_install.sh` 统一 LF 行尾并同步 5.2.2。
- `scripts/embed_web.py`：Web 前端版本更新后重新生成 `source/Z.FileTunnel.WebAssets.pas`（v5.2.2）。
- 仓库门禁：`scripts/verify-selfcontained.ps1` 通过；`git diff --check` 无空白错误；公开内容不含机器名、盘符绝对路径、内网地址或令牌。

## 8. 未验证与风险边界

- **macOS**：无真机与交叉编译工具链，仅完成源码级跨平台适配（POSIX 路径、`DARWIN` 字体回退、Unix 截图分支）、`.icns` 生成与 `installers/macos/build_and_install.sh` 脚本，未在 Mac 上编译/运行，不宣称已验证，也不提供 Mach-O 安装包；状态为 L3 源码级支持。
- **Delphi**：源码保持 Delphi 兼容写法，但未用 Delphi 编译器实测。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准向量与自身回环，未与 OpenSSL/.NET 做互操作测试。
- **Web 与 MCP 传输安全**：Web 控制台与 MCP HTTP 默认明文 HTTP（Web 登录为挑战-响应，文件分块为 HTTP body 明文；MCP HTTP 未设 `--token` 时无鉴权）；仅建议绑定内网或回环，公网部署必须置于 HTTPS 反向代理并启用强令牌。
- **并发与规模**：服务端业务以单一临界区串行处理，未做多客户端并发压测；GB 级文件、断网重连与 `ipc:` 本地端点未验证。
- **图形界面交互**：`--smoke` 自动流程覆盖了登录、双栏列表、上传/下载、目录管理、队列、日志、MCP 页、主题与窄窗布局，但未逐一模拟人工鼠标双击、拖拽与系统剪贴板粘贴等全部手势。
- **Linux 图形界面**：`zft_server_gui` 仅提供 Windows 版本；Linux 上 `zft_studio` 在 Xvfb + GTK2 实测，未在真实桌面环境做多 DPI/输入法长测。
- **非 ASCII 服务口令跨平台**：认证密钥派生直接使用口令原生字节，建议跨平台部署使用 ASCII 强口令（至少 16 位）。

## 9. 5.2.3 真机 UI 验收记录（2026-12-29）

本轮按知识库《UI 程序必须真实使用测试与完美主义验收》主线，对全部界面入口做真实启动、真实键鼠操作、逐窗截图目检与缺陷即修即回归：

- **桌面 Studio（zft_studio，真实键鼠 + Windows UI Automation 点击/输入）**
  - 登录窗（浅/深色）逐项输入口令、错误口令提示、粘贴连接摘要、连接成功进入主窗。
  - 默认浅色主窗；深色切换为会话内切换，单次点击不再双触发（修复 `TZFlatButton/TZRailButton` MouseUp 重复 Click）。
  - 本地/远端双栏：目录进入、返回上级、刷新、上传中文文件名 `中文小文件.txt`（UTF-8 路径令牌 + `u8hex:` AAD，修复 `bad_tag`）与二进制 `图片/界面预览.png`，落盘大小与 SHA-256 与本地一致；下载远端文件到本地并校验。
  - 新建/重命名/删除：5 处原生 `InputBox/MessageDlg` 全部替换为 `zftstudio.modal.lfm/.pas` 统一 Flux Workbench 模态框；实测空名校验红字、Enter 确认、Esc 取消、「取消/创建」「取消/保存」「取消/删除」按钮、危险按钮配色与中文输入法输入。
  - 帮助页 / MCP 页：修复 `TFTCardBoard.Relayout` 在 GDI+ 表面创建前调用 `MeasureWrapped` 导致卡片按单行估高的裁剪缺陷；帮助页全部卡片文本完整，MCP 页 14 工具卡片首屏完整显示 3 行且可滚动；「复制配置」「刷新状态」按钮真实点击反馈正常。
  - 「服务端」导航按钮：点击启动 `zft_server_gui.exe` 并前置；再次点击复用已有窗口，不再生成隐藏重复实例。
  - 补全帮助页列出的快捷键：F1 帮助、F5 刷新、Ctrl+N 连接、Ctrl+Shift+N 新建文件夹、Ctrl+Shift+U 上传、Ctrl+J 队列、Ctrl+Q 退出（与原有 Delete/F2/Ctrl+C/V/A 并存），实测 F1/Ctrl+J 生效。
  - 主窗关闭再开默认恢复浅色；最大化/还原布局正常。已知边界：Windows 系统原生右键菜单属于弹出窗口，自动化抓图不包含菜单表面，未纳入截图归档。
- **图形服务端（zft_server_gui，真实键鼠）**
  - 默认浅色界面；共享文件夹选择打开中文目录选择框并定位当前共享目录；「随机生成」口令、只读/自动打开 Web 开关、端口输入可用。
  - 设置共享目录后点击「启动服务」→ 状态变为运行中、输入框锁定、日志输出服务地址/口令/Web 地址；实测 `http://127.0.0.1:19998/` 返回 200、`/api/meta` 返回版本 5.2.3；点击「复制信息」写入剪贴板并可被 Studio/客户端解析；点击「停止」后状态复位并重新可编辑。
  - 深色主题下修复运行日志控件原生白滚动条贯穿深色卡片的问题（深色隐藏原生滚动条，滚轮/键盘仍可滚动）；恢复浅色后关闭。
- **控制台服务端（zft_server）**：`--help` 中文帮助完整无乱码、无闪退；带参运行与无参「一键本地分享」逻辑沿用 5.2.2 的 UTF-8 控制台修复，本轮继续用其承载 Web 实测（9897/9898）。
- **Web 控制台（内置浏览器 `browserId=bib` 真实操作，1366 视口缩放到内置 793×800）**：登录页/错误口令内联提示/登录成功/双栏控制台/传输面板/下载客户端弹窗/新建文件夹弹窗/深浅色切换；本轮修复并回归：新建文件夹空名提交出现内联红字且不关闭弹窗；移动端汉堡菜单打开后关闭按钮/遮罩/Escape 均能复位侧栏并同步 `aria-expanded`；`node --check web/app.js` 通过，`scripts/embed_web.py` 重生成 `Z.FileTunnel.WebAssets.pas`。
- **安装器/卸载器**：见下一节 5.2.3 安装包构建与安装/卸载实测记录。
### 5.2.3 构建、自动化与安装器实测补充

- `build.ps1 -Clean`（输出到临时构建目录）：6/6 可执行文件成功（zft_server / zft_cli / zft_selftest / zft_mcp / zft_studio / zft_server_gui），`assets/` 179 个图标资源自动随包复制。
- `zft_selftest.exe`：`RESULT pass=63 fail=0`。
- `zft_studio --smoke --auto --theme=light` 与 `--theme=dark`：均 `SMOKE_OK pass=57 fail=0`，并重新生成 `docs/screenshots/` 中 Windows Studio 浅/深色主窗、登录、MCP、窄窗 8 张截图；`zft_server_gui --auto --shot` 重新生成 `zft_server_gui.png`。
- `scripts/web_smoke.py` 对 5.2.3 服务端实测：`RESULT pass=35 fail=0`。
- Windows 安装包构建：`zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`（7.6 MB，SHA-256 `7842998fcc5cfb519252ba8503c40095767d3505f444b5ebebbe435b78c6dcc7`）、portable zip 与 `SHA256SUMS-windows-v5.2.3.txt` 生成成功。
- 安装向导 UI 实测：语言选择（简体中文）→ 目标位置（可自定义目录）→ 附加任务（桌面快捷方式）→ 准备安装摘要 → 安装完成页；发现并修复完成页第一个勾选项显示 `#MyAppDisplayName` 占位符的缺陷，重打包后确认显示「启动 zFileTunnel Studio（加密文件传输客户端）」与「打开 zFileTunnel 服务端控制台（推荐）」。安装副本 `bin/zft_selftest.exe` 实测 `pass=63 fail=0`，`build-info.json` version 为 `5.2.3`。
- 卸载向导 UI 实测：中文确认框「您确认要完全移除 zFileTunnel-LF 及其所有组件吗？」→「是(Y)」→ 完成提示；若安装后的 Studio 仍在运行，Windows 会保留被占用的文件并提示可手动删除（应用关闭后安装目录可清理）；静默卸载脚本亦正常工作。