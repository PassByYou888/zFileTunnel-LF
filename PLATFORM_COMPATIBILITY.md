# 平台兼容性

本文件只记录实际验证过的平台与明确未验证的边界，不把未测平台写成可用。当前版本 5.0.0。

## 兼容级别定义

- **L1（实机验证）**：该平台真实编译并运行了对应组件，测试结果可复现。
- **L2（交叉编译或构建链验证）**：能产出目标平台二进制，但未在目标系统真实运行。
- **L3（源码级适配）**：代码中已按目标平台做条件编译/路径适配，但未编译、未运行。

## 已验证（L1）

- **Windows x64 + Lazarus/FPC 3.2.2（Delphi 模式）**：五个 demo（`zft_cli`、`zft_server`、`zft_selftest`、`zft_studio`、`zft_mcp`）通过 `pmmake --build --mode=Release` 与 `lazbuild` 编译；`zft_selftest.exe` 运行 `RESULT pass=63 fail=0`；`zft_server.exe` + `zft_cli.exe` 跨进程真实网络回环完成中文目录/中文带空格文件名上传、下载、哈希校验、重命名与递归删除；`scripts\web_smoke.py` 实测 `RESULT pass=35 fail=0`；`scripts\mcp_smoke.py` 实测 `MCP_SMOKE_OK pass=50 fail=0`（14 工具 + HTTP + stdio + 只读 + 中文路径 + 递归树/文本/搜索）；`scripts\test_agenthub_e2e.py` 对接真实 Z-AgentHub 实测 `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`；`zft_studio.exe --smoke --auto` 在浅色和深色主题下均 `SMOKE_OK pass=49 fail=0`（Flux Workbench 结构、登录、传输、队列、MCP 14 工具、帮助、主题与 1000×640 窄窗），产出 1280×800 主窗、登录、MCP 与窄窗真实客户区截图；Windows Inno Setup 6 安装器 `/VERYSILENT` 静默安装（5 exe + `z_ipc_64.dll` + `assets/` + `agent-kb/`）、开始菜单/桌面快捷方式、卸载注册表项、已安装 `zft_selftest` 63/0 与已安装 `zft_studio --smoke` 49/0 及卸载清理均实测通过。
- **Linux x86_64 + FPC 3.2.2（Delphi 模式）+ GTK2/Xvfb**：服务端、命令行、MCP、自测、LCL 图形界面与 Web 控制台全部编译运行。`zft_selftest` 为 `RESULT pass=63 fail=0`；`zft_studio` 在 `Xvfb` + `-dLCL -dLCLgtk2` 下浅色/深色各 `SMOKE_OK pass=49 fail=0`（Flux Workbench 结构、登录、传输、MCP、帮助、主题、窄窗；头部经 LCL 字体缩放为 88 px 并在 84–96 px 区间通过），产出 1280×800 主窗、登录、MCP 与 1000×640 窄窗截图；`scripts/web_smoke.py` 实测 `RESULT pass=35 fail=0`；`scripts/mcp_smoke.py` 实测 `MCP_SMOKE_OK pass=50 fail=0`；`zft_server` + `zft_cli` 完成中文路径 `mkdir/upload/hash/ls/download/mv/rm` 全流程且下载文件 `cmp` 一致；Linux 安装包 `install.sh` 的安装、GTK2 依赖检测、带 PNG 图标的桌面入口、`assets/` 与 `agent-kb/` 安装以及 `uninstall.sh` 卸载均实测通过。

## Linux 构建要点

- 控制台 demo 的 `uses` 首位需要 `{$IFDEF UNIX}cthreads,{$ENDIF}`；`zft_studio.lpr` 也已加入该条件单元，否则 GTK2 线程初始化会导致启动异常。
- `Z.FileTunnel.Protocol.pas` 在非 Windows 平台的 `uses` 中加入 `cwstring`，并在 `initialization` 中执行 `SetMultiByteConversionCodePage(CP_UTF8)` 与 `DefaultSystemCodePage := CP_UTF8`；否则原生 AnsiString 与 UTF-8 互转会丢失中文。Windows 分支保持为空，不改变系统 ANSI 代码页行为。
- `zft_mcp` 在 Windows 下通过 `SetTextCodePage(Input, CP_UTF8)` 让 stdio 管道按 UTF-8 读取输入行，JSON 解析边界显式标记 UTF-8，不修改全局 `DefaultSystemCodePage`，避免破坏 LingoFuse/TDFE 的原生字符串编码。
- Web 控制台与 MCP HTTP 依赖 FPC 3.2.2 随附的 `fphttpserver` 与 `fcl-json`，不依赖额外系统库；LCL GTK2 图形界面需要系统已安装 GTK2 与 X11（无显示器时可用 Xvfb），安装脚本会检测这些库并给出各发行版安装命令。
- 图形界面截图使用 `ZFTStudioSurface` 抓取窗体客户区：Windows 对 GDI+ 合成位图抓取，Linux 对 LCL 画布抓取，只抓程序窗口自身；Flux Workbench 的文件列表使用自绘 `TFTFileList`/`TFTQueueList`，不依赖 LCL `TStringGrid`，避免 GTK2 浅/深色主题下出现突兀的灰色滚动条，并以 `ZColorToLCL` 做 ARGB→TColor 通道交换使 Linux 强调色与 Windows 一致。
- Windows 图标通过 `demos/zft_studio/zft_studio.rc` 与 `zft_studio.res` 在链接时嵌入（`{$IFDEF MSWINDOWS}{$R 'zft_studio.res'}{$ENDIF}`）；Linux 使用 `assets/zft_icon_256.png` 作为桌面入口图标；macOS 安装脚本使用 `assets/zft.icns`。

## 未验证平台

- **macOS（当前 L3，源码级适配）**：`zft_studio` 已为 `DARWIN` 准备系统字体回退（PingFang SC / Helvetica Neue / Menlo / Monaco）与 Unix 截图分支；路径沙箱、符号链接检查与控制台程序走 POSIX 分支；Lazarus 工程可在 macOS 的 Lazarus 中打开并编译 Cocoa/Qt 任一 LCL 后端，`installers/macos/build_and_install.sh` 提供本机构建、带 `zft.icns` 的 `zFileTunnel Studio.app` 打包与用户级安装脚本（含 `assets/` 与 `agent-kb/`）。但本仓库当前没有 macOS 真机或 macOS 交叉编译工具链，**未编译、未运行**，因此不宣称 macOS 已通过验证，也不提供 Mach-O 安装包。首次在 macOS 上构建时请重点复核：LCL 后端（Cocoa 或 Qt）下的字体、`TPortableNetworkGraphic` 截图尺寸、`.app` 图标显示以及 `--smoke` 结果。
- **Delphi**：源码按 `{$DEFINE FPC_DELPHI_MODE}` 与 `Z.Define.inc` 的 Z 系兼容风格编写，但本轮未用 Delphi 编译器实测；LCL 图形界面本身属于 Lazarus 工程。
- **其他架构**：ARM64 Linux、arm64 macOS 均未验证；Web 控制台、MCP 与核心库理论上不依赖架构，但未实机确认。

## 编译器与工具链

已验证工具链为 Lazarus/FPC 3.2.2（x86_64-win64、x86_64-linux）与随仓 `dep/`；`pmmake` 用于生成/矫正五个 Lazarus `.lpi`（仓库无 `.dpr`，因此没有 `.dproj`）。`build.ps1` 可直接调用 `fpc` 编译控制台 demo、调用 `lazbuild` 编译 LCL GUI。Linux 侧用 `fpc -Mobjfpc -Scghi -O2` 配合仓库内相对搜索路径与独立 `-FU` 单元输出目录验证，详情见 `docs/verification.md`。Windows 安装程序由 `scripts/build_windows_installer.ps1` 调用 Inno Setup 6 的 `ISCC.exe` 编译 `installers/windows/zFileTunnel-LF.iss` 生成安装器。