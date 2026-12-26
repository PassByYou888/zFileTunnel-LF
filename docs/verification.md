# 验证记录与边界

本轮（3.0.0）验证环境为 Windows x64 工作站与 Linux x86_64 云主机，编译器为 Lazarus/FPC 3.2.2（Delphi 模式）；Linux 图形界面在 Xvfb 虚拟显示 + GTK2 后端运行。所有数字均来自实际运行输出，未实测的平台单独标明。

## 1. 自动自测 `zft_selftest`

- Windows 命令：`Binary\zft_selftest.exe`（含安装包内已安装副本）→ `RESULT pass=63 fail=0`。
- Linux 命令：`out/zft_selftest`（x86_64 + FPC 3.2.2）→ `RESULT pass=63 fail=0`。POSIX 分支下 Windows 专属保留设备名用例（`CON`、`inbox/aux.txt`）不纳入断言，其余全部通过。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256（c=1、c=2 向量）、AES-256（FIPS-197 附录 C.3 单块向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、服务层挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表/排序健壮性、分块上传/下载、断点续传上传与下载、哈希校验、只读模式拒绝、登出后失效，以及同进程 LingoFuse loopback 上传下载与续传。

## 2. Web 控制台接口测试 `scripts/web_smoke.py`

- 测试方式：启动真实 `zft_server`（LingoFuse 端口与 Web 端口分离、口令 `zft-web-pass`、分块 64K、`--client-dir` 提供假客户端包），用纯 Python 标准库脚本模拟浏览器完成挑战登录、Cookie 会话与分块传输，不使用任何第三方库。
- Windows x64 结果：`RESULT pass=35 fail=0`（真实 `Binary/zft_server.exe`，`/api/meta` 返回版本 `3.0.0`）。
- Linux x86_64 结果：`RESULT pass=35 fail=0`（真实 `out/zft_server`）。
- 覆盖项：登录页/静态资源（CSS/JS/logo）可访问、安全响应头、未登录访问 API 被拒绝（401）、挑战获取、HMAC 证明登录、会话 Cookie 的 `HttpOnly` / `SameSite=Strict` 属性、缺少 `X-ZFT-Web: 1` 头的写请求被拒绝、目录创建、上传开始/3 个分块/提交、中文与空格文件名、哈希校验、目录列表、重命名、分块下载并校验字节、删除文件与目录、越界路径拒绝、客户端包列表与下载、登出后会话失效。
- 服务端启动日志验证：Linux 下输出完整的 `web` 与 `clients` 行；Windows 启动后 Web 端口可正常响应并完成上述 35 项测试。

## 3. MCP 端到端测试 `scripts/mcp_smoke.py`（3.0.0 新增）

- 测试方式：启动真实 `zft_server` 与 `zft_mcp`（HTTP 与 stdio 两种传输、另起一个只读实例），用纯 Python 标准库脚本完成完整 JSON-RPC/MCP 会话。
- Windows x64 结果：`MCP_SMOKE_OK pass=38 fail=0`。
- Linux x86_64 结果：`MCP_SMOKE_OK pass=38 fail=0`。
- 覆盖项：`GET /health` 就绪信息；无令牌 401；`initialize` 协议版本协商；`notifications/initialized` 返回 202 且无响应体；`tools/list` 暴露 9 个工具及参数 schema；未知方法 `-32601`；9 个工具全部调用（`zft_ping`、`zft_list`、`zft_stat`、`zft_hash`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload`、`zft_download`）；中文+空格文件名 180 KB 上传、哈希、统计与下载往返字节一致；`overwrite=false` 拒绝；`local-root` 逃逸拒绝；非递归删除非空目录失败与递归删除成功；未知工具 `-32602`；只读实例允许读、拦截创建与下载写入；stdio 初始化、通知无回复、工具列表、UTF-8 中文路径上传、EOF 退出码 0 与 stderr 诊断（`[ready]` / `[stopped]`）。

## 4. 桌面图形界面 `zft_studio`

- Windows x64：`zft_studio.exe --smoke --theme=light|dark` 均为 `SMOKE_OK pass=10 fail=0`，截图 1400×900 保存为 `docs/screenshots/zft_studio_light.png` / `zft_studio_dark.png`。
- Linux x86_64（GTK2 + Xvfb `:99`）：`./out/zft_studio --smoke --theme=light|dark` 均为 `SMOKE_OK pass=10 fail=0`，截图 1400×900 保存为 `docs/screenshots/zft_studio_linux_light.png` / `zft_studio_linux_dark.png`。
- 10 项检查：本地演示服务启动、客户端连接与认证、本地/远端列表、上传 + 远端 SHA-256 校验、下载 + 本地 SHA-256 校验、远端 mkdir/rename/hash/remove、MCP 页面可见、队列页面可见、主题切换、截图保存。
- 目检：Windows 与 Linux 浅/深色 4 张截图均检查了现代浅青绿/深墨绿配色、标准 LCL 控件布局、无 ListBox、无深色白块（主按钮/普通按钮/危险删除按钮/输入框/表格/队列/进度条统一）、无主文件表滚动条、字体层级与 12pt 以上正文；公开截图仅客户区，无鼠标指针、标题栏、盘符路径或机器名。

## 5. 安装程序测试（3.0.0 新增）

- Windows x64：`installers/dist/zFileTunnel-LF_v3.0.0_windows-x64-setup.exe /Q`（7.2 MB，sha256 见 `installers/dist/SHA256SUMS-windows-v3.0.0.txt`；portable.zip 7.1 MB）静默安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`；校验 5 个可执行文件（含 `bin\zft_mcp.exe`）、Web 资源、docs、licenses、`deps-manifest.json`、`install.json` 均存在；开始菜单 3 个快捷方式与桌面快捷方式创建成功；`HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\zFileTunnel-LF` 注册表项显示 `zFileTunnel-LF 3.0.0`、安装目录/卸载命令正确；运行已安装 `zft_selftest.exe` 得 `RESULT pass=63 fail=0`；运行已安装 `zft_studio.exe --smoke --theme=light` 得 `SMOKE_OK pass=10 fail=0`；运行卸载脚本后安装目录（延迟清理约 1 秒后消失）、快捷方式与注册表项全部清理。
- Linux x86_64：`zFileTunnel-LF_v3.0.0_linux-x86_64.tar.gz`（28 MB，sha256 `c37041605fd136ddd6d1cbc476ad2234bb459337b6374aa0c32c9772cb1c674e`）解压后以隔离 `HOME` 执行 `./install.sh`：5 个可执行文件安装到 `~/.local/opt/zFileTunnel-LF/bin`，`~/.local/bin` 五个符号链接、`~/.local/share/applications/zfiletunnel.desktop` 桌面入口与 GTK2 运行库检测全部成功；已安装 `zft_selftest` 63/0、`zft_mcp --version` 输出 `zft_mcp 3.0.0`、已安装 `zft_studio --smoke --theme=dark` 10/0；执行安装目录内 `uninstall.sh` 后安装目录、符号链接与桌面入口全部清理干净。
- Linux 打包脚本：`installers/linux/build_linux_package.sh` 可从 `out/` 的 5 个二进制一键生成 tar.gz 与 SHA256SUMS，打包内容含 `bin/`、`web/`、`docs/`、`licenses/`（小写，兼容 `install.sh` 检查）、根文档、`deps-manifest.json`、`mcp-config.example.json`、`install.sh` 与 `uninstall.sh`。
- 依赖清单：`installers/deps-manifest.json` 记录三个平台的内置组件、系统要求与外部运行时（Windows/Linux 均为零外部运行时；macOS 为 L3 源码构建，需要 FPC/Lazarus）。

## 6. 本轮修复与重构要点

1. **UI 全套重构**：删除 `zftstudio.controls.pas` 与 ListBox/PageControl/StatusBar/原生按钮/原生进度条；`zftstudio.main.lfm` 与 `.pas` 重写为 `TSpeedButton`、`TEdit`、`TStringGrid`、`TPanel` 细进度条与页面容器；修复 Win32 深色主题下 `TButton` 忽略 `Color` 留白块、`TBitBtn` 文字异常、`TComboBox` 箭头留白、`TProgressBar` 白底等问题；导航按钮根据 Sender 身份切换页面避免 Tag 冲突；队列卡片最多 2 行避免滚动条；`GridLocal`/`GridRemote` 设置 `ScrollBars = ssNone` 消除 Linux GTK2 灰色滚动条。
2. **MCP 中文路径 `bad_tag`**：最初在 `zft_mcp` 启动时设置 `DefaultSystemCodePage := CP_UTF8`，导致 TDFE/协议原生字符串与 UTF-8 假设不一致，远端中文路径上传在服务端 HMAC 校验失败（`bad_tag`）。最终改为：不修改全局代码页；`Z.FileTunnel.MCP` 的 JSON 解析入口把请求原始字节显式标记为 UTF-8 后交给 `fpjson`，工具结果与响应以 `UTF8String` 序列化，HTTP 响应按原始字节写回；`zft_mcp` stdio 设置 `SetTextCodePage(Input, CP_UTF8)` 并使用 `UTF8String` 行缓冲，避免管道输入被系统 CP936 二次转码；修复后 HTTP 与 stdio 中文路径上传、哈希、下载全部通过。
3. **MCP HTTP 鉴权头**：`TFPHTTPConnectionRequest.GetCustomHeader('Authorization')` 取不到标准头，改用 `ARequest.Authorization`；同时支持 `X-MCP-Token`。
4. **版本统一**：`zft_cli`、`zft_server`、`Z.FileTunnel.Web`、Web 前端版本、`web_smoke.py` 断言、`zft_studio`、`zft_mcp`、`Z.FileTunnel.MCP` 全部统一为 `3.0.0`。
5. **旧轮次修复保留**：Web 服务后台线程启动、Linux UTF-8 代码页、目录排序交换修复、Linux GUI `cthreads` 启动、Windows 目录排序 OS Code 6 修复等仍生效，回归通过。

## 7. 构建与工程门禁

- `build.ps1 -OutDir <dir>`：五个 demo 全部 `[ok]`（控制台四个用 FPC 直编，`zft_studio` 用 lazbuild 编译并复制）。
- `pmmake demos\pmmake.pms --build --mode=Release`：`builds=5 buildfailed=0`（`zft_cli`、`zft_mcp`、`zft_selftest`、`zft_server`、`zft_studio` 全部编译成功）。
- Linux 编译：控制台四个 demo + LCL GTK2 版 `zft_studio` 全部通过 FPC 3.2.2 编译，五个可执行文件均可运行。
- `scripts\embed_web.py`：Web 前端版本更新后重新生成 `source\Z.FileTunnel.WebAssets.pas`，`zft_server` 编译通过，Web 35 项测试通过。
- `scripts\build_windows_installer.ps1`：生成 `zFileTunnel-LF_v3.0.0_windows-x64-portable.zip`、`zFileTunnel-LF_v3.0.0_windows-x64-setup.exe` 与 `SHA256SUMS-windows-v3.0.0.txt`，安装/卸载实测通过。
- `scripts\verify-selfcontained.ps1`、`audit_repo.py`、`check_md_layout.ps1`、`check_submit_privacy.ps1` 与 `git diff --check` 结果见本轮 WorkLog；公开内容不含机器名、盘符绝对路径、内网地址或令牌。

## 8. 未验证与风险边界

- **macOS**：无真机与交叉编译工具链，当前仅完成源码级适配（POSIX 路径、`DARWIN` 字体回退、Unix 截图分支）与 `installers/macos/build_and_install.sh` 脚本，未编译、未运行，不宣称已验证，也不提供 Mach-O 安装包；详见 `PLATFORM_COMPATIBILITY.md`。
- **Delphi**：源码使用 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc`，面向 Delphi 兼容写法，但本轮没有用 Delphi 编译器实际编译，不宣称已通过。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准测试向量与自身加解密回环，未与 OpenSSL/.NET 做外部互操作测试。
- **Web 与 MCP 传输安全**：Web 控制台与 MCP HTTP 默认走明文 HTTP（Web 登录为挑战-响应，不直接发送明文口令，但文件分块为 HTTP body 明文；MCP HTTP 未设置 `--token` 时无鉴权）。仅建议绑定内网或回环地址使用，公网部署必须置于 HTTPS 反向代理之后并设置强令牌，限制 9897/9898/19899 端口暴露面。
- **并发与规模**：服务端业务由单一 `TCritical` 串行处理，`zft_mcp` 也以临界区串行访问单个客户端；未做多客户端并发压力测试。GB 级文件、断网重连与 `ipc:` 本地端点未验证。
- **图形界面交互**：`--smoke` 自动演示覆盖了连接、列表、上传、下载、完整管理操作、MCP/队列页面与截图，但没有逐一模拟人工鼠标双击/手动输入等全部交互路径。
- **非 ASCII 服务口令跨平台**：认证密钥派生直接使用口令的原生字节，浏览器输入的 UTF-8 与 Windows 控制台 CP936 在非 ASCII 口令上可能不一致；测试口令均为 ASCII，跨平台部署建议使用 ASCII 强口令（至少 16 位）。