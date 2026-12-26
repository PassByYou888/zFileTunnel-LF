# 验证记录与边界

本轮（2.0.0）验证环境为 Windows x64 工作站与 Linux x86_64 云主机，编译器为 Lazarus/FPC 3.2.2（Delphi 模式）；Linux 图形界面在 Xvfb 虚拟显示 + GTK2 后端运行。所有数字均来自实际运行输出，未实测的平台单独标明。

## 1. 自动自测 `zft_selftest`

- Windows 命令：`Binary\zft_selftest.exe` → `RESULT pass=63 fail=0`。
- Linux 命令：`out/zft_selftest`（x86_64 + FPC 3.2.2）→ `RESULT pass=63 fail=0`。POSIX 分支下 Windows 专属保留设备名用例（`CON`、`inbox/aux.txt`）不纳入断言，其余全部通过。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256（c=1、c=2 向量）、AES-256（FIPS-197 附录 C.3 单块向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、服务层挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表/排序健壮性、分块上传/下载、断点续传上传与下载、哈希校验、只读模式拒绝、登出后失效，以及同进程 LingoFuse loopback 上传下载与续传。

## 2. Web 控制台接口测试 `scripts/web_smoke.py`

- 测试方式：启动真实 `zft_server`（LingoFuse 端口 19897、Web 端口 19898、口令 `zft-local-demo`、分块 64K、`--client-dir` 提供假客户端包），用纯 Python 标准库脚本模拟浏览器完成挑战登录、Cookie 会话与分块传输，不使用任何第三方库。
- Windows x64 结果：`RESULT pass=35 fail=0`（真实 `zft_server.exe`）。
- Linux x86_64 结果：`RESULT pass=35 fail=0`（真实 `out/zft_server`）。
- 覆盖项：登录页/静态资源（CSS/JS/logo）可访问、安全响应头、未登录访问 API 被拒绝（401）、挑战获取、HMAC 证明登录、会话 Cookie 的 `HttpOnly` / `SameSite=Strict` 属性、缺少 `X-ZFT-Web: 1` 头的写请求被拒绝、目录创建、上传开始/3 个分块/提交、中文与空格文件名、哈希校验、目录列表、重命名、分块下载并校验字节、删除文件与目录、越界路径拒绝、客户端包列表与下载、登出后会话失效。
- 浏览器级检查：在 Linux 用 Chromium + Playwright 实测浅/深色登录页、控制台首屏、进入 `docs` 目录、上传中文文件名文件，toast 与传输任务浮层正常、页面无脚本错误；首屏探测 `/api/auth/session` 在未登录时产生两条预期内的 401 控制台日志，不影响使用。
- 服务端启动日志验证：Linux 下输出完整的 `web` 与 `clients` 行；`zft_server --smoke` 能输出 `web=yes` 并优雅退出。Windows 启动后 Web 端口可正常响应并完成上述 35 项测试。

## 3. 跨进程实测（`zft_server` + `zft_cli`）

- **Windows（端口 19997，`--no-web`，分块 64K）**：中文目录 `文档/子目录`、中文带空格文件名 `测试 文件.txt` 完成 `mkdir` → `upload` → `hash` → `ls` → `download`（本地名 `下载 结果.txt`）→ `mv` 为 `改名 文件.txt` → `rm` → `rm --recursive 文档`；上传源文件与下载结果的 SHA-256 一致；`ping` 正常返回服务标识。
- **Linux（x86_64）**：同样完成中文目录/中文空格文件名的 `mkdir`、`upload`、`hash`、`ls`、`download`、`rename`、`rm` 全流程，下载文件与源文件 `cmp` 一致。
- 说明：跨进程测试使用回环地址 `127.0.0.1`，尚未在不同物理主机之间做真实网络延迟/丢包测试。第一轮的 2.5 MiB 续传、错误口令、只读与越界拒绝用例保持通过，本轮未重复贴出全部旧输出。

## 4. 桌面图形界面 `zft_studio`

- Windows x64：`zft_studio.exe --smoke --theme=light|dark` 均为 `SMOKE_OK pass=6 fail=0`，截图 1360×920 保存为 `docs/screenshots/zft_studio_light.png` / `zft_studio_dark.png`。
- Linux x86_64（GTK2 + Xvfb `:99`）：`./out/zft_studio --smoke --theme=light|dark` 均为 `SMOKE_OK pass=6 fail=0`，截图 1360×920 保存为 `docs/screenshots/zft_studio_linux_light.png` / `zft_studio_linux_dark.png`。
- 6 项检查：本地演示服务启动、客户端连接与认证、本地/远端列表、上传 + 远端 SHA-256 校验、下载 + 本地 SHA-256 校验、截图保存。
- 目检：Windows 与 Linux 截图均检查了圆角卡片、标题层级、12pt 以上字号、列表文字不截断、深浅主题严格一致、按钮/进度条/状态条可见；公开截图仅客户区，无鼠标指针、标题栏、盘符路径或机器名。

## 5. 本轮修复的实质缺陷

1. **Web 服务启动阻塞/日志缺失**：FPC 3.2.2 的 `TFPHTTPServer.Active := True` 在 `accept()` 上阻塞主线程。改为后台线程 `TFTWebAcceptThread` 执行监听，主线程探测 `Started/ErrorText`，并设置 `AcceptIdleTimeout := 200`；`Stop` 时先置 `Active := False` 再等线程退出。Linux 下启动日志完整、`--smoke` 可优雅退出，Windows 同步受益。
2. **Linux 中文路径变 `??`**：非 Windows 平台缺少 UTF-8 代码页初始化。`Z.FileTunnel.Protocol.pas` 在 Unix 分支加入 `cwstring`，初始化时 `SetMultiByteConversionCodePage(CP_UTF8)` 与 `DefaultSystemCodePage := CP_UTF8`；修复后 Linux 的 Web、CLI 中文文件名与目录全部正常。
3. **目录列表重复/丢项**：`Z.FileTunnel.Service.pas` 的 `SortEntries` 快速排序误把 `Entries[J] := Pivot` 当交换，导致基准项重复、部分条目丢失（Linux 实测根目录 `docs` 出现两次且 `hello.txt` 丢失）。改为标准 `Temp` 三元交换后，列表完整且唯一。
4. **Linux GUI 启动崩溃与提示裁剪**：`zft_studio.lpr` 在 Unix 分支加入 `cthreads` 后可在 GTK2 + Xvfb 启动；LFM 底部提示过长在 Linux 被裁剪，缩短为「AES-256-CBC + HMAC-SHA256 加密 · 支持断点续传」。
5. **Windows GUI 在仓库根目录启动报 OS Code 6**：`zft_studio` 在条目多于一个的目录启动时，`TStringList.Sorted := True` 的首次 `AnsiCompareText` 在 LCL 进程中触发一次 `EOSError(6) 句柄无效`，导致 `RefreshLocal` 中断并弹出 RTL 错误框。`RefreshLocal` 改用纯 Pascal `CompareText` 回调 + `TStringList.CustomSort`，不依赖系统区域排序缓存；修复后从仓库根目录与全新目录启动均正常，Windows 浅/深色自检 6/0。

## 6. 构建与工程门禁

- `pmmake demos\pmmake.pms --dry-run`：`projects=4 dproj=0 lpi=4 failed=0 warnings=0`，退出码 0。
- `pmmake demos\pmmake.pms --build --mode=Release`：`build ok` 四个工程，`builds=4 buildfailed=0`，退出码 0。
- `scripts\embed_web.py`：重新生成 `source\Z.FileTunnel.WebAssets.pas`（147,851 字节）后 `zft_server` 编译通过，Web 35 项测试通过。
- `scripts\verify-selfcontained.ps1`、`audit_repo.py`、`check_md_layout.ps1`、`check_submit_privacy.ps1` 结果见本轮 WorkLog；自有改动在提交前经 `git diff --check` 核对无空白错误。
- Linux 编译：控制台四个 demo 与 LCL GTK2 版 `zft_studio` 全部通过 FPC 3.2.2 编译，`out/` 下四个可执行文件均可运行。

## 7. 未验证与风险边界

- **macOS**：无真机与交叉编译工具链，当前仅完成源码级适配（POSIX 路径、`DARWIN` 字体回退、Unix 截图分支），未编译、未运行，不宣称已验证；详见 `PLATFORM_COMPATIBILITY.md`。
- **Delphi**：源码使用 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc`，面向 Delphi 兼容写法，但本轮没有用 Delphi 编译器实际编译，不宣称已通过。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准测试向量与自身加解密回环，未与 OpenSSL/.NET 做外部互操作测试。
- **Web 传输安全**：Web 控制台默认走明文 HTTP（口令以挑战-响应证明传输，不直接发送明文口令，但文件分块为原始明文 body 经 HTTP 传输）；仅建议在可信内网使用，公网部署必须置于 HTTPS 反向代理（Nginx/Caddy 等）之后，并限制 9897/9898 端口暴露面。
- **并发与规模**：服务端业务由单一 `TCritical` 串行处理，Web 请求同时访问同一 `TFileTunnelService`；未做多客户端并发压力测试。GB 级文件、断网重连与 `ipc:` 本地端点未验证。
- **图形界面交互**：`--smoke` 自动演示覆盖了连接、列表、上传、下载与截图，但没有逐一模拟鼠标双击/手动输入等全部人工交互路径；Web 端已用 Playwright 覆盖登录、进目录与上传，但未覆盖全部手动操作与全部浏览器。
- **非 ASCII 服务口令跨平台**：认证密钥派生直接使用口令的原生字节，浏览器输入的 UTF-8 与 Windows 控制台 CP936 在非 ASCII 口令上可能不一致；测试口令均为 ASCII，跨平台部署建议使用 ASCII 强口令（至少 16 位）。