# 验证记录与边界（v4.0.0）

本轮（4.0.0）在 Windows x64 工作站与 Linux x86_64 云主机完成实测，编译器为 Lazarus/FPC 3.2.2；Linux 图形界面运行在 Xvfb 虚拟显示 + GTK2 后端。以下数字均来自真实运行输出；未实测的平台与能力单独列在“未验证与风险边界”。

## 1. 自动自测 `zft_selftest`

- Windows x64：`Binary\zft_selftest.exe` 与安装包内已安装副本均为 `RESULT pass=63 fail=0`。
- Linux x86_64：`out/zft_selftest` 与 Linux 安装包已安装副本均为 `RESULT pass=63 fail=0`。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256、AES-256（FIPS-197 向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表、分块上传/下载、断点续传上传与下载、哈希校验、只读模式、登出后失效，以及 LingoFuse loopback 全链路。

## 2. Web 控制台接口测试 `scripts/web_smoke.py`

- 测试方式：启动真实 `zft_server`（文件隧道端口与 Web 端口分离、口令文件认证、分块 64K、`--client-dir` 提供客户端包），用纯 Python 标准库模拟浏览器完成挑战登录、Cookie 会话与分块传输。
- Windows x64：`RESULT pass=35 fail=0`（真实 `Binary/zft_server.exe`）。
- Linux x86_64：`RESULT pass=35 fail=0`（真实 `out/zft_server`）。
- 覆盖项：登录页/静态资源、安全响应头、未登录 401、挑战获取、HMAC 登录、`HttpOnly`/`SameSite=Strict` Cookie、缺少 `X-ZFT-Web` 头的写请求拒绝、目录创建、分块上传与提交、中文与空格文件名、哈希校验、重命名、分块下载并校验字节、删除文件与目录、路径穿越拒绝、客户端包下载与穿越拒绝、登出失效。

## 3. MCP 与 Z-AgentHub 端到端

- `scripts/mcp_smoke.py`：Windows x64 与 Linux x86_64 均为 `MCP_SMOKE_OK pass=50 fail=0`。覆盖 `GET /health`、无令牌 401、`initialize` 协商、通知无响应、`tools/list` 14 个工具、未知方法 `-32601`、未知工具 `-32602`、全部工具真实调用（`zft_ping`、`zft_list`、`zft_stat`、`zft_hash`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload`、`zft_upload_tree`、`zft_download`、`zft_download_tree`、`zft_read_text`、`zft_write_text`、`zft_search`）、中文路径 180 KB 往返、`overwrite=false` 拒绝、`local-root` 逃逸拒绝、递归删除、只读实例读写拦截、stdio 初始化/工具调用/UTF-8 上传/EOF 退出码与 stderr 诊断。
- `scripts/test_agenthub_e2e.py`：Windows x64 对接真实 Z-AgentHub checkout 为 `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`，完成 Z-AgentHub 通过 MCP 网关调用 `zft_mcp` 的真实端到端链路（初始化、工具发现、上传、读取、搜索、下载、错误语义）。Linux 云主机的测试工作区未放置 Z-AgentHub checkout，因此该脚本在 Linux 上未运行；Linux 的 MCP 协议与 14 工具已由 `mcp_smoke.py` 50 项全部覆盖。
- 智能体知识包 `agent-kb/`：包含 `README.md`、`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、`mcp-config.z-agenthub.json` 与 `playbooks/deploy-files.md`、`playbooks/server-maintenance.md`；Windows 与 Linux 安装包均携带并安装到 `agent-kb/`。

## 4. 桌面图形界面 `zft_studio`（4.0.0 重构）

- Windows x64：`zft_studio.exe --smoke --theme=light` 与 `--theme=dark` 均为 `SMOKE_OK pass=42 fail=0`，覆盖独立登录对话框、双栏主窗、传输队列、MCP 与自动化页、窄窗响应式、深浅主题切换、连接/上传/下载/管理操作与截图保存。
- Linux x86_64（GTK2 + Xvfb）：`out/zft_studio --smoke --theme=light` 与 `--theme=dark` 均为 `SMOKE_OK pass=42 fail=0`。
- 截图（16 张 4.0 桌面截图，另保留 6 张 Web 控制台截图）：`docs/screenshots/` 下 Windows 8 张（`zft_studio_light.png`、`zft_studio_dark.png`、`zft_studio_login_*.png`、`zft_studio_mcp_*.png`、`zft_studio_narrow_*.png`）与 Linux 8 张（`zft_studio_linux_light.png`、`zft_studio_linux_dark.png`、`zft_studio_linux_login_*.png`、`zft_studio_linux_mcp_*.png`、`zft_studio_linux_narrow_*.png`）。
- 目检：Windows 与 Linux 的浅色/深色主窗、登录、MCP、窄窗截图均为现代双栏 FTP 工作台布局；无 ListBox，无深色白块；窄窗宽度 936 时左右双栏保持可用；截图只包含程序窗体自身，演示本地路径清洗为相对路径 `demo\stage/`（Linux 为 `demo/stage/`），无盘符绝对路径、无机器名、无鼠标指针与其他窗口。
- 应用图标：`assets/zft.ico` 为 16/24/32/48/64/128 多尺寸 BMP ICO（规避 LCL 不支持的 PNG 压缩 ICO 项），Windows 通过 `zft_studio.rc` + `windres` 生成的 `.res` 内嵌进 exe；从 exe 提取的图标为青绿底白色上下箭头，非默认图标。Linux 桌面入口使用 `assets/zft_icon_256.png`，macOS 打包脚本使用 `assets/zft.icns`。
- 跨平台修复：`TFormZFTStudio.SystemIsLight` 的 `TRegistry` 变量声明移入 `{$IFDEF MSWINDOWS}`，修复 Linux 编译 `Identifier not found "TRegistry"`；`.rc/.res` 仅在 `{$IFDEF MSWINDOWS}` 引入。

## 5. 安装程序测试（4.0.0）

- Windows x64：
  - 产物：`zFileTunnel-LF_v4.0.0_windows-x64-setup.exe`（8.4 MB，SHA-256 见 `installers/dist/SHA256SUMS-windows-v4.0.0.txt`）、`zFileTunnel-LF_v4.0.0_windows-x64-portable.zip`（8.2 MB，SHA-256 见 `installers/dist/SHA256SUMS-windows-v4.0.0.txt`）。
  - `setup.exe /Q` 静默安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`，退出码 0；校验 `bin/` 5 个可执行文件、`web/`、`docs/`、`licenses/`、`assets/`、`agent-kb/`（含 `README.md`、`Z-AGENTHUB.md`、`AGENTS.md`、`TOOLS.md`、`mcp-config.z-agenthub.json`、`playbooks/`）、`deps-manifest.json`、`install.json` 均存在。
  - 开始菜单 4 个快捷方式（`zFileTunnel Studio`、`README`、`Agent KB (Z-AgentHub)`、`Uninstall zFileTunnel-LF`）与桌面 `zFileTunnel Studio.lnk` 创建成功；快捷方式图标指向已内嵌图标的 `zft_studio.exe,0`；注册表卸载项显示 `zFileTunnel-LF 4.0.0`，安装目录与 `DisplayIcon` 正确。
  - 已安装副本实测：`zft_selftest.exe` → `RESULT pass=63 fail=0`；`zft_studio.exe --smoke --theme=light` → `SMOKE_OK pass=42 fail=0`。
  - 执行安装目录内 `uninstall.ps1 -Quiet` 后，等待后台延迟清理，安装目录、开始菜单目录、桌面快捷方式与注册表项全部消失。
- Linux x86_64：
  - 产物：`zFileTunnel-LF_v4.0.0_linux-x86_64.tar.gz`（29 MB，SHA-256 见 `installers/dist/SHA256SUMS-linux-v4.0.0.txt`）；由 `installers/linux/build_linux_package.sh` 从 5 个 Linux 可执行文件一键生成。
  - 解压到临时目录后以隔离 `HOME` 执行 `install.sh`：5 个可执行文件安装到 `~/.local/opt/zFileTunnel-LF/bin`，`~/.local/bin` 5 个符号链接、`~/.local/share/applications/zfiletunnel.desktop`、`assets/` 与 `agent-kb/` 全部安装成功；GTK2 运行库检测通过；`.desktop` 的 `Exec` 指向安装目录 `bin/zft_studio`，`Icon` 指向 `assets/zft_icon_256.png`。
  - 已安装副本 `zft_selftest` → `RESULT pass=63 fail=0`；执行安装目录内 `uninstall.sh` 后安装目录、`bin` 符号链接与桌面入口全部清理干净。
- 依赖清单：`installers/deps-manifest.json` 记录三平台内置组件、系统要求与外部运行时（Windows/Linux 零外部运行时，Linux GUI 需系统 GTK2 库；macOS 为 L3 源码构建，需 FPC/Lazarus）。

## 6. 构建与工程门禁

- Windows：`pmmake demos\pmmake.pms --build --mode=Release --rebuild` → `projects=5 failed=0`，`zft_cli`、`zft_mcp`、`zft_selftest`、`zft_server`、`zft_studio` 全部 `build ok`。
- Linux：控制台 4 个程序与 LCL GTK2 版 `zft_studio` 使用 FPC 3.2.2 分别编译到独立单元目录全部通过；`zft_studio` 需将 `fpcres`/`ppcx64` 所在目录加入 `PATH`。
- `scripts/embed_web.py`：Web 前端版本更新后重新生成 `source/Z.FileTunnel.WebAssets.pas`，`zft_server` 编译与 Web 35 项测试通过。
- `scripts/build_windows_installer.ps1`、`installers/linux/build_linux_package.sh`：4.0.0 三份分发产物与校验和已生成并完成安装/卸载实测。
- 仓库门禁：`scripts/verify-selfcontained.ps1`、`audit_repo.py`、`check-md-layout.ps1`、`check-submit-privacy.ps1` 与 `git diff --check` 结果见本轮 WorkLog；公开内容不含机器名、盘符绝对路径、内网地址或令牌。

## 7. 未验证与风险边界

- **macOS**：无真机与交叉编译工具链，仅完成源码级跨平台适配（POSIX 路径、`DARWIN` 字体回退、Unix 截图分支）、`.icns` 生成与 `installers/macos/build_and_install.sh`（生成 `zFileTunnel Studio.app` 含 Info.plist 与图标）脚本更新，未在 Mac 上编译/运行，不宣称已验证，也不提供 Mach-O 安装包；状态为 L3 源码级支持。
- **Delphi**：源码保持 Delphi 兼容写法，但未用 Delphi 编译器实测。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准向量与自身回环，未与 OpenSSL/.NET 做互操作测试。
- **Web 与 MCP 传输安全**：Web 控制台与 MCP HTTP 默认明文 HTTP（Web 登录为挑战-响应，文件分块为 HTTP body 明文；MCP HTTP 未设 `--token` 时无鉴权）；仅建议绑定内网或回环，公网部署必须置于 HTTPS 反向代理并启用强令牌。
- **并发与规模**：服务端业务以单一临界区串行处理，未做多客户端并发压测；GB 级文件、断网重连与 `ipc:` 本地端点未验证。
- **图形界面交互**：`--smoke` 自动流程覆盖了登录、双栏列表、上传/下载、目录管理、队列、日志、MCP 页、主题与窄窗布局，但未逐一模拟人工鼠标双击、拖拽与系统剪贴板粘贴等全部手势。
- **非 ASCII 服务口令跨平台**：认证密钥派生直接使用口令原生字节，建议跨平台部署使用 ASCII 强口令（至少 16 位）。