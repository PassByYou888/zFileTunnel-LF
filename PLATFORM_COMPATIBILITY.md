# 平台兼容性

本文件只记录实际验证过的平台与明确未验证的边界，不把未测平台写成可用。当前版本 2.0.0。

## 兼容级别定义

- **L1（实机验证）**：该平台真实编译并运行了对应组件，测试结果可复现。
- **L2（交叉编译或构建链验证）**：能产出目标平台二进制，但未在目标系统真实运行。
- **L3（源码级适配）**：代码中已按目标平台做条件编译/路径适配，但未编译、未运行。

## 已验证（L1）

- **Windows x64 + Lazarus/FPC 3.2.2（Delphi 模式）**：四个 demo 通过 `pmmake --build --mode=Release` 全量编译；`zft_selftest.exe` 运行 `RESULT pass=63 fail=0`；`zft_server.exe` + `zft_cli.exe` 跨进程真实网络回环完成中文目录/中文带空格文件名上传、下载、哈希校验、重命名与递归删除；`scripts\web_smoke.py` 对 Windows 版 `zft_server.exe` 实测 `RESULT pass=35 fail=0`；`zft_studio.exe --smoke` 在浅色和深色主题下均 `SMOKE_OK pass=6 fail=0`，产出 1360×920 真实客户区截图。
- **Linux x86_64 + FPC 3.2.2（Delphi 模式）+ GTK2/Xvfb**：服务端、命令行、自测、LCL 图形界面与 Web 控制台全部编译运行。`zft_selftest` 为 `RESULT pass=63 fail=0`；`zft_studio` 在 `Xvfb :99` + `-dLCL -dLCLgtk2` 下浅色/深色各 `SMOKE_OK pass=6 fail=0`，产出 1360×920 截图；`zft_server` + `zft_cli` 完成中文路径 `mkdir/upload/hash/ls/download/mv/rm` 全流程且下载文件 `cmp` 一致；`scripts/web_smoke.py` 实测 `RESULT pass=35 fail=0`。

## Linux 构建要点

- 控制台 demo 的 `uses` 首位需要 `{$IFDEF UNIX}cthreads,{$ENDIF}`；`zft_studio.lpr` 也已加入该条件单元，否则 GTK2 线程初始化会导致启动异常。
- `Z.FileTunnel.Protocol.pas` 在非 Windows 平台的 `uses` 中加入 `cwstring`，并在 `initialization` 中执行 `SetMultiByteConversionCodePage(CP_UTF8)` 与 `DefaultSystemCodePage := CP_UTF8`；否则原生 AnsiString 与 UTF-8 互转会丢失中文（表现成 `??`）。Windows 分支保持为空，不改变系统 ANSI 代码页行为。
- Web 控制台依赖 FPC 3.2.2 随附的 `fphttpserver`，不依赖额外系统库；LCL GTK2 图形界面需要系统已安装 GTK2 与 X11（无显示器时可用 Xvfb）。
- 图形界面截图在 Windows 使用 GDI `BitBlt` 抓取客户区；Unix 分支使用 `TPortableNetworkGraphic` 复制 Canvas 保存 PNG，已在 Linux + Xvfb 上实测。

## 未验证平台

- **macOS（当前 L3，源码级适配）**：`zft_studio` 已为 `DARWIN` 准备系统字体回退与 Unix 截图分支；路径沙箱、符号链接检查与控制台程序走 POSIX 分支；Lazarus 工程可在 macOS 的 Lazarus 中打开并编译 GTK2/Qt/Cocoa 任一 LCL 后端。但本仓库当前没有 macOS 真机或 macOS 交叉编译工具链，**未编译、未运行**，因此不宣称 macOS 已通过验证。首次在 macOS 上构建时请重点复核：LCL 后端（Cocoa 或 Qt）下的字体、`TPortableNetworkGraphic` 截图尺寸、以及 `--smoke` 结果。
- **Delphi**：源码按 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc` 的 Z 系兼容风格编写，但本轮未用 Delphi 编译器实测；LCL 图形界面本身属于 Lazarus 工程。
- **其他架构**：ARM64 Linux、arm64 macOS 均未验证；Web 控制台与核心库理论上不依赖架构，但未实机确认。

## 编译器与工具链

已验证工具链为 Lazarus/FPC 3.2.2（x86_64-win64、x86_64-linux）与随仓 `dep/`；`pmmake` 用于生成/矫正四个 Lazarus `.lpi`（仓库无 `.dpr`，因此没有 `.dproj`）。`build.ps1` 可直接调用 `fpc` 编译控制台 demo、调用 `lazbuild` 编译 LCL GUI。Linux 侧用 `fpc -Mobjfpc -Scghi -O2` 配合仓库内相对搜索路径与独立 `-FU` 单元输出目录验证，详情见 `docs/verification.md`。