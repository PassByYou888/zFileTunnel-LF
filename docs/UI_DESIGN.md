# 界面设计说明（zft_studio，5.0.0 Flux Workbench）

## 1. 设计目标与知识库基线

- 定位：与 Z 系工具体系一致的跨平台加密文件工作室。5.0.0 按知识库 UI 前沿技术 **Z-Studio 2.15 Flux Workbench**
  与 Z 系桌面工具规范重构全部界面（主窗 + 独立登录窗），替换 4.x 的「青绿自绘风格」：
  - **统一顶栏 `TZDialogHeader`**：84 px 渐变品牌头（Logo 胶囊 + 标题 + 副标题 + 右上角圆形版本徽标 `ZFT 5.0.0`）；
  - **左侧卡片导航 `CardSide`（228 px）**：工作区切换（文件传输 / MCP 自动化 / 帮助与快捷键，胶囊选中态）、
    服务器状态卡（主机、用户、读写状态、当前路径）、快捷键提示、主题切换按钮、底部版本署名；
  - **卡片工具栏 `CardToolbar`**：胶囊按钮（上传 / 下载 / 新建文件夹 / 重命名 / 删除 / 刷新）+ 拖放提示；
  - **双卡片文件区 `PnlDual`**：本地 `CardLocal` / 远端 `CardRemote` 两张独立圆角卡片，内嵌路径输入框与
    `TFTFileList` 自绘列表（图标、名称、大小、类型、修改时间，选中高亮、悬停、列宽自适应）；
  - **底部传输工作区 `PnlQueueDock`**：`CardQueue` 队列卡（方向、大小、进度条、状态）+ `CardLog` 活动日志卡，
    中间 `SplitterQueue` 可拖动分隔，整块可折叠为单行标题；
  - **MCP 页**：`CardMcpState`（协议/地址/鉴权/沙箱/状态与操作按钮）+ `CardMcpTools`（14 个工具双列卡片）+
    `CardMcpDoc`（可复制的 `mcpServers` 配置块）；
  - **帮助页**：`CardHelp` 内 7 张说明卡（快速上手、快捷键、拖放与粘贴、队列、MCP、主题、排错）；
  - **主题**：浅色 / 深色 / 跟随系统三态，`Z-Studio 2.15` Flux 调色板（靛蓝强调色、浅色浅灰蓝底白卡片、
    深色深蓝黑底卡片），运行中切换即时重绘。
- 视觉与控件：所有可见界面由 `.lfm` 与 `.pas` 成对声明（`zftstudio.main.lfm/.pas`、`zftstudio.login.lfm/.pas`），
  不运行期拼布局。自绘控件库来自 Z-Studio Suite 工具体系并在本仓库独立命名（`ZFTStudio*`）：
  - `zftstudiosurface.pas`：跨平台矢量表面封装（Windows 走 GDI+，Linux/macOS 走 LCL Canvas 回退并做 ARGB→TColor 通道转换）；
  - `zftstudiogdiplus.pas` / `zftstudiorender.pas`：Windows GDI+ 双缓冲抗锯齿渲染；
  - `zftstudiouikit.pas`：`TZDialogHeader`、`TZCardPanel`、`TZFlatButton`、`TZPillButton` 等 Flux 控件；
  - `zftstudiowidgets.pas`：`TFTFileList`、`TFTQueueList`、`TFTCardBoard` 自绘列表/卡片板。
- 图标：`assets/icons/ui/` 72 张 Suite UI 图标（`<name>_{d,l,w}.png` 深/浅/白三态）+ `assets/icons/ic_*`
  16/24 px glyph，随安装包分发；主题切换按控件状态选对应变体。
- 字体：Windows 为 Microsoft YaHei UI / Segoe UI，Linux 为 Noto Sans CJK SC / WenQuanYi Micro Hei / DejaVu Sans，
  macOS 为 PingFang SC / Helvetica Neue；正文不小于 12 pt。

## 2. 主窗口布局（`zftstudio.main.lfm`，默认 1280×800）

```text
┌ Header: TZDialogHeader (84)  [Logo] zFileTunnel Studio · 副标题        (ZFT 5.0.0 徽标) ┐
├───────────────────────────┬──────────────────────────────────────────────────────────────┤
│ CardSide (228)            │ CardToolbar (56)  [上传][下载][新建文件夹][重命名][删除][刷新]  │
│  文件传输 / MCP 自动化 /   ├──────────────────────────────┬───────────────────────────────┤
│  帮助与快捷键（胶囊导航）   │ CardLocal（本地文件卡）        │ CardRemote（远端服务器卡）      │
│  服务器状态卡              │  路径输入 + 前往 / 上级 / 刷新  │  路径输入 + 前往 / 上级 / 刷新   │
│  快捷键提示                │  TFTFileList                 │  TFTFileList                  │
│  [切换深色主题]            ├──────────────────────────────┴───────────────────────────────┤
│  MIT License · 5.0.0      │ PnlQueueDock：CardQueue（队列+进度）│ CardLog（活动日志）           │
├───────────────────────────┴──────────────────────────────────────────────────────────────┤
│ PnlStatus：连接状态与提示（左）                                         远端项数/演示信息（右）│
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

- 主菜单与右键菜单：文件（连接站点、断开、新建远端文件夹、刷新、退出）、编辑（上传/下载、复制、粘贴、全选、
  重命名、删除）、视图（显示传输队列、重置窗口布局、跟随系统/浅色/深色）、工具（MCP 与自动化、校验 SHA-256）、帮助。
  菜单项用 `Tag` 命令号统一分发到工具栏/快捷键同一处理路径。
- 双卡片等分：`PnlDual` 内 `CardLocal`（`alLeft`，50%）与 `CardRemote`（`alClient`），分栏宽度随窗口重算。
- 队列与日志：`CardQueue` 可折叠（折叠时仅保留标题与计数行）；`SplitterQueue` 可拖动调整队列/日志比例；
  宽屏同时显示日志，窄屏自动隐藏日志卡。
- 页面切换：侧栏 `BtnNavFiles` / `BtnNavMcp` / `BtnNavHelp` 切换 `PnlFilesPage` / `PnlMcpPage` / `PnlHelpPage`，
  选中项为填充胶囊并带白色图标；`CardMcpTools` 以双列卡片列出 14 个 MCP 工具（`zft_ping`、`zft_list`、
  `zft_stat`、`zft_hash`、`zft_upload`、`zft_download`、`zft_mkdir`、`zft_rename`、`zft_remove`、`zft_upload_tree`、
  `zft_download_tree`、`zft_read_text`、`zft_write_text`、`zft_search`）。

## 3. 登录窗口（`zftstudio.login.lfm`）

- 独立模态对话框，`TZDialogHeader` 渐变头（标题「连接到服务器」、副标题「zFileTunnel 加密隧道 · 安全传输文件」、
  `ZFT 5.0` 徽标）+ `CardBody` 卡片主体；内嵌输入框包在 `TZCardPanel` 圆角壳内。
- 表单：已保存站点 `ComboSites`、服务器地址 `EdtHost`、用户名 `EdtUser`、口令 `EdtPassword`（掩码）、
  `ChkSaveSite`（只保存地址与用户名，不保存口令）；`LblError` 内联报错，不弹系统消息框。
- 操作：`BtnDemo`（启动本地演示服务并自动连接 127.0.0.1:19897）、`BtnCancel`、`BtnLogin`（默认连接）。
- 底部安全说明：「认证会话 · AES-256-CBC + HMAC-SHA256 分块加密 · 路径沙箱」。

## 4. 主题、配色与响应式

- 主题三态：浅色 / 深色 / 跟随系统；`zftstudio.theme.pas` 的 `GZFTPalette` 提供 Flux 调色板，
  `SetThemeMode` 只刷新颜色与图标变体（`d`/`l`/`w`），不重建窗体；主题与窗口尺寸写入 `settings.ini`。
- 响应式断点（`ApplyResponsive`）：
  - `ClientWidth < 1120`：隐藏 `CardLog` 日志卡，文件区与队列获得全部宽度；
  - `CardSide.ClientHeight < 632`：隐藏侧栏快捷键提示并压缩底部主题按钮间距；
  - 文件卡宽 `< 440`：`TFTFileList` 隐藏「类型」列（`SizeW = 54`、`TimeW = 92`、`NameW >= 96` 自适应）；
    窄宽下项数标签只显示「N 项」；
  - 登录窗：`BtnCancel` / `BtnLogin` 在窄宽度下保持右对齐与最小点击宽度 104 px。

## 5. 交互路径

1. 启动 → 登录窗口；填地址/用户名/口令 → 「连接」；或点「启动本地演示」一键起回环服务并登录。
2. 主界面侧栏「文件传输」：双击文件夹进入；双击本地文件上传、双击远端文件下载；选中后用工具栏或右键执行
   上传、下载、新建文件夹、重命名、删除、校验 SHA-256；`Ctrl+C` / `Ctrl+V` 复制粘贴本地/远端条目；`F5` 刷新。
3. 拖放：系统文件拖进窗口直接上传到当前远端目录（拖放高亮）；右键/菜单支持递归上传/下载目录。
4. 队列与日志：底部 `CardQueue` 显示方向、大小、进度条与完成状态，`CardLog` 记录操作与时间；标题右侧按钮可折叠/展开。
5. 侧栏「MCP 自动化」：查看接入状态、14 个工具说明、复制配置；「帮助与快捷键」查看快速上手与排错。
6. 侧栏「切换深色主题」或菜单「视图」循环三态；菜单「视图 → 重置窗口布局」恢复 1280×800。

## 6. 自动演示与截图配方

- 参数：`--smoke`、`--auto`、`--theme=light|dark|system`、`--base=<dir>`、`--log=<file>`、
  `--shot=<png>`、`--shot-login=<png>`、`--shot-mcp=<png>`、`--shot-narrow=<png>`。
- 自动流程共 **49 项**断言（`SMOKE_OK pass=49 fail=0`）：Flux 结构（`flux_header`、`flux_sidebar_card`、
  `flux_card_toolbar`、`flux_card_local`、`flux_flat_buttons`、`flux_widget_lists`、`flux_ui_icon_set`）、
  登录校验与重连、连接、本地/远端列表、上传/下载与 SHA-256、目录管理、队列折叠/展开、MCP 页与 14 工具、
  帮助页、深浅主题切换、窄窗响应式、日志与截图输出。
- 截图用 `CaptureFormClient` 只抓单一程序窗体客户区（Windows `PaintTo` + 客户区裁剪；Linux 直接 `PaintTo`），
  演示本地基准路径清洗为 `demo\stage/`（Linux `demo/stage/`），无盘符、无机器名、无桌面/其他窗口/鼠标指针。

## 7. 实机截图（Windows 与 Linux，smoke 49/0）

- Windows 主窗口 1280×800（浅色 / 深色）：`docs/screenshots/zft_studio_light.png`、`docs/screenshots/zft_studio_dark.png`
- Windows 登录窗口：`docs/screenshots/zft_studio_login_light.png`、`docs/screenshots/zft_studio_login_dark.png`
- Windows MCP 页：`docs/screenshots/zft_studio_mcp_light.png`、`docs/screenshots/zft_studio_mcp_dark.png`
- Windows 窄窗 960×640：`docs/screenshots/zft_studio_narrow_light.png`、`docs/screenshots/zft_studio_narrow_dark.png`
- Linux 主窗口 1280×800：`docs/screenshots/zft_studio_linux_light.png`、`docs/screenshots/zft_studio_linux_dark.png`
- Linux 登录窗口：`docs/screenshots/zft_studio_linux_login_light.png`、`docs/screenshots/zft_studio_linux_login_dark.png`
- Linux MCP 页：`docs/screenshots/zft_studio_linux_mcp_light.png`、`docs/screenshots/zft_studio_linux_mcp_dark.png`
- Linux 窄窗 1000×667：`docs/screenshots/zft_studio_linux_narrow_light.png`、`docs/screenshots/zft_studio_linux_narrow_dark.png`

## 8. 已验证与边界

- 已验证：Windows x64（GDI+ 渲染）与 Linux x86_64 + GTK2 + Xvfb（LCL Canvas 回退）浅/深主题均
  `SMOKE_OK pass=49 fail=0`；图标集 72 张随安装包分发；深色主题无白色滚动条/白块；窄窗不重叠。
- Linux 回退渲染使用 LCL Canvas，Pango 会就个别非 UTF-8 字体名输出警告，不影响文字与图标绘制；
  Windows GDI+ 路径无此告警。macOS LCL Cocoa 实机渲染与 4K 高 DPI 仍为未验证边界（macOS L3 源码级）。