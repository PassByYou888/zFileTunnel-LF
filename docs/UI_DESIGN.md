# 界面设计说明（zft_studio）

## 1. 设计目标与风格

- `zft_studio` 是本仓库的标准 LCL 图形界面，定位为「文件部署与维护工作室」：打开即可连接服务端、对照本地与服务器文件、执行上传/下载并看到进度与日志。
- 第二轮改版后主窗尺寸 1360×920，采用现代扁平卡片风格：圆角卡片、细描边、青绿（Teal/Emerald）强调色、自绘扁平按钮与圆角进度条；浅色主题为浅青灰底 + 纯白卡片，深色主题为墨绿黑底 + 深青卡片，所有可见面板、输入框、列表、按钮与状态条严格跟随主题，不保留灰底系统控件。
- 遵循 Z-Studio 2.10 与知识库 Lazarus/FPC UI 工艺：先 `.lfm` 设计文件 + `.pas` 成对实现，不纯代码拼整页；`Application.Scaled := False`；`TLabel.AutoSize = False`；正文不小于 12pt（`Font.Height = -16`），标题 `-17` / `-23`；不使用 `TStatusBar`，底部状态条用 `TPanel` + `TLabel` 自管配色。
- 页面结构：顶部品牌卡片（Logo 徽标、标题、副标题、流程提示「本地目录 → LingoFuse 加密通道 → 服务器目录」、主题切换按钮）→ 连接与认证卡片 → 左右双栏文件卡片 → 传输进度与日志卡片 → 底部状态条。

## 2. 窗体与控件

设计文件：`demos/zft_studio/zftstudio.main.lfm`；事件与业务：`demos/zft_studio/zftstudio.main.pas`；自绘控件：`demos/zft_studio/zftstudio.controls.pas`；配色：`demos/zft_studio/zftstudio.theme.pas`。

- 自绘控件（均继承标准 LCL `TPanel`，在 `.lfm` 中正常声明并由 `Controls` 属性驱动，不违反「不纯代码拼 UI」）：
  - `TZCard`：圆角卡片，支持 `Radius`、`BorderColor`，用于页头、Logo 徽标、连接卡片、左右文件卡片、路径输入容器、列表容器、传输卡片、状态圆点与按钮底座。
  - `TZFlatButton`：扁平按钮，支持 `FillColor` / `HoverColor` / `DownColor` / `BorderColor` / `TextColor` / `DisabledFill` / `DisabledText` / `CornerRadius`，所有按钮统一为 10px 圆角；主操作「连接」「上传选中文件」「下载选中文件」使用强调色填充，其余使用柔和卡片色。
  - `TZProgressBar`：圆角进度条，`Position` / `Max` / `FillColor` / `BorderColor`，替代系统灰色进度条。
- `PnlHeader`（`TZCard`）：`PnlLogo` + `LblLogo`（圆角徽标「Z」）、`LblBrand`（品牌标题）、`LblSubtitle`（副标题）、`LblFlow`（流程提示）、`BtnTheme`（浅色/深色主题切换）。
- `PnlConnect`（`TZCard`）：左侧强调竖条 `PnlConnectAccent`、标题 `LblConnectTitle`、状态徽章 `PnlConnBadge` + `LblConnState`、四个标签与输入框 `EdtEndpoint` / `EdtApp` / `EdtUser` / `EdtPassword`（口令以 `*` 掩码显示）、`BtnDemoServer`、`BtnDisconnect`、`BtnConnect` 与底部 `LblConnHint`。
- `PnlLocal` / `PnlRemote`（`TZCard`）：左右结构对称，各自包含标题 `LblLocalTitle` / `LblRemoteTitle`、路径输入容器 + `EdtLocalPath` / `EdtRemotePath`、`BtnLocalUp` / `BtnRemoteUp`、`BtnLocalRefresh` / `BtnRemoteRefresh`、列说明 `LblLocalCols` / `LblRemoteCols`（含次级列 `LblLocalColsMeta` / `LblRemoteColsMeta`）、列表容器 + `LstLocal` / `LstRemote`、`BtnUpload` / `BtnDownload` 与底部提示 `LblLocalHint` / `LblRemoteHint`；中间 `PnlGap` 留白。列表仍选用 `TListBox`（`Items` 显示「名称 · 大小/类型 · 修改时间」文本），避免深色主题下 `TStringGrid` 表头残留白底，已在知识库登记为复用 `TListBox`。
- `PnlTransfer`（`TZCard`）：`LblTransferTitle`、`LblProgress`（语义色文字）、`PrgTransfer`（`TZProgressBar`）、`MemoLog`（等宽感日志区，保留最近 400 行）。
- `PnlStatus`（`TPanel`）：`PnlStatusDot`（`TZCard` 圆点）+ `LblStatus`（左，业务状态）与 `LblStatusRight`（右，远端项数与版本），底色使用 `StatusBg`；无 `TStatusBar`。
- `TimerAuto`：仅用于 `--smoke` / `--auto` 自动演示分步推进，非可视。

控件均为知识库台账已登记控件（`TForm`、`TPanel`、`TLabel`、`TButton` 不直接使用、`TEdit`、`TMemo`、`TProgressBar` 不直接使用、`TListBox`、`TTimer`）及其在本工程内的自绘子类 `TZCard` / `TZFlatButton` / `TZProgressBar`。

## 3. 主题配色

`SetZFTTheme(ALight)` 设置全局调色板 `GZFTPalette`，`ApplyTheme` 递归逐控件赋值（卡片/按钮/进度条/输入框/列表/日志/状态条全部覆盖）：

- 浅色：背景 `#F1F6F4`、卡片 `#FFFFFF`、次表面 `#E8F1EE`、描边 `#D3E0DC`、主文字 `#0F2622`、次级文字 `#5A746D`、强调 `#0E9F8A`、强调悬停 `#0B8473`、强调按下 `#096B5E`、柔和强调 `#D9F5EF`、成功 `#15803D`、警告 `#B45309`、危险 `#B91C1C`、输入底 `#F8FBFA`、状态条 `#E9F4F0`。
- 深色：背景 `#0B1312`、卡片 `#121D1B`、次表面 `#0E1816`、描边 `#223733`、主文字 `#E6F4F0`、次级文字 `#8AA8A1`、强调 `#2DD4BF`、强调悬停 `#5EEAD4`、强调按下 `#14B8A6`、柔和强调 `#113F3A`、成功 `#4ADE80`、警告 `#FBBF24`、危险 `#F87171`、输入底 `#0D1715`、状态条 `#0C1614`。
- 切换主题会同时刷新页头、连接卡片、双栏文件卡片、输入框、按钮、进度条、列表、日志与状态条（含 Logo 徽标与 `BtnTheme` 标题：浅色下显示「深色主题」，深色下显示「浅色主题」）。

## 4. 交互路径

1. 启动后默认浅色主题，本地路径为当前工作目录，远端路径显示 `.`；状态栏显示就绪，连接状态徽章为未连接。
2. 连接：填写服务地址、应用、用户、口令，点击「连接」；或点击「启动本地演示」自动在本机起一个 127.0.0.1:19897 的演示服务并连接（演示口令 `zft-local-demo`，仅用于本地体验）。
3. 浏览：双击本地 `LstLocal` 中的文件夹进入目录，双击文件直接上传；双击远端 `LstRemote` 中的文件夹进入，双击文件直接下载到当前本地目录。也可单击选中后使用「上传选中文件」「下载选中文件」。
4. 进度与日志：上传/下载期间圆角进度条更新、`LblProgress` 显示阶段与百分比，`MemoLog` 追加带时间戳的操作记录；完成后状态条显示成功或失败原因，进度文字用语义色区分。
5. 主题：点击右上角「深色主题」/「浅色主题」即时切换全窗配色。

## 5. 自动演示与截图配方

- 参数：`--smoke`（自动演示后退出并写日志）、`--auto`（演示后停留）、`--theme=light|dark`、`--shot=<path.png>`、`--log=<path>`。
- 自动演示在运行目录创建 `zft_studio_demo/local` 与 `zft_studio_demo/server_root/docs` 种子文件，启动进程内 `TFTLFServer`，再用 `TFTClient` 连接回环，完成 `upload_demo.txt` 上传 + 远端 SHA-256 校验、`readme.txt` 下载 + 本地 SHA-256 校验，最后选中结果项并截图。
- 截图使用知识库配方：Windows 下 `SetWindowPos(HWND_TOPMOST)` → `SetForegroundWindow` → 等待约 250ms → `GetClientRect` / `ClientToScreen` → `GetDC(0)` + `BitBlt` 到 `Graphics.TBitmap` → `TPortableNetworkGraphic` 保存 PNG；Unix 下由 `TPortableNetworkGraphic` 复制 Canvas 输出 PNG。抓取的是纯客户区，不包含鼠标指针、标题栏或本机路径。
- Windows 与 Linux 共用同一套 `.lfm` 布局和配色；Linux 底部提示已缩短为「AES-256-CBC + HMAC-SHA256 加密 · 支持断点续传」，确保 GTK2 下不被裁剪。

## 6. 实机截图

- Windows x64：浅色 `docs/screenshots/zft_studio_light.png`、深色 `docs/screenshots/zft_studio_dark.png`（1360×920）。
- Linux x86_64（GTK2 + Xvfb）：浅色 `docs/screenshots/zft_studio_linux_light.png`、深色 `docs/screenshots/zft_studio_linux_dark.png`（1360×920）。
- 以上 4 张均在根 `README.md` / `README_en.md` 的「运行截图与演示」章节直接嵌入。

## 7. 已验证与未验证的界面边界

- 已验证：Windows x64 与 Linux x86_64（GTK2 + Xvfb）下 1360×920 固定窗口浅/深两套主题的完整实机渲染、连接与认证区状态文字、双列表内容与选中项、圆角进度条 100% 状态、日志区多行输出、底部状态条左右文字；`--smoke` 两个平台、两个主题均 6/6 通过。
- 未验证：人工鼠标双击、键盘输入、窗口缩放/高 DPI 缩放、macOS 上 LCL Cocoa/Qt 后端的字体与截图；由于 `Application.Scaled := False`，高 DPI 下不依赖系统缩放，但未在 4K 屏实机确认。