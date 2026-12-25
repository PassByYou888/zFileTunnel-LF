# 平台兼容性

本文件只记录实际验证过的平台与明确未验证的边界，不把未测平台写成可用。

## 已验证

- **Windows x64 + Lazarus/FPC 3.2.2（Delphi 模式）**：四个 demo 通过 `pmmake --build --mode=Release --rebuild` 全量编译；`zft_selftest.exe` 运行 `RESULT pass=63 fail=0`；`zft_server.exe` + `zft_cli.exe` 跨进程真实网络回环完成 2.5 MiB 文件上传/下载/续传与 SHA-256 比对；`zft_studio.exe --smoke` 在浅色和深色主题下均 `SMOKE_OK pass=6 fail=0`，产出真实客户区截图。
- **Linux x86_64 + FPC 3.2.2（Delphi 模式）**：5 个核心单元与 3 个控制台 demo（`zft_server`、`zft_cli`、`zft_selftest`）编译通过；`zft_selftest` 实际运行 `RESULT pass=63 fail=0`。控制台 demo 的 `uses` 首位加入 `{$IFDEF UNIX}cthreads,{$ENDIF}`；`Z.FileTunnel.Client.pas` 声明 `{$codepage utf8}`，自测用 `UTF8Encode('完成')` 对齐阶段文字。该验证未覆盖 LCL 图形界面与跨进程 CLI 回环。
- **图形依赖**：`zft_studio` 使用 Lazarus LCL（`Forms`、`Controls`、`StdCtrls`、`ExtCtrls`、`ComCtrls`、`Graphics`、`Dialogs`），窗口截图在 Windows 上使用 GDI `BitBlt`；Unix 分支仅保留 `TPortableNetworkGraphic` 复制 Canvas 的简化实现，未实机验证。

## 未验证

- **Linux LCL 图形界面**：`zft_studio` 未在 Linux 编译或运行，Unix 截图分支未实机验证。
- **Delphi**：源码按 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc` 的 Z 系兼容风格编写，但本轮未用 Delphi 编译器实测，`LCL` 图形界面本身属于 Lazarus 工程。
- **macOS**：未编译、未运行。

## 编译器与工具链

已验证工具链为 Lazarus/FPC 3.2.2（x86_64-win64、x86_64-linux）与随仓 `dep/`；`pmmake` 用于生成/矫正四个 Lazarus `.lpi`（仓库无 `.dpr`，因此没有 `.dproj`）。`build.ps1` 可直接调用 `fpc` 编译控制台 demo、调用 `lazbuild` 编译 LCL GUI。Linux 侧用 `fpc -Mdelphi -O1` 配合仓库内相对搜索路径与独立 `-FU` 单元输出目录验证，详情见 `docs/verification.md`。
