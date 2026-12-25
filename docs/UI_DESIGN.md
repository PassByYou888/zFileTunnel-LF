# 界面设计说明（zft_studio）

## 1. 设计目标与风格

- `zft_studio` 是本仓库唯一的标准 LCL 图形界面，定位为「文件部署与维护工作室」：打开即可连接服务端、对照本地与服务器文件、执行上传/下载并看到进度与日志。
- 主窗尺寸 1280×880，青色/祖母绿强调色，与同系 zShell 的蓝色工作室明显区分；浅色主题为白底浅青灰卡片，深色主题为墨绿黑底，所有可见面板、输入框、列表与日志区统一跟随主题。
- 遵循 Z-Studio 2.10 与知识库 Lazarus/FPC UI 工艺：先 `.lfm` 设计文件 + `.pas` 成对实现，不纯代码拼整页；`Application.Scaled := False`；`TLabel.AutoSize = False`；正文 `Font.Height = -16`（≥12pt），标题 `-17` / `-23`，次级提示 `-13` / `-14`；不使用 `TStatusBar`，底部用 `TPanel` + `TLabel` 自管配色。

## 2. 窗体与控件

设计文件：`demos/zft_studio/zftstudio.main.lfm`；事件与业务：`demos/zft_studio/zftstudio.main.pas`；配色：`demos/zft_studio/zftstudio.theme.pas`。

- `PnlHeader`（顶部页头）：`LblBrand`（品牌标题，`-23`）、`LblSubtitle`（副标题，说明 LingoFuse 加密文件隧道）、`LblFlow`（流程提示：本地目录 → LingoFuse 加密通道 → 服务器目录）、`BtnTheme`（浅色/深色主题切换，104×32 风格）。
- `PnlConnect`（连接与认证卡片）：`LblConnectTitle`、`LblConnState`、四个标签与输入框 `EdtEndpoint` / `EdtApp` / `EdtUser` / `EdtPassword`（口令以 `*` 掩码显示）、`BtnConnect`、`BtnDisconnect`、`BtnDemoServer`（启动本地演示）、底部 `LblConnHint` 说明认证与加密。
- `PnlLists`（中部双栏）：左侧 `PnlLocal` 含标题、路径输入框 `EdtLocalPath`、`BtnLocalUp`、`BtnLocalRefresh`、列说明 `LblLocalCols`、`LstLocal`、`BtnUpload`、`LblLocalHint`；右侧 `PnlRemote` 结构对称，含 `EdtRemotePath`、`BtnRemoteUp`、`BtnRemoteRefresh`、`LblRemoteCols`、`LstRemote`、`BtnDownload`、`LblRemoteHint`；中间 `PnlGap` 作留白分隔。列表选用 `TListBox`（通过 `Items` 显示「名称 · 大小/类型 · 修改时间」文本），避免深色主题下 `TStringGrid` 表头残留白底，已在知识库 `control-accumulation.md` 登记为复用 `TListBox`。
- `PnlTransfer`（传输与日志）：`LblTransferTitle`、`LblProgress`（语义色文字）、`PrgTransfer`（进度条）、`MemoLog`（等宽感日志区，保留最近 400 行）。
- `PnlStatus`（底部状态栏）：`LblStatus`（左，业务状态）与 `LblStatusRight`（右，远端项数与版本），底色使用 `StatusBg`；无 `TStatusBar`。
- `TimerAuto`：仅用于 `--smoke` / `--auto` 自动演示分步推进，非可视。

全部控件均为知识库台账已登记控件（`TForm`、`TPanel`、`TLabel`、`TButton`、`TEdit`、`TMemo`、`TProgressBar`、`TListBox`、`TTimer`），本轮无新增首次使用控件。

## 3. 主题配色

`SetZFTTheme(ALight)` 设置全局调色板 `GZFTPalette`，`ApplyTheme` 逐控件赋值：

- 浅色：背景 `#F0F6F4`、卡片 `#FFFFFF`、主文字 `#142622`、次级文字 `#4E6862`、强调 `#0D9488`、成功 `#15803D`、警告 `#B45309`、危险 `#B91C1C`、输入底 `#FCFFFE`。
- 深色：背景 `#0E1615`、卡片 `#172220`、主文字 `#ECF6F3`、次级文字 `#94ACA6`、强调 `#2DD4BF`、成功 `#4ADE80`、警告 `#FBBF24`、危险 `#F87171`、输入底 `#0D1514`、状态条 `#0C1413`。
- 切换主题会同时刷新输入框、列表、日志、状态文字与 `BtnTheme` 标题（浅色下显示「深色主题」，深色下显示「浅色主题」）。

## 4. 交互路径

1. 启动后默认浅色主题，本地路径为当前工作目录，远端路径显示 `.`；状态栏显示就绪。
2. 连接：填写服务地址、应用、用户、口令，点击「连接」；或点击「启动本地演示」自动在本机起一个 127.0.0.1:19897 的演示服务并连接（演示口令 `zft-local-demo`，仅用于本地体验）。
3. 浏览：双击本地 `LstLocal` 中的文件夹进入目录，双击文件直接上传；双击远端 `LstRemote` 中的文件夹进入，双击文件直接下载到当前本地目录。也可单击选中后使用「上传选中文件」「下载选中文件」。
4. 进度与日志：上传/下载期间进度条更新、`LblProgress` 显示阶段与百分比，`MemoLog` 追加带时间戳的操作记录；完成后状态条显示成功或失败原因，进度文字用语义色区分。
5. 主题：点击右上角「深色主题」/「浅色主题」即时切换全窗配色。

## 5. 自动演示与截图配方

- 参数：`--smoke`（自动演示后退出并写日志）、`--auto`（演示后停留）、`--theme=light|dark`、`--shot=<path.png>`、`--log=<path>`。
- 自动演示在临时工作目录创建 `zft_studio_demo/local` 与 `zft_studio_demo/server_root/docs` 种子文件，启动进程内 `TFTLFServer`，再用 `TFTClient` 连接回环，完成 `upload_demo.txt` 上传 + 远端 SHA-256 校验、`readme.txt` 下载 + 本地 SHA-256 校验，最后选中结果项并截图。
- 截图使用知识库配方：`SetWindowPos(HWND_TOPMOST)` → `SetForegroundWindow` → 等待约 250ms → `GetClientRect` / `ClientToScreen` → `GetDC(0)` + `BitBlt` 到 `Graphics.TBitmap` → `TPortableNetworkGraphic` 保存 PNG；抓取的是纯客户区，不包含鼠标指针、标题栏或本机路径。

## 6. 实机截图

浅色主题（`zft_studio.exe --smoke --theme=light`）与深色主题（`--theme=dark`）的截图位于 `docs/screenshots/zft_studio_light.png` 与 `docs/screenshots/zft_studio_dark.png`，并在根 `README.md` / `README_en.md` 的「运行截图与演示」章节直接嵌入。

## 7. 已验证与未验证的界面边界

- 已验证：1280×880 固定窗口下浅/深两套主题的完整实机渲染、连接与认证区状态文字、双列表内容与选中项、进度条 100% 状态、日志区多行输出、底部状态条左右文字；`--smoke` 两个主题均 6/6 通过。
- 未验证：人工鼠标双击、键盘输入、窗口缩放/高 DPI 缩放、本地化以外的字体缺失场景；由于 `Application.Scaled := False`，高 DPI 下不依赖系统缩放，但未在 4K 屏实机确认。