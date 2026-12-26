# zFileTunnel-LF

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

**zFileTunnel-LF 是一个基于 LingoFuse 网格的加密文件隧道，用「服务端 + 客户端 + 内置 Web 控制台」替代明文 FTP，用于服务器文件部署、日常维护与受控取回（Pascal / Lazarus / Free Pascal，MIT 许可证，当前版本 2.0.0）。**

## 这个仓库有什么用

- **加密替代明文 FTP**：所有分块都以 AES-256-CBC + HMAC-SHA256 密封传输，口令不落网，经 PBKDF2-HMAC-SHA256 派生后做挑战-响应认证。
- **服务端 + 客户端 + Web 控制台成套**：`zft_server` 在目标服务器上限定一个根目录作为沙箱，启动后同时提供 LingoFuse 加密端口与内置 Web 控制台；`zft_cli` 提供脚本化维护命令；`zft_studio` 提供现代 LCL 桌面工作室；浏览器打开 Web 控制台即可完成登录、浏览、上传、下载、重命名、删除、目录管理与客户端下载。
- **面向部署与维护**：目录浏览、创建、重命名、递归删除、SHA-256 校验、断点续传上传与下载、只读模式一应俱全。
- **安全边界在服务端**：拒绝绝对路径、`..`、ADS 冒号、Windows 保留设备名与符号链接/重解析点，写操作在只读模式下直接拒绝；Web 端使用 HMAC 挑战登录、HttpOnly + SameSite=Strict 会话 Cookie 与自定义请求头 CSRF 防护。
- **可复用核心库**：`source/` 下分层清楚的 Pascal 单元，既可嵌入自己的 Pascal 程序，也可只使用 `Z.FileTunnel.LingoFuse` 接入 LingoFuse 网格。
- **开箱即用的开源工具**：服务器只部署一个 `zft_server`，桌面端与命令行按需下载；Web 前端与静态资源内嵌进服务端二进制，不依赖 Python、Node 或外置 Web 服务器。

### 适用场景

- 给没有图形化部署工具的服务器做加密文件发布与回滚。
- 在同一局域网或可信网络中维护多台机器的目录，替代配置繁琐、明文传输的 FTP。
- 团队里有人用桌面客户端、有人临时用浏览器时，通过同一套服务端权限与文件沙箱协作。
- 作为 LingoFuse 网络能力的示例工程：学习如何把一组文件操作注册成 LingoFuse API，并在同一进程内提供 Web 管理入口。
- 作为自建文件同步、备份与部署工具的核心传输层。

## 工作原理与安全模型

```mermaid
flowchart LR
  Studio["zft_studio（LCL 桌面端）"] --> Client["TFTClient 高层客户端"]
  Cli["zft_cli（命令行）"] --> Client
  Browser["浏览器（内置 Web 控制台）"] --> Web["TFTWebServer<br/>HTTP API + 内嵌前端"]
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE 请求/响应帧"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 个 LingoFuse API"]
  LF --> Mesh["LingoFuse TCP 网格（默认 9897）"]
  Web --> Service["TFileTunnelService<br/>认证、路径沙箱、分块与哈希"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service
  Service --> Disk["服务器沙箱根目录"]
```

- **传输层**：LingoFuse 负责 TCP 建链、应用注册与 API 回调分发；`Z.FileTunnel.LingoFuse` 把 17 个操作注册为同名 LingoFuse API：`ping`、`challenge`、`auth`、`logout`、`list`、`stat`、`mkdir`、`remove`、`rename`、`hash`、`upload_begin`、`upload_chunk`、`upload_commit`、`upload_abort`、`download_begin`、`download_chunk`、`download_end`。
- **应用层协议**：请求与响应都走 TDFE 帧，标量字段在前、可选的二进制载荷在后；上传/下载分块载荷经 `SealPayload` 密封为 `IV(16) || ciphertext || HMAC-SHA256(32)`。
- **认证与会话**：`challenge` 返回 32 字节随机 nonce；客户端用 `PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` 派生 `AuthKey`，再以 `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))` 应答；成功后服务端发放会话令牌，并派生分块加密与 MAC 密钥。
- **Web 控制台**：`Z.FileTunnel.Web` 基于 FPC `fphttpserver`，在后台线程监听（默认 `0.0.0.0:9898`），复用同一个 `TFileTunnelService` 实例与服务端口令；会话为随机 Cookie，写操作要求 `X-ZFT-Web: 1` 头；前端源码在 `web/`，经 `scripts/embed_web.py` 生成 `Z.FileTunnel.WebAssets.pas` 后编入二进制。Web 端还提供 `/downloads/client/<文件名>` 下载 `--client-dir` 指定的桌面客户端包。
- **完整性与续传**：每个分块都有 AAD 绑定（上传绑定 uploadId、序号、偏移、明文长度与远端相对路径；下载绑定 downloadId 等），任何替换、重排或截断都会被 HMAC 拒绝。上传先写 `<目标>.zft.part`，提交时流式计算 SHA-256 并与客户端声明比对后再原子重命名；下载按本地 `.zft.part` 续传，完成后本地 SHA-256 与服务端一致才落成目标文件。
- **路径沙箱**：服务端只接受相对于沙箱根目录的路径，拒绝绝对路径、`..`、冒号与 ADS、Windows 尾部点/空格、`CON/PRN/AUX/NUL/COM1-9/LPT1-9` 等保留设备名；拒绝符号链接与重解析点；不允许删除根目录。

更多细节见 [docs/architecture.md](docs/architecture.md)、[docs/protocol.md](docs/protocol.md) 与 [docs/security.md](docs/security.md)。

## 仓库结构与快速开始

- `source/` — 7 个核心单元：`Z.FileTunnel.Crypto`、`Z.FileTunnel.Protocol`、`Z.FileTunnel.Service`、`Z.FileTunnel.LingoFuse`、`Z.FileTunnel.Client`、`Z.FileTunnel.Web`、`Z.FileTunnel.WebAssets`（内嵌前端资源，由脚本生成）。
- `web/` — Web 控制台自包含前端：`index.html`、`app.css`、`app.js`、`logo.svg`（无外部 CDN 依赖）。
- `demos/zft_server/` — 服务端命令行程序：根目录、监听地址、口令、只读、分块大小与内置 Web 控制台参数。
- `demos/zft_cli/` — 操作命令行程序：`ping`、`ls`、`stat`、`mkdir`、`mv`、`rm`、`hash`、`upload`、`download`。
- `demos/zft_selftest/` — 63 项自动自测：密码学向量、协议帧、服务层、路径沙箱、续传与 LingoFuse 回环。
- `demos/zft_studio/` — LCL 图形界面工作室：自绘圆角卡片与文件列表、本地/远端双列表、进度条、日志、浅色/深色主题（`.lfm` + `.pas` + `zftstudio.controls.pas` + `zftstudio.theme.pas`）。
- `demos/pmmake.pms` 与四个 `.lpi` — Pascal Make 工程描述与 Lazarus 工程文件。每个 demo 目录下的 `Z.Define.inc` 是编译 include 的随仓副本，与 `dep/zNetV2/source/Z.Define.inc` 一致。
- `dep/` — 随仓的 LingoFuse、zNetV2、zIPC 源码与运行库副本，克隆即可编译。
- `docs/` — 架构、协议、安全、界面设计、验证记录与实机截图。
- `scripts/embed_web.py` — 把 `web/` 前端打包生成 `Z.FileTunnel.WebAssets.pas`（改前端后重新生成并重编服务端）。
- `scripts/web_smoke.py` — 纯 Python 标准库 Web 控制台 35 项接口冒烟测试。
- `scripts/verify-selfcontained.ps1` — 自包含与绝对路径核验脚本。
- `build.ps1` / `build.cmd` — Windows 一键构建脚本。

### 生成工程并构建

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

也可以在 Linux 用 FPC 直接编译控制台工程与 LCL GTK2 版本；Lazarus 工程同样可在 macOS 的 Lazarus 中打开（macOS 当前为源码级适配，未在实机编译验证）。修改 `web/` 前端后先执行：

```powershell
python scripts\embed_web.py
```

生成的可执行文件位于 `Binary/`：`zft_server.exe`、`zft_cli.exe`、`zft_selftest.exe`、`zft_studio.exe`（Linux 下同名无后缀）。

### 启动服务端（含 Web 控制台）

```powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --web 0.0.0.0:9898 --client-dir .\clients
```

口令也可以来自环境变量 `ZFT_PASSWORD`；不传 `--password` 时启动前会交互询问。程序打印 `root / listen / advert / app / label / readonly / chunk / web / clients`，退出时打印 `calls / auths / bytes_up / bytes_down`。按回车停止服务。

- `--web=0.0.0.0:9898` 指定 Web 控制台监听地址（默认 `0.0.0.0:9898`，只填端口时绑定所有网卡）；`--no-web` 可关闭 Web 控制台，仅保留 LingoFuse 加密端口。
- `--client-dir=<目录>` 指定桌面客户端安装包目录，Web 控制台「下载桌面客户端」会列出该目录里的文件并通过 `/downloads/client/<文件名>` 提供下载；未设置时该区域提示未提供客户端包。
- Web 控制台与客户端共用同一口令、同一沙箱根目录与同一只读开关；浏览器与 `zft_studio`/`zft_cli` 可以同时在线。

### 使用命令行客户端

```powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
```

`ping` 直接走低层 LingoFuse，不需要应用层认证，可用来确认服务在线。

### 图形界面

直接运行 `Binary\zft_studio.exe`（Linux 下为 `zft_studio`）。界面支持填写服务地址/应用/用户/口令并连接，点击「启动本地演示」可在本机起一个回环演示服务（127.0.0.1:19897）并自动连接；双击本地文件上传，双击远端文件下载，双击目录进入。`--smoke` 可自动完成一次上传/下载与 SHA-256 校验并退出；`--theme=dark` 切换深色主题；`--shot=<png>` 输出真实客户区截图。

### 使用 Web 控制台

用浏览器打开 `http://<服务器地址>:9898/`，输入服务端口令登录后即可：

- 浏览目录、点击文件夹进入、回上级、刷新；
- 拖拽或点击上传文件（分块上传，支持中文文件名与带空格文件名）；
- 下载、重命名、删除文件与目录，查看文件大小/修改时间并触发 SHA-256 校验；
- 在「下载桌面客户端」中查看并下载 `--client-dir` 提供的客户端包；
- 切换浅色/深色主题，桌面端与 Web 端配色保持一致。

## 验证与边界

- **自动自测**：`zft_selftest` 在 Windows x64 与 Linux x86_64 + FPC 3.2.2 实测均为 `RESULT pass=63 fail=0`，覆盖 SHA-256、HMAC（RFC 4231）、PBKDF2、AES-256（FIPS-197 C.3 向量）、空明文/篡改/AAD 拒绝、TDFE 往返、认证、路径沙箱、分块上传下载、断点续传、只读、登出与 LingoFuse 回环。
- **Web 控制台实测**：`scripts/web_smoke.py` 在 Windows x64 与 Linux x86_64 均为 `RESULT pass=35 fail=0`，覆盖控制台与静态资源、安全响应头、挑战登录、Cookie 属性、未登录拒绝、CSRF 头校验、目录创建/上传 3 块/中文空格文件名/哈希/重命名/分块下载/删除/越界路径拒绝/客户端包下载/登出等。
- **桌面图形界面实测**：`zft_studio --smoke` 在 Windows x64（浅/深色）与 Linux x86_64 + GTK2 + Xvfb（浅/深色）均 `SMOKE_OK pass=6 fail=0`；截图见 `docs/screenshots/` 的 4 张桌面截图。Linux 下修复了 `cthreads` 启动、UTF-8 代码页与 LFM 底部文字裁剪问题。
- **跨进程 CLI 实测**：Windows x64 下 `zft_server` + `zft_cli` 使用中文目录、中文带空格文件名完成 `mkdir`、`upload`、`hash`、`ls`、`download`、`mv`、`rm --recursive`，上传和下载文件 SHA-256 一致；Linux 下同样完成中文路径全流程且 `cmp` 一致。
- **平台覆盖**：Windows x64 与 Linux x86_64 为完整验证平台（服务端、CLI、自测、LCL 图形界面与 Web 控制台均已实测）。**macOS 当前为源码级适配**：POSIX 路径、`DARWIN` 字体与 Unix 截图分支已写好，LCL 工程可直接在 macOS Lazarus 中打开，但本仓库没有 macOS 真机/交叉编译环境，未编译、未运行；Delphi 未实机验证。AES 只做了标准单块向量与本地回环，未与 OpenSSL/.NET 做外部互操作测试。`ipc:` 本地端点、多客户端并发、超大文件（GB 级）与断网重连属于未验证边界。
- **不是什么东西**：本项目不是完整的 FTP 协议兼容实现，不主动监听被动端口做数据连接，也不做用户权限分级；它把单个服务端进程可访问的文件范围限定在一个沙箱根目录内，认证为单口令模型。Web 控制台默认走明文 HTTP，请仅在可信内网使用或置于 HTTPS 反向代理之后。

## 项目依赖与代码统计

- **依赖关系**：核心库依赖随仓的 `dep/lingofuse`、`dep/zNetV2`（含 `source/sec`）与 `dep/zIPC`；LingoFuse 依赖 zNetV2 的 `Z.Core`、`Z.DFE` 与网络单元；Web 控制台只依赖 FPC 自带 `fphttpserver`，前端零外部依赖。`dep/zNetV2/binary/` 保留上游随附的 zIPC 运行库与第三方内存分配器二进制，运行 `zft_*` 只需其中的 `z_ipc_64.dll`（若使用 IPC）。
- **代码规模**：`source/` 7 个核心单元（含 Web 服务与内嵌前端资源约 10,200 行，其中 `Z.FileTunnel.WebAssets.pas` 由 `web/` 生成）；`web/` 前端 4 个文件约 98 KB；`demos/` 4 个示例（服务端、命令行、自测、LCL 界面）与 `demos/pmmake.pms`；`docs/` 含架构、协议、安全、界面、验证、自构建与依赖补丁说明及 10 张实机截图。
- **AI 重生成成本估算**：核心库、Web 前端与示例按上下文约 45 万 token 估算（假设值，实际随模型与上下文裁剪方式浮动），随仓依赖不计入。

## 运行截图与演示

### LCL 桌面端 `zft_studio`

`zft_studio` 是本仓库的图形界面工作室：上方是品牌栏与连接认证卡片，中间左侧是本地文件、右侧是服务器文件，下方是传输进度与日志，底部状态条汇总当前远端目录项数与版本。界面使用自绘圆角卡片、扁平按钮与文件列表，正文 12pt 以上，浅色/深色两套主题严格一致。

Windows 浅色主题下自动完成一次上传与下载校验后的界面：

![zft_studio Windows 浅色主题](docs/screenshots/zft_studio_light.png)

Windows 深色主题下的同一界面：

![zft_studio Windows 深色主题](docs/screenshots/zft_studio_dark.png)

Linux（GTK2 + Xvfb）浅色主题截图：

![zft_studio Linux 浅色主题](docs/screenshots/zft_studio_linux_light.png)

Linux 深色主题截图：

![zft_studio Linux 深色主题](docs/screenshots/zft_studio_linux_dark.png)

### 内置 Web 控制台

服务端启动后浏览器直接访问即可，无需外置 Web 服务。登录页左侧为品牌说明，右侧为口令登录表单；控制台包含目录统计、文件表格、上传队列、传输进度浮层与桌面客户端下载入口。

浅色登录页：

![Web 控制台浅色登录页](docs/screenshots/web_login_light.png)

深色登录页：

![Web 控制台深色登录页](docs/screenshots/web_login_dark.png)

浅色控制台主界面（文件列表与桌面客户端入口）：

![Web 控制台浅色主界面](docs/screenshots/web_console_light.png)

深色控制台主界面：

![Web 控制台深色主界面](docs/screenshots/web_console_dark.png)

「下载桌面客户端」弹窗（展示 `--client-dir` 内的客户端包）：

![Web 下载桌面客户端弹窗](docs/screenshots/web_clients_light.png)

上传中文文件名成功后的控制台（含 toast 与传输任务浮层）：

![Web 上传成功界面](docs/screenshots/web_upload_light.png)

## 许可证

本项目原创部分采用 MIT License，全文见 [LICENSE](LICENSE)；第三方依赖的归属与许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)。

## 关于作者

作者：老张（PassByYou888）。做这个项目是想把 LingoFuse 的加密传输能力落到一个真正能替代 FTP 的日常工具上，让部署与维护文件既安全又省心；2.0.0 起把桌面端做漂亮、把 Web 控制台直接内置进服务端，让 Windows、Linux 与浏览器都能随手管理服务器文件。欢迎 Issue 与 PR；采用前请自行编译验证，尤其是生产环境请先评估口令管理、端口暴露面与备份策略。2026 年起维护，状态以仓库提交与 Issue 为准。