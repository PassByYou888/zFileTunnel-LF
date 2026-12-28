# 自包含构建说明

## 依赖闭包

仓库自带 `dep/lingofuse`、`dep/zNetV2` 与 `dep/zIPC`，不依赖外部 Z 库目录；所有搜索路径都由仓库根目录派生，`.lpi` 与 `pmmake.pms` 中只有相对路径。

- 核心库编译需要 `source/`、`dep/zNetV2/source/`、`dep/zNetV2/source/sec/`、`dep/lingofuse/`。
- include 搜索需要 `dep/zNetV2/source/`（`Z.Define.inc`）、`dep/zIPC/source/`（`Z.IPC.API.pas` 的包含文件）与 `dep/lingofuse/`。
- LCL GUI 需要 Lazarus 的 `lazbuild` 与 FPC 3.2.2；控制台程序可直接用 `fpc`。

## Pascal Make（pmmake）

`demos/pmmake.pms` 使用 `discover '.'` 深度 1 发现 5 个 `.lpr`（`zft_cli`、`zft_server`、`zft_selftest`、`zft_studio`、`zft_mcp`）并生成/矫正 `.lpi`：

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

设置说明：`kinds = lpi`（仓库只有 Lazarus `.lpr`，没有 Delphi `.dpr`，因此无 `.dproj`）；`missing = generate`、`existing = correct`；`unitpath` 包含当前目录、`..\source`、`..\dep`、`..\dep\lingofuse`、`..\dep\zNetV2\source`、`..\dep\zNetV2\source\sec`、`..\dep\zIPC\source`；`output = '..\Binary'`；`intdir = '..\Temp\dcu\${project}'`；`emitpaths = off`、`modes = Debug, Release`、`defaultmode = Release`。

## 为什么每个 demo 目录有一份 Z.Define.inc

`pmmake` 生成的 `.lpi` 只有 `OtherUnitFiles`（`-Fu` 单元搜索路径），没有单独的 include 搜索路径（`-Fi`）。核心单元 `Z.FileTunnel.Crypto.pas` 等通过 `{$I Z.Define.inc}` 引入编译开关，因此在 `lazbuild` 下编译时会报 `Cannot open include file "Z.Define.inc"`。

按 zShell 的成熟做法，在 `demos/zft_server/`、`demos/zft_cli/`、`demos/zft_selftest/`、`demos/zft_studio/`、`demos/zft_mcp/` 各放一份 `Z.Define.inc` 副本（与 `dep/zNetV2/source/Z.Define.inc` 逐字节一致，MD5 `DA6A5FD9DC60344B1DED002E1691243`）。这样不修改第三方单元、不依赖绝对路径，`pmmake --build` 与 `lazbuild` 都能直接编译五个工程。若上游 `Z.Define.inc` 更新，需同步刷新 `dep/zNetV2/source/Z.Define.inc` 与五个 demo 副本。

## 直接使用 fpc 编译控制台程序

```powershell
fpc -Mdelphi -O2 `
  -Fusource -Fudep\zNetV2\source -Fudep\zNetV2\source\sec -Fudep\lingofuse `
  -Fidep\zNetV2\source -Fidep\zIPC\source -Fidep\lingofuse `
  -FU<独立单元输出目录> -FE<输出目录> -o<输出目录>\zft_server.exe demos\zft_server\zft_server.lpr
```

每个程序必须使用独立的 `-FU` 输出目录；多个程序共用同一 `-FU` 时，FPC 3.2.2 可能在 `Z.Core.BigList.inc` 处触发 `Internal error 200510011`。仓库的 `build.ps1` 为每个 demo 分配独立的 `units_<demo>` 目录以规避该问题。

## Web 控制台前端内嵌

Web 控制台源码位于 `web/`（`index.html`、`app.css`、`app.js`、`logo.svg`），不依赖外部 CDN。修改前端后执行：

```powershell
python scripts\embed_web.py
```

脚本把四个文件转成 Pascal 字符串常量写入 `source\Z.FileTunnel.WebAssets.pas`，再重新编译 `zft_server` 即可生效。仓库随附生成后的 `WebAssets.pas`，只编译服务端不需要安装 Python。`scripts/web_smoke.py` 只依赖 Python 标准库，用于对已启动的 `zft_server` 做 35 项接口冒烟测试。

## 一键脚本

`build.ps1` 依次编译四个 demo 到 `-OutDir`（默认 `%TEMP%\zft_build`），并把 `z_ipc_64.dll` 复制到输出目录；`build.cmd` 是对应的双击包装。仓库根的 `scripts/verify-selfcontained.ps1` 检查依赖文件、`.pms`/`.lpi` 路径、include 解析与绝对路径扫描。

Linux 下可用 `fpc -Mobjfpc -Scghi -O2` 直接编译控制台四个 demo（`zft_cli`、`zft_server`、`zft_selftest`、`zft_mcp`）与 LCL GTK2 版 `zft_studio`；需分别指定 `-Fi./demos/<project>`、`-Fu./source`、`-Fu./dep/lingofuse`、`-Fu./dep/zNetV2/source`、`-Fu./dep/zNetV2/source/sec`、`-Fu./dep/zIPC/source` 以及 Lazarus 的 `lcl/units/x86_64-linux/gtk2`、`lcl/units/x86_64-linux`、`components/lazutils/lib/x86_64-linux`、`components/lazutils`，并加上 `-dLCL -dLCLgtk2`；每个工程使用独立 `-FU` 输出目录。

## 安装程序与依赖包

- Windows：`scripts/build_windows_installer.ps1` 将 `Binary/`（或 `%TEMP%\zft_build`）的 6 个 exe（含 `zft_server_gui.exe`）与 `z_ipc_64.dll`、`web/`、`docs/`（含全部截图）、`assets/`（含 `icons/ui/` 72 张 Suite 图标）、`agent-kb/`、`licenses/`、根文档、`deps-manifest.json`、`mcp-config.example.json` 与 `build-info.json` 暂存后，调用 `installers/windows/zFileTunnel-LF.iss` 交给 Inno Setup 6（`ISCC.exe`）生成带向导、中文语言和卸载器的 `zFileTunnel-LF_v5.2.2_windows-x64-setup.exe`，同时生成便携版 `..._windows-x64-portable.zip` 与 `SHA256SUMS-windows-v5.2.2.txt`。安装到 `%LOCALAPPDATA%\Programs\zFileTunnel-LF`（用户级，无需管理员），创建开始菜单/桌面「zFileTunnel Studio」与「zFileTunnel 服务端控制台」等快捷方式，并用 `[Registry] deletekey` 清理旧 PowerShell 安装器遗留的注册表键；`deps-manifest.json` 记录 Windows/Linux 零外部运行时、Linux GTK2 系统库与 macOS L3 构建依赖。
- Linux：把 `out/` 中的 6 个可执行文件与 `installers/linux/install.sh`、`uninstall.sh`、文档、Web 资源与依赖清单打成 `zFileTunnel-LF_v5.2.2_linux-x86_64.tar.gz`；`install.sh` 校验并安装到 `~/.local/opt/zFileTunnel-LF`、创建 `~/.local/bin` 符号链接和桌面入口，同时检测 GTK2 库并给出各发行版安装命令。
- macOS：不提供 Mach-O 安装包（本环境无 macOS 真机/交叉编译），`installers/macos/build_and_install.sh` 在具备 Lazarus/FPC 的 Mac 上本地构建并安装，明确标注 L3 源码级支持。