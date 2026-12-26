# 界面设计说明（zft_studio，3.0.0）

## 1. 设计目标与风格

- `zft_studio` 是本仓库的标准 LCL 图形界面，定位为「文件部署与维护工作室」：打开即可连接服务端、对照本地与服务器文件、执行上传/下载与管理操作，并看到传输队列、进度与日志。
- 3.0.0 按 2026-12-26 最新 UI 知识库（`91_LAZARUS_UI/LCL/standard-zstudio210.md`、`control-accumulation.md`）**整体重构**：全部使用标准 LCL 控件，完整 `.lfm` 设计文件 + `.pas` 成对实现，不在运行期用 `Create`/`SetBounds` 拼布局；删除旧 `zftstudio.controls.pas` 与所有 `TListBox`、`TPageControl`、`TStatusBar`、原生 `TButton`/`TBitBtn`/`TProgressBar`，改用 `TSpeedButton`、`TEdit`、`TStringGrid`、`TPanel` 自绘细进度条与页面容器，保证浅色/深色主题无白块。
- 主窗 1400×900，现代青绿（Teal/Emerald）配色：浅色主题为浅青灰底 + 纯白卡片 + 青绿强调色；深色主题为墨绿黑底 + 深青卡片 + 亮青绿强调色。所有可见面板、输入框、文件表格、按钮、队列、日志与状态条统一从 `GZFTPalette` 取色并随主题即时刷新。
- 遵循知识库 UI 工艺：`Application.Scaled := False`；正文不小于 12pt，标题更大；字体按平台回退（Windows：Microsoft YaHei UI / Segoe UI + Consolas；Linux：Noto Sans CJK SC / WenQuanYi Micro Hei / DejaVu Sans + DejaVu Sans Mono；macOS：PingFang SC / Helvetica Neue + Menlo / Monaco）。
- 页面结构：顶部品牌栏（「Z」徽标、品牌标题、副标题、顶部连接状态、主题切换按钮）→ 左侧工作区导航（文件传输 / 传输队列与日志 / MCP 与自动化 / 使用说明 + 会话状态卡片）→ 右侧主工作区（连接认证行 + 操作工具栏 → 页面内容 → 底部状态条）。

## 2. 窗体与控件

设计文件：`demos/zft_studio/zftstudio.main.lfm`；事件与业务：`demos/zft_studio/zftstudio.main.pas`；配色：`demos/zft_studio/zftstudio.theme.pas`。

- **顶部 `PnlHeader`**：`PnlMark` + `LblMark`（「Z」徽标）、`LblBrand`、`LblBrandSub`、`LblTopState`（已连接/未连接状态）、`BtnTheme`（浅色/深色主题切换）、分隔线 `PnlHeaderLine`。
- **左侧 `PnlSidebar`**：`LblNavTitle`、四个导航按钮 `BtnNavFiles` / `BtnNavQueue` / `BtnNavMcp` / `BtnNavHelp`（`TSpeedButton`，当前页高亮）、`PnlSideCard` 会话状态卡片（`LblSideCardTitle`、`LblSideCardText` 显示服务端 label、只读、分块大小、用户）。
- **连接与工具栏**：`PnlConnect` 内 `EdtEndpoint` / `EdtUser` / `EdtPassword` 与 `BtnConnect`、`BtnDisconnect`、`BtnDemo`、`BtnRefreshAll`；`PnlToolbar` 内 `BtnUpload`、`BtnDownload`、`BtnMkdir`、`BtnRename`、`BtnDelete`（危险色）、`BtnHash` 与提示 `LblToolHint`。
- **文件传输页 `PnlPageFiles`**：上方 `PnlQueueCard` 标题、说明、`GridQueue`（最近传输，最多 2 行，避免小卡片出现滚动条）、`PnlProgTrack` + `PnlProgFill` 细进度条与 `LblProgress`；下方左右双栏 `PnlLocal` / `PnlRemote`（`TSplitter` 可拖动）：
  - 每栏含标题、项数计数、路径输入 `EdtLocalPath` / `EdtRemotePath`（`TEdit`，回车进入）、「打开 / 上级 / 刷新」按钮、`GridLocal` / `GridRemote`（`TStringGrid`，列为名称/大小/类型/修改时间，`goRowSelect`、`goColSizing`，隐藏滚动条 `ssNone`）、右键菜单 `MenuLocal` / `MenuRemote`。
  - 双击本地文件夹进入、双击文件上传；双击远端文件夹进入、双击文件下载；双击不可执行操作时保持安全无动作。
- **传输队列与日志页 `PnlPageQueue`**：`GridQueueFull`（完整队列，保留滚动条）、日志区 `PnlLog` + `MemoLog`（等宽字体、只读、保留最近 400 行）、`BtnClearQueue`。
- **MCP 与自动化页 `PnlPageMcp`**：`LblMcpTitle` / `LblMcpSub`、`PnlMcpSide`（`LblMcpState` 当前 MCP 端点/工具状态、`BtnCopyMcp` 复制配置、`BtnRefreshMcp` 刷新）、`MemoMcpTools`（9 个工具说明）与 `MemoMcp`（可复制的命令行/配置示例）。
- **使用说明页 `PnlPageHelp`**：`MemoHelp` 列出快捷键、连接步骤、MCP 配置与安全提示。
- **底部状态条 `PnlStatus`**：`LblStatus`（左，业务状态）与 `LblStatusRight`（右，远端项数与版本），底色使用状态条配色，不使用原生 `TStatusBar`。
- **`TimerAuto`**：仅用于 `--smoke` / `--auto` 自动演示分步推进，非可视。

主题由 `ApplyThemeTo` 按控件 `Tag` 语义批量着色（Label 100 主文字 / 101 次级 / 102 强调 / 103 成功 / 104 警告 / 105 危险 / 106 白字；Panel 102 页头 / 103 状态条 / 104 强调 / 106 背景 / 107 描边 / 108 次表面 / 109 卡片 / 140 柔和强调 / 141 次表面 / 150 进度轨道 / 151 进度填充；按钮 120 强调主按钮 / 123 柔和按钮 / 124 危险按钮 / 其余为普通按钮）。`TSpeedButton` 使用 `Transparent = False; Flat = True;` + 显式 `Color`/`Font.Color`，规避原生 `TButton` 在 Win32 深色主题忽略 `Color` 留下白块，以及 `TBitBtn` 自绘文字异常的问题。导航按钮根据 `Sender` 身份而不是 `Tag` 切换页面，避免 `Tag` 与主题 `Tag` 冲突。

## 3. 主题配色

`SetZFTTheme(ALight)` 设置全局调色板 `GZFTPalette`，`ApplyThemeTo` 递归应用：

- 浅色：背景 `#F4F8F7`、卡片 `#FFFFFF`、次表面 `#EEF5F3`、描边 `#D6E2DE`、主文字 `#112824`、次级文字 `#5C746E`、强调 `#0D9488`、强调悬停 `#0F766E`、强调按下 `#115E59`、柔和强调 `#DDF7F2`、成功 `#15803D`、警告 `#B45309`、危险 `#B91C1C`、输入底 `#F8FCFB`、网格线 `#E2ECE9`、状态条 `#EEF6F3`、选中行 `#D1F0E9`、交替行 `#F8FBFA`、按钮底 `#EDF6F3`、按钮文字 `#16342E`。
- 深色：背景 `#091110`、卡片 `#101B19`、次表面 `#152320`、页头 `#0D1715`、描边 `#233934`、主文字 `#E8F4F0`、次级文字 `#8DA9A2`、强调 `#2DD4BF`、强调悬停 `#5EEAD4`、强调按下 `#14B8A6`、柔和强调 `#113F3A`、成功 `#4ADE80`、警告 `#FBBF24`、危险 `#F87171`、输入底 `#0B1513`、网格线 `#213430`、状态条 `#0A1412`、选中行 `#164F48`、交替行 `#0D1816`、按钮底 `#152522`、按钮文字 `#E0F0EB`。
- 切换主题会同时刷新页头、导航、连接区、工具栏、文件表格表头/单元格/选中行、队列、进度条、日志、MCP/帮助文本与状态条；`BtnTheme` 标题在「深色主题」/「浅色主题」间切换。

## 4. 交互路径

1. 启动后默认浅色主题，本地路径为当前工作目录，远端路径显示 `.`；顶部状态为未连接，底部显示就绪。
2. 连接：填写服务地址、用户、口令，点击「连接」；或点击「启动本地演示」在本机起 127.0.0.1:19897 回环服务并自动连接（演示口令 `zft-local-demo`，仅用于本地体验）。「断开」断开当前会话；「刷新全部」刷新本地与远端。
3. 文件操作：双击本地文件夹进入、双击本地文件上传；双击远端文件夹进入、双击远端文件下载；单击选中后可用工具栏或右键菜单执行上传/下载/新建文件夹/重命名/删除/校验 SHA-256。
4. 进度与队列：上传/下载在队列中写入记录，细进度条 `PnlProgFill.Width := (PnlProgTrack.ClientWidth * Pct) div 100` 推进，`LblProgress` 显示阶段与百分比，`MemoLog` 追加带时间戳日志；完成后状态条显示结果。
5. 工作区导航：点击左侧四个按钮切换「文件传输」「传输队列与日志」「MCP 与自动化」「使用说明」，当前项高亮；点击「深色主题/浅色主题」即时切换全窗配色。

## 5. 自动演示与截图配方

- 参数：`--smoke`（自动演示后退出并写日志）、`--auto`（演示后停留）、`--theme=light|dark`、`--shot=<path.png>`、`--log=<path>`。
- 自动演示在运行目录创建 `zft_studio_demo/local` 与 `zft_studio_demo/server_root/docs` 种子文件，启动进程内 `TFTLFServer`，用 `TFTClient` 连接回环，完成上传/下载与 SHA-256 校验、远端 mkdir/rename/hash/remove、MCP 页面可见、队列页面可见、主题切换并截图；共 10 项断言。
- 截图使用知识库配方：Windows 下 `SetWindowPos(HWND_TOPMOST)` → `SetForegroundWindow` → 等待约 250ms → `GetClientRect` / `ClientToScreen` → `GetDC(0)` + `BitBlt` 到 `Graphics.TBitmap` → `TPortableNetworkGraphic` 保存 PNG；Unix 下由 `TPortableNetworkGraphic` 复制 Canvas 输出 PNG。抓取的是纯客户区，不包含鼠标指针、标题栏或本机路径。
- Windows 与 Linux 共用同一套 `.lfm` 布局和配色；Linux GTK2 下文件表格显式 `ScrollBars = ssNone`，避免出现灰色滚动条破坏深色主题一致性。

## 6. 实机截图

- Windows x64：浅色 `docs/screenshots/zft_studio_light.png`、深色 `docs/screenshots/zft_studio_dark.png`（1400×900）。
- Linux x86_64（GTK2 + Xvfb）：浅色 `docs/screenshots/zft_studio_linux_light.png`、深色 `docs/screenshots/zft_studio_linux_dark.png`（1400×900）。
- 以上 4 张均在根 `README.md` / `README_en.md` 的「运行截图与演示」章节直接嵌入。

## 7. 已验证与未验证的界面边界

- 已验证：Windows x64 与 Linux x86_64（GTK2 + Xvfb）下 1400×900 窗口浅/深两套主题的完整实机渲染、连接认证区、双栏文件表格、最近传输队列、细进度条、日志/状态条、MCP 页与队列页可见性；`--smoke` 两个平台、两个主题均 `SMOKE_OK pass=10 fail=0`；人工目检确认无 ListBox、无深色白块、无表格滚动条（主文件页）、按钮/删除按钮/进度条配色一致。
- 未验证：人工鼠标双击/键盘输入全路径、窗口缩放/高 DPI 缩放、macOS 上 LCL Cocoa/Qt 后端的字体与截图；由于 `Application.Scaled := False`，高 DPI 下不依赖系统缩放，但未在 4K 屏实机确认。