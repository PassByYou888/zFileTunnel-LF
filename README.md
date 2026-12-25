# zFileTunnel-LF

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

**zFileTunnel-LF 是一个基于 LingoFuse 网格的加密文件隧道，用「服务端 + 客户端」替代明文 FTP，用于服务器文件部署、日常维护与受控取回（Pascal / Lazarus / Free Pascal，MIT 许可证）。**

## 这个仓库有什么用

- **加密替代明文 FTP**：所有分块都以 AES-256-CBC + HMAC-SHA256 密封传输，口令不落网，经 PBKDF2-HMAC-SHA256 派生后做挑战-响应认证。
- **服务端 + 客户端成套**：`zft_server` 在目标服务器上限定一个根目录作为沙箱；`zft_cli` 提供脚本化维护命令；`zft_studio` 提供本地/远端双列表图形界面，可连接本机或远端服务。
- **面向部署与维护**：目录浏览、创建、重命名、递归删除、SHA-256 校验、断点续传上传与下载、只读模式一应俱全。
- **安全边界在服务端**：拒绝绝对路径、`..`、ADS 冒号、Windows 保留设备名与符号链接/重解析点，写操作在只读模式下直接拒绝。
- **可复用核心库**：`source/` 下 5 个单元分层清楚，既可以嵌入自己的 Pascal 程序，也可以只使用 `Z.FileTunnel.LingoFuse` 接入 LingoFuse 网格。

### 适用场景

- 给没有图形化部署工具的服务器做加密文件发布与回滚。
- 在同一局域网或可信网络中维护多台机器的目录，替代配置繁琐、明文传输的 FTP。
- 作为 LingoFuse 网络能力的示例工程：学习如何把一组文件操作注册成 LingoFuse API。
- 作为自建文件同步、备份与部署工具的核心传输层。

## 工作原理与安全模型

```mermaid
flowchart LR
  Studio["zft_studio（LCL 桌面端）"] --> Client["TFTClient 高层客户端"]
  Cli["zft_cli（命令行）"] --> Client
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE 请求/响应帧"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 个 LingoFuse API"]
  LF --> Mesh["LingoFuse TCP 网格（默认 9897）"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service["TFileTunnelService<br/>认证、路径沙箱、分块与哈希"]
  Service --> Disk["服务器沙箱根目录"]
```

- **传输层**：LingoFuse 负责 TCP 建链、应用注册与 API 回调分发；`Z.FileTunnel.LingoFuse` 把 17 个操作注册为同名 LingoFuse API：`ping`、`challenge`、`auth`、`logout`、`list`、`stat`、`mkdir`、`remove`、`rename`、`hash`、`upload_begin`、`upload_chunk`、`upload_commit`、`upload_abort`、`download_begin`、`download_chunk`、`download_end`。
- **应用层协议**：请求与响应都走 TDFE 帧，标量字段在前、可选的二进制载荷在后；上传/下载分块载荷经 `SealPayload` 密封为 `IV(16) || ciphertext || HMAC-SHA256(32)`。
- **认证与会话**：`challenge` 返回 32 字节随机 nonce；客户端用 `PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` 派生 `AuthKey`，再以 `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))` 应答；成功后服务端发放 32 字节随机 hex 会话令牌，并派生分块加密与 MAC 密钥。
- **完整性与续传**：每个分块都有 AAD 绑定（上传绑定 uploadId、序号、偏移、明文长度与远端相对路径；下载绑定 downloadId 等），任何替换、重排或截断都会被 HMAC 拒绝。上传先写 `<目标>.zft.part`，提交时流式计算 SHA-256 并与客户端声明比对后再原子重命名；下载按本地 `.zft.part` 续传，完成后本地 SHA-256 与服务端一致才落成目标文件。
- **路径沙箱**：服务端只接受相对于沙箱根目录的路径，拒绝绝对路径、`..`、冒号与 ADS、Windows 尾部点/空格、`CON/PRN/AUX/NUL/COM1-9/LPT1-9` 等保留设备名；拒绝符号链接与重解析点；不允许删除根目录。

更多细节见 [docs/architecture.md](docs/architecture.md)、[docs/protocol.md](docs/protocol.md) 与 [docs/security.md](docs/security.md)。

## 仓库结构与快速开始

- `source/` — 5 个原创核心单元：`Z.FileTunnel.Crypto`、`Z.FileTunnel.Protocol`、`Z.FileTunnel.Service`、`Z.FileTunnel.LingoFuse`、`Z.FileTunnel.Client`。
- `demos/zft_server/` — 服务端命令行程序：指定根目录、监听地址、口令、只读与分块大小。
- `demos/zft_cli/` — 操作命令行程序：`ping`、`ls`、`stat`、`mkdir`、`mv`、`rm`、`hash`、`upload`、`download`。
- `demos/zft_selftest/` — 63 项自动自测：密码学向量、协议帧、服务层、路径沙箱、续传与 LingoFuse 回环。
- `demos/zft_studio/` — LCL 图形界面工作室：本地/远端双列表、进度条、日志、浅色/深色主题。
- `demos/pmmake.pms` 与四个 `.lpi` — Pascal Make 工程描述与 Lazarus 工程文件。每个 demo 目录下的 `Z.Define.inc` 是编译 include 的随仓副本，与 `dep/zNetV2/source/Z.Define.inc` 一致。
- `dep/` — 随仓的 LingoFuse、zNetV2、zIPC 源码与运行库副本，克隆即可编译。
- `docs/` — 架构、协议、安全、界面设计、验证记录与实机截图。
- `scripts/verify-selfcontained.ps1` — 自包含与绝对路径核验脚本。
- `build.ps1` / `build.cmd` — Windows 一键构建脚本。

### 生成工程并构建

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

也可以直接运行 `build.ps1`（默认把二进制输出到临时目录，不污染仓库）。生成的可执行文件位于 `Binary/`：`zft_server.exe`、`zft_cli.exe`、`zft_selftest.exe`、`zft_studio.exe`。

### 启动服务端

```powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --readonly
```

口令也可以来自环境变量 `ZFT_PASSWORD`；不传 `--password` 时启动前会交互询问。程序打印 `root / listen / advert / app / label / readonly / chunk`，退出时打印 `calls / auths / bytes_up / bytes_down`。按回车停止服务。

### 使用命令行客户端

```powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
```

`ping` 直接走低层 LingoFuse，不需要应用层认证，可用来确认服务在线。

### 图形界面

直接运行 `Binary\zft_studio.exe`。界面支持填写服务地址/应用/用户/口令并连接，点击「启动本地演示」可在本机起一个回环演示服务（127.0.0.1:19897）并自动连接；双击本地文件上传，双击远端文件下载，双击目录进入。`--smoke` 可自动完成一次上传/下载与 SHA-256 校验并退出；`--theme=dark` 切换深色主题；`--shot=<png>` 输出真实客户区截图。

## 验证与边界

- **自动自测**：`zft_selftest.exe` 在本轮 Windows x64 + FPC 3.2.2 实测 `RESULT pass=63 fail=0`，覆盖 SHA-256、HMAC（RFC 4231）、PBKDF2、AES-256（FIPS-197 C.3 向量）、空明文/篡改/AAD 拒绝、TDFE 往返、认证、路径沙箱、分块上传下载、断点续传、只读、登出与 LingoFuse 回环。
- **Linux 跨平台验证**：在 Linux x86_64 + FPC 3.2.2 下真实编译 5 个核心单元与 3 个控制台 demo（`zft_server`、`zft_cli`、`zft_selftest`），`zft_selftest` 运行 `RESULT pass=63 fail=0`；LCL 图形界面未在 Linux 编译或运行。
- **跨进程实测**：真实 `zft_server.exe` + `zft_cli.exe` 通过 2.5 MiB 二进制文件的上传、下载、续传上传、续传下载与 SHA-256 比对，并验证了错误口令拒绝、只读拒绝与越界路径 `bad_path`。
- **图形界面实测**：`zft_studio.exe --smoke` 在浅色与深色主题下均 `SMOKE_OK pass=6 fail=0`，并产出 `docs/screenshots/` 两张实机截图。
- **已覆盖与未覆盖**：Windows x64 + FPC 3.2.2 为完整验证平台（四个 demo、跨进程 CLI 与 LCL 图形界面均已验证）；Linux x86_64 + FPC 3.2.2 已验证核心单元、三个控制台 demo 的编译与 63 项自测；Delphi 尚未实机验证，LCL 图形界面仅在 Windows 验证。AES 只做了标准单块向量与本地回环，未与 OpenSSL/.NET 做外部互操作测试。`ipc:` 本地端点、多客户端并发、超大文件（GB 级）与断网重连属于未验证边界。
- **不是什么东西**：本项目不是完整的 FTP 协议兼容实现，不主动监听被动端口做数据连接，也不做用户权限分级；它把单个服务端进程可访问的文件范围限定在一个沙箱根目录内，认证为单口令模型。

## 项目依赖与代码统计

- **依赖关系**：核心库依赖随仓的 `dep/lingofuse`、`dep/zNetV2`（含 `source/sec`）与 `dep/zIPC`；LingoFuse 依赖 zNetV2 的 `Z.Core`、`Z.DFE` 与网络单元；`dep/zNetV2/binary/` 保留上游随附的 zIPC 运行库与第三方内存分配器二进制，运行 `zft_*` 只需其中的 `z_ipc_64.dll`（若使用 IPC）。
- **代码规模**：`source/` 5 个核心单元约 4,000 行 Pascal（实测 4,024 行）；`demos/` 4 个示例（服务端、命令行、自测、LCL 界面）与 `demos/pmmake.pms`；`docs/` 含架构、协议、安全、界面、验证、自构建与依赖补丁说明及 2 张实机截图。
- **AI 重生成成本估算**：核心库与示例按上下文约 30 万 token 估算（假设值，实际随模型与上下文裁剪方式浮动），随仓依赖不计入。

## 运行截图与演示

`zft_studio` 是本仓库的图形界面演示：上方是连接与认证区，中间左侧是本地文件、右侧是服务器文件，下方是传输进度与日志，底部状态条汇总当前远端目录项数与版本。

浅色主题下自动完成一次上传与下载校验后的界面：

![zft_studio 浅色主题](docs/screenshots/zft_studio_light.png)

深色主题下的同一界面：

![zft_studio 深色主题](docs/screenshots/zft_studio_dark.png)

## 许可证

本项目原创部分采用 MIT License，全文见 [LICENSE](LICENSE)；第三方依赖的归属与许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)。

## 关于作者

作者：老张（PassByYou888）。做这个项目是想把 LingoFuse 的加密传输能力落到一个真正能替代 FTP 的日常工具上，让部署与维护文件既安全又省心。欢迎 Issue 与 PR；采用前请自行编译验证，尤其是生产环境请先评估口令管理、端口暴露面与备份策略。2026 年起维护，状态以仓库提交与 Issue 为准。