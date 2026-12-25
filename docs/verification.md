# 验证记录与边界

本轮验证环境为 Windows x64 工作站与 Linux x86_64 云主机，编译器为 Lazarus/FPC 3.2.2（Delphi 模式）。所有数字均来自实际运行输出，未实测的平台单独标明。

## 1. 自动自测 `zft_selftest.exe`

- Windows 命令：`Binary\zft_selftest.exe`（本轮另用独立临时构建产物复测，结果一致）。
- Windows 结果：`RESULT pass=63 fail=0`。
- Linux 结果：Linux x86_64 + FPC 3.2.2 下 5 个核心单元与 3 个控制台 demo（`zft_server`、`zft_cli`、`zft_selftest`）编译通过；`zft_selftest` 实际运行 `RESULT pass=63 fail=0`。POSIX 分支下 Windows 专属保留设备名用例（`CON`、`inbox/aux.txt`）不纳入断言，其余密码学向量、协议帧、路径沙箱、分块上传下载、断点续传与 LingoFuse 回环全部通过。控制台 demo 的 `uses` 首位加入 `{$IFDEF UNIX}cthreads,{$ENDIF}`；`Z.FileTunnel.Client.pas` 声明 `{$codepage utf8}`，阶段文字断言统一用 `UTF8Encode('完成')` 比较。
- 覆盖项：SHA-256、HMAC-SHA256（RFC 4231 向量）、PBKDF2-HMAC-SHA256（c=1、c=2 向量）、AES-256（FIPS-197 附录 C.3 单块向量）、空明文密封/解封、密文篡改拒绝、AAD 不匹配拒绝、TDFE 请求/响应往返、服务层挑战-响应认证与错误口令拒绝、路径沙箱越界与保留设备名拒绝、目录创建/列表/健壮性、分块上传/下载、断点续传上传与下载、哈希校验、只读模式拒绝、登出后失效，以及同进程 LingoFuse loopback 上传下载与续传。

## 2. 跨进程实测（`zft_server.exe` + `zft_cli.exe`，Windows）

- 端口 19951：`ping` 返回 `PONG zFileTunnel-LF/1.0`，`ls` 正常。
- 端口 19952：2,621,457 字节二进制文件上传、下载、续传上传、续传下载的 SHA-256 全部一致（`3c9a4d001362363a9a85cea9dff484045d6b8b9fc846a0d444f9bb1daff2fa4e`）；`mkdir`、`mv`、`rm --recursive`、`hash`、`stat`、`ls` 正常；错误口令在 LingoFuse 连接阶段直接被拒绝（`LF_PrepareDone failed`）；`--smoke=90` 到时退出后，剩余命令因服务已退出而超时，属于测试时长设置而非功能故障。
- 端口 19953：`mkdir ../evil`、`mkdir CON`、`mkdir a:b`、`upload ../evil.txt`、`ls /` 均返回 `bad_path`；根 `ls` 正常。
- 端口 19954：`--readonly` 服务下 `ls` 正常，`mkdir` 与 `upload` 返回 `readonly`。
- 说明：跨进程测试使用同一局域网回环地址 `127.0.0.1`，尚未在不同物理主机之间做真实网络延迟/丢包测试。

## 3. 图形界面 `zft_studio.exe`（Windows）

- 命令：`zft_studio.exe --smoke --theme=light --shot=docs/screenshots/zft_studio_light.png --log=...` 与 `--theme=dark`。
- 结果：两个主题均为 `SMOKE_OK pass=6 fail=0`，6 项为：本地演示服务启动、客户端连接与认证、本地/远端列表、上传 + 远端 SHA-256 校验、下载 + 本地 SHA-256 校验、截图保存。
- 截图：`docs/screenshots/zft_studio_light.png`、`docs/screenshots/zft_studio_dark.png`；均为真实客户区、1280×880、无鼠标指针、无盘符路径或机器名。
- 目检：两张截图已按标准检查字号、列表文字不截断、深浅主题控件一致、进度条与日志区可见；副标题中的双向箭头原字形在默认字体缺字，已改为 `→` 并重截复验。

## 4. 构建与工程门禁

- `pmmake demos\pmmake.pms --dry-run`：`projects=4 dproj=0 lpi=4 failed=0 warnings=0`，退出码 0。
- `pmmake demos\pmmake.pms`：`projects=4 dproj=0 lpi=0 failed=0 warnings=0`，`corrected=0 kept=4`，幂等。
- `pmmake demos\pmmake.pms --build --mode=Release --rebuild`：`build ok` 四个工程，`builds=4 buildfailed=0`，退出码 0。
- `build.ps1 -OutDir <临时目录>`：3 个控制台 demo 由 `fpc` 直接编译、`zft_studio` 由 `lazbuild` 编译，四个可执行文件全部产出，自测 `RESULT pass=63 fail=0`。
- `scripts/verify-selfcontained.ps1`：`RESULT SELF-CONTAINED: PASS (0 problems)`（required 27、pmmake paths 7、lpi 4/36、include 551、scanned 38）。
- `audit_repo.py`：`PMMMAKE ok pms=1 dry=4 target=4 (lpr=4 dpr=0 lpi=4 dproj=0)`；`LCL ui_projects 1 {'designer+code': 1}`；`DELPHI ui_projects 0 {}`。
- `check_md_layout.ps1`：自有 15 个 Markdown 文件 `0 layout violations`。
- `check_submit_privacy.ps1`（按知识库约定排除随仓 `dep/`、构建产物 `Binary/` 与 `Temp/`）：39 个文本文件 `0 privacy violations`；随仓依赖中的上游注释/构建文件按只读 vendor 副本保留原样。
- `git diff --check`：提交前核对自有改动无空白错误；`git status` 最终干净。

## 5. 未验证与风险边界

- **Linux 覆盖边界**：已验证 5 个核心单元、3 个控制台 demo 的编译与 63 项自测；`zft_studio` LCL 图形界面未在 Linux 编译或运行，跨进程 `zft_server` + `zft_cli` 回环也未在 Linux 重跑。详见 `PLATFORM_COMPATIBILITY.md`。
- **Delphi**：源码使用 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc`，面向 Delphi 兼容写法，但本轮没有用 Delphi 编译器实际编译，不宣称已通过。
- **macOS**：未编译、未运行。
- **外部密码学互操作**：AES/HMAC/PBKDF2 只对照标准测试向量与自身加解密回环，未与 OpenSSL/.NET 做外部互操作测试。
- **并发与规模**：服务端单 `TCritical` 串行处理，未做多客户端并发压力测试；单文件分块上限与超时在常量中定义，未验证 GB 级文件与断网重连。
- **`ipc:` 本地端点**：`FTLFDeriveAdvertAddr` 保留 `ipc:` 直通分支，但本轮未做真实 IPC 端点联调。
- **图形界面交互**：`--smoke` 自动演示覆盖了连接、列表、上传、下载与截图，但没有逐一模拟鼠标双击/手动输入等全部人工交互路径，仅通过截图检查了静态呈现。
