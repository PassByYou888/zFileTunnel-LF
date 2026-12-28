# 界面设计说明（zft_studio / zft_server_gui，5.1.0 Flux Workbench）

## 1. 设计目标与知识库基线

- 定位：与 Z 系工具体系统一的跨平台加密文件工作室与服务端控制台。5.1.0 按知识库 UI 前沿技术
  **Z-Studio 2.15 Flux Workbench**（知识库 `91_LAZARUS_UI/LCL/standard-zstudio210.md`）重做主壳，
  替换 5.0.0 仍有差距的「84 px 顶栏 + 228 px 文字侧栏卡」结构：
  - **76 px 图标导航轨 `PnlRail`**：顶部 44×44 渐变品牌瓦片（白色 `Z`）、分组标题、`TZRailButton`
    图标导航（文件 / MCP / 帮助 / 服务端快捷启动），底部主题切换与版本号；选中态为 44×40 圆角渐变瓦片 +
    下方 10.5 px 标签，与 Z-Studio 2.15 主壳一致。
  - **64 px 顶部命令栏 `TopBar`**：左侧页面大标题 + 单行副标题，中部连接信息单行显示，右侧「连接/断开」与刷新按钮；
    不再使用浮在内容之上的渐变横幅。
  - **内容区 `PnlContent`**：保留 5.0 的「双卡片文件区 + 可折叠队列/活动日志」工作流，卡片圆角 18 px、
    文件列表行高提升到 56 px（表头 34 px、36 px 图标瓦片、名称 14 px、列信息 12.5 px），队列行高 44 px。
  - **浅色 / 深色语义令牌**：沿用 `zftstudio.theme.pas` Flux 调色板（浅色白底 + 靛蓝 `#4338CA` + 青绿 `#0D9488`，
    深色 `#0B1120 / #111A2E / #17233C` + `#818CF8` 强调），运行中切换即时重绘。
  - **服务端控制台 `zft_server_gui`**：独立 LCL 程序，采用同一套 76 px 图标轨 + 64 px 顶栏 + 三张圆角卡片
    （共享与安全设置 / 运行状态 / 服务日志），让不熟悉命令行的用户双击即可启动加密服务、复制连接信息并打开
    Web 控制台。
- 视觉与控件：所有可见界面由 `.lfm` 与 `.pas` 成对声明（`zftstudio.main.lfm/.pas`、`zftstudio.login.lfm/.pas`、
  `zftserverguimain.lfm/.pas`），不运行期拼主布局。自绘控件库来自 Z-Studio Suite 工具体系并在本仓库独立命名
  （`ZFTStudio*`）：
  - `zftstudiosurface.pas`：跨平台矢量表面封装（Windows 走 GDI+，Linux/macOS 走 LCL Canvas 回退）；
  - `zftstudiogdiplus.pas` / `zftstudiorender.pas`：Windows GDI+ 双缓冲抗锯齿渲染；
  - `zftstudiouikit.pas`：`TZDialogHeader`、`TZCardPanel`、`TZFlatButton`、`TZPillButton`、`TZRailButton` 等控件；
  - `zftstudiowidgets.pas`：`TFTFileList`、`TFTQueueList`、`TFTCardBoard` 自绘列表/卡片板。
- 图标：`assets/icons/ui/` 72 张 Suite UI 图标（`<name>_{d,l,w}.png` 深/浅/白三态）+ `assets/icons/ic_*`
  16/24 px glyph，随安装包分发；主题切换按控件状态选对应变体。
- 字体：Windows 为 Microsoft YaHei UI / Consolas，Linux 为 Noto Sans CJK SC / WenQuanYi Micro Hei / DejaVu Sans，
  macOS 为 PingFang SC / Helvetica Neue；正文不小于 12 pt，DPI manifest 开启 PerMonitorV2。

## 2. 主窗口布局（`zftstudio.main.lfm`，默认 1360×860，最小 1120×720）

```text
┌ PnlRail (76) ┬ TopBar (64)  文件传输工作台 · 副标题    连接信息      [断开/连接] [刷新] ┐
│ [Z] 品牌瓦片 │────────────────────────────────────────────────────────────────────────────┤
│ 工作台       │ PnlContent: 工具栏 [上传][下载][新建文件夹][重命名][删除][刷新]            │
│ [文件]       │ ┌ CardLocal（本地文件卡）───────┐ ┌ CardRemote（远端服务器卡）─────────┐ │
│ [MCP]        │ │ 路径输入 + 前往 / 上级 / 刷新  │ │ 路径输入 + 前往 / 上级 / 刷新     │ │
│ [帮助]       │ │ TFTFileList（56 px 行高）      │ │ TFTFileList（56 px 行高）         │ │
│ [服务端]     │ └────────────────────────────────┘ └───────────────────────────────────┘ │
│              │ ┌ CardQueue（传输队列）──────────┐ ┌ CardLog（活动日志，自动换行）────┐ │
│ [主题]       │ │ 方向 / 大小 / 进度 / 状态         │ │ 时间戳 + 操作记录                 │ │
│ v5.1.0       │ └────────────────────────────────┘ └───────────────────────────────────┘ │
├──────────────┴────────────────────────────────────────────────────────────────────────────┤
│ PnlStatus (28)：连接状态与提示（左）                                  版本与端点信息（右）│
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

- 主菜单与右键菜单：文件（连接站点、断开、新建远端文件夹、刷新、退出）、编辑（上传/下载、复制、粘贴、全选、
  重命名、删除）、视图（显示传输队列、重置窗口布局、跟随系统/浅色/深色）、工具（MCP 与自动化、校验 SHA-256）、帮助。
  菜单项用 `Tag` 命令号统一分发到工具栏/快捷键同一处理路径。
- 双卡片等分：`PnlDual` 内 `CardLocal`（`alLeft`，50%）与 `CardRemote`（`alClient`），分栏宽度随窗口重算。
- 队列与日志：`CardQueue` 可折叠（折叠时仅保留标题与计数行）；`SplitterQueue` 可拖动调整队列/日志比例；
  宽屏同时显示日志，窄屏自动隐藏日志卡；`MemoLog` 自动换行并带垂直滚动条。
- 页面切换：左侧 `TZRailButton` 的 `BtnNavFiles` / `BtnNavMcp` / `BtnNavHelp` 切换
  `PnlFilesPage` / `PnlMcpPage` / `PnlHelpPage`，顶部标题与副标题同步更新；`BtnLaunchServer` 用
  `ShellExecuteW` 启动同目录 `zft_server_gui.exe`（未安装时给出中文安装提示）。
- MCP 页：`CardMcpState`（协议/地址/鉴权/沙箱/状态与操作按钮）+ `CardMcpTools`（14 个工具双列卡片，
  固定显示 3 整行并支持滚动）+ `CardMcpDoc`（可滚动、可复制的 `mcpServers` 配置块）。

## 3. 服务端控制台（`zftserverguimain.lfm`，默认 1120×760）

- 同一套 76 px 图标轨（服务 / 控制台 / 共享夹 / 主题 / 版本）+ 64 px 顶栏（「服务端控制台」+ 副标题 + `ZFT 5.1.0` 徽标）。
- `CardStart`：共享文件夹路径与「浏览文件夹…」、访问口令（掩码 + 随机生成）、服务端口、Web 端口、只读开关、
  启动后自动打开 Web 控制台开关。
- `CardStatus`：大号状态文本（未启动/服务运行中/已停止）、服务地址 / Web 控制台 / 共享文件夹 / 局域网提示、
  「复制连接信息」「打开 Web 控制台」「停止」「启动服务」。
- `CardLog`：实时展示子进程 `zft_server.exe` 的 UTF-8 输出与启动错误提示；界面不会闪退，端口占用/缺文件均有
  中文引导。
- 子进程以 `--root/--password/--listen/--web/--label/--no-browser/--no-pause` 启动，关闭窗口时自动停止服务。

## 4. 登录窗口（`zftstudio.login.lfm`）

- 独立模态对话框，`TZDialogHeader` 渐变头（标题「连接到服务器」、副标题「zFileTunnel 加密隧道 · 安全传输文件」、
  `ZFT 5.1.0` 徽标）+ `CardBody` 卡片主体；内嵌输入框包在 `TZCardPanel` 圆角壳内。
- 表单：已保存站点 `ComboSites`、服务器地址 `EdtHost`、用户名 `EdtUser`、口令 `EdtPassword`（掩码）、
  `ChkSaveSite`（只保存地址与用户名，不保存口令）；`LblError` 内联报错，不弹系统消息框。
- 操作：`BtnDemo`（启动本地演示服务并自动连接 127.0.0.1:19897）、`BtnCancel`、`BtnLogin`（默认连接）。
- 底部安全说明：「认证会话 · AES-256-CBC + HMAC-SHA256 分块加密 · 路径沙箱」。

## 5. 主题、配色与响应式

- 主题三态：浅色 / 深色 / 跟随系统；`zftstudio.theme.pas` 的 `GZFTPalette` 提供 Flux 调色板，
  `SetThemeMode` 只刷新颜色与图标变体（`d`/`l`/`w`），不重建窗体；主题与窗口尺寸写入 `settings.ini`。
- 响应式断点（`ApplyResponsive`）：
  - 文件页 `ClientWidth < 1240` 进入窄窗布局：隐藏活动日志卡与部分快捷键提示，文件区与队列获得全部宽度；
  - 文件卡宽 `< 440`：`TFTFileList` 隐藏「类型」列（`SizeW = 54`、`TimeW = 92`、`NameW >= 96` 自适应）；
    窄宽下项数标签只显示「N 项」；
  - MCP 页高度 `>= 700` 时工具区固定 286 px（3 整行），配置卡随页面高度伸缩并带滚动条；
  - 登录窗：`BtnCancel` / `BtnLogin` 在窄宽度下保持右对齐与最小点击宽度 104 px。

## 6. 交互路径

1. 启动 `zft_studio.exe` → 登录窗口；填地址/用户名/口令 → 「连接」；或点「启动本地演示」一键起回环服务并登录。
2. 左侧图标轨「文件」：双击文件夹进入；双击本地文件上传、双击远端文件下载；选中后用工具栏或右键执行
   上传、下载、新建文件夹、重命名、删除、校验 SHA-256；`Ctrl+C` / `Ctrl+V` 复制粘贴本地/远端条目；`F5` 刷新。
3. 拖放：系统文件拖进窗口直接上传到当前远端目录（拖放高亮）；右键/菜单支持递归上传/下载目录。
4. 队列与日志：底部 `CardQueue` 显示方向、大小、进度条与完成状态，`CardLog` 记录操作与时间；标题右侧按钮可折叠/展开。
5. 图标轨「MCP」：查看接入状态、14 个工具说明、复制配置；「帮助」查看快速上手与排错；「服务端」拉起图形服务端。
6. 图标轨底部「主题」或菜单「视图」循环三态；菜单「视图 → 重置窗口布局」恢复默认尺寸。
7. 服务端开箱可用：双击 `zft_server_gui.exe` → 确认共享文件夹/口令 → 「启动服务」→ 自动打开 Web 控制台并保持运行；
   或双击 `zft_server.exe` 无参启动「一键本地分享」，控制台中文正常显示并自动打开浏览器。

## 7. 自动演示与截图配方

- 参数：`--smoke`、`--auto`、`--theme=light|dark|system`、`--base=<dir>`、`--log=<file>`、
  `--shot=<png>`、`--shot-login=<png>`、`--shot-mcp=<png>`、`--shot-narrow=<png>`。
- 自动流程共 **49 项**断言（`SMOKE_OK pass=49 fail=0`）：Flux 结构（`TopBar` 64 / `PnlRail` 76 / `TZRailButton`、
  `flux_card_toolbar`、`flux_card_local`、`flux_flat_buttons`、`flux_widget_lists`、`flux_ui_icon_set`）、
  登录校验与重连、连接、本地/远端列表、上传/下载与 SHA-256、目录管理、队列折叠/展开、MCP 页与 14 工具、
  帮助页、深浅主题切换、窄窗 1120×720 响应式、日志与截图输出。
- 服务端 GUI 自检参数：`--auto --shot=<png>`，自动点击启动服务、等待服务运行、抓取客户区截图后停止并退出。
- 截图用 `CaptureFormClient` 只抓单一程序窗体客户区（Windows `PaintTo` + 客户区裁剪；Linux 直接 `PaintTo`），
  无盘符、无机器名、无桌面/其他窗口/鼠标指针。

## 8. 实机截图（Windows x64，smoke 49/0）

- 主窗口 1360×860（浅色 / 深色）：`docs/screenshots/zft_studio_light.png`、`docs/screenshots/zft_studio_dark.png`
- 登录窗口：`docs/screenshots/zft_studio_login_light.png`、`docs/screenshots/zft_studio_login_dark.png`
- MCP 页：`docs/screenshots/zft_studio_mcp_light.png`、`docs/screenshots/zft_studio_mcp_dark.png`
- 窄窗 1120×720：`docs/screenshots/zft_studio_narrow_light.png`、`docs/screenshots/zft_studio_narrow_dark.png`
- 图形服务端控制台（5.1.0 新增，服务运行中）：`docs/screenshots/zft_server_gui.png`

## 9. 已验证与边界

- 已验证：Windows x64（GDI+ 渲染）浅/深主题均 `SMOKE_OK pass=49 fail=0`；服务端 GUI 自动启动子进程并抓到运行中
  日志截图；主窗口、登录窗、MCP 页、窄窗布局经实机目检无重叠/裁切；图标集 72 张随安装包分发。
- Linux 回退渲染使用 LCL Canvas；5.1.0 的界面重构已在 Windows 实机验证，Linux 图形界面以源码同一套 `.lfm/.pas`
  构建（如需 Linux 最新二进制请按 `docs/self-contained-build.md` 在本机 Lazarus GTK2 重新编译）。macOS LCL Cocoa
  实机渲染与 4K 高 DPI 仍为未验证边界（macOS L3 源码级）。