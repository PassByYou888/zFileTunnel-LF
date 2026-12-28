# 界面设计说明（zft_studio / zft_server_gui / Web 控制台，5.2.3 Flux Workbench）

## 1. 设计目标与知识库基线

- 定位：与 Z 系工具体系统一的跨平台加密文件工作室、服务端控制台与 Web 控制台。5.2.0 在 5.1.0
  「Z-Studio 2.15 Flux Workbench」主壳基础上做整体重设计；5.2.1 修复登录窗焦点、支持粘贴服务端连接摘要并补充中文校验提示；5.2.2 修复 Web 控制台弹窗页脚按钮（「关闭」「知道了」等无回调按钮）报 `b.onClick is not a function` 且弹窗不关闭的问题，并新增真实浏览器点击回归；5.2.3 完成全部界面的真机 UI 验收：Studio 统一使用 Flux Workbench 自绘模态框（`zftstudio.modal.lfm/.pas`，替代系统 InputBox/MessageDlg）、修复帮助页与 MCP 页卡片高度测量过早导致的文字裁剪、补齐帮助页列出的快捷键、点击「服务端」复用并前置已有图形服务端窗口；图形服务端深色主题隐藏系统白滚动条；Web 控制台补空名校验与移动侧栏关闭复位。设计要点：
  - **统一浅色默认**：`zft_studio`、`zft_server_gui` 与 Web 控制台启动均为浅色（`#F2F5FB` 画布 + 白卡 +
    靛紫 `#4F46E5 → #7C3AED` 强调），深色只在会话内由主题按钮临时切换，不再作为启动或跟随系统的默认外观；
  - **统一品牌与控件**：品牌瓦片、导航激活瓦片、主按钮与弹窗头部统一使用靛紫渐变；`TZCardPanel` 圆角 16、
    `TZFlatButton` / `TZRailButton` 渐变与 13.8 px 字号、`TZDialogHeader` 48×48 渐变图标瓦片、新增
    `TZToggleSwitch` 自绘胶囊开关替代原生 `TCheckBox`；
  - **字体失真修复**：Windows GDI+ 离屏 DIB 文本渲染由 `TextRenderingHintClearTypeGridFit` 改为
    `TextRenderingHintAntiAliasGridFit`，避免 ClearType 亚像素混色在自绘表面产生彩边/发虚；界面字体统一
    Microsoft YaHei UI，日志与正文提升到 13–14.8 px，MCP 配置块保留等宽字体；
  - **还原 Z 系工具链视觉**：76 px 图标导航轨 + 顶栏 + 圆角白卡；`zft_server_gui` 重排为 1120×820，
    表单输入放入圆角输入壳，开关与状态详情不再被裁切；Web 控制台从旧青绿自成一派改为同一套靛紫浅色系统。
- 视觉与控件：所有可见界面由 `.lfm` 与 `.pas` 成对声明（`zftstudio.main.lfm/.pas`、`zftstudio.login.lfm/.pas`、
  `zftserverguimain.lfm/.pas`），不运行期拼主布局。自绘控件库来自 Z-Studio Suite 工具体系并在本仓库独立命名
  （`ZFTStudio*`）：
  - `zftstudiosurface.pas`：跨平台矢量表面封装（Windows 走 GDI+，Linux/macOS 走 LCL Canvas 回退）；
  - `zftstudiogdiplus.pas` / `zftstudiorender.pas`：Windows GDI+ 双缓冲抗锯齿渲染与 `AntiAliasGridFit` 文本；
  - `zftstudiouikit.pas`：`TZDialogHeader`、`TZCardPanel`（含 `Gradient`）、`TZFlatButton`、`TZPillButton`、
    `TZRailButton`、`TZToggleSwitch` 等控件；
  - `zftstudiowidgets.pas`：`TFTFileList`、`TFTQueueList`、`TFTCardBoard` 自绘列表/卡片板。
- 图标：`assets/icons/ui/` 72 张 Suite UI 图标（`<name>_{d,l,w}.png` 深/浅/白三态）+ `assets/icons/ic_*`
  16/24 px glyph，随安装包分发；主题切换按控件状态选对应变体。
- 字体：Windows 为 Microsoft YaHei UI / Consolas，Linux 为 Noto Sans CJK SC / WenQuanYi Micro Hei / DejaVu Sans，
  macOS 为 PingFang SC / Helvetica Neue；正文不小于 12 pt，DPI manifest 开启 PerMonitorV2。
- 语义令牌（`zftstudio.theme.pas` 浅色）：`Bg #F2F5FB`、`Surface #FFFFFF`、`SurfaceAlt #F5F7FC`、
  `Border #DFE5F0`、`Text #0F172A`、`TextSoft #374151`、`Muted #64748B`、`Accent #4F46E5`（hover `#4338CA`）、
  `Accent2 #7C3AED`、`Success #16A34A`、`SelectionBg #E8EDFF`；深色仍保留原 Flux 深色调色板供会话内切换。

## 2. 主窗口布局（`zftstudio.main.lfm`，默认 1360×860，最小 1120×720）

```text
┌ PnlRail (76) ┬ TopBar (64)  文件传输工作台 · 副标题    连接信息      [断开/连接] [刷新] ┐
│ [Z] 渐变瓦片 │────────────────────────────────────────────────────────────────────────────┤
│ 工作台       │ PnlContent: 工具栏 [上传][下载][新建文件夹][重命名][删除][刷新]            │
│ [文件]       │ ┌ CardLocal（本地文件卡，圆角 16）┐ ┌ CardRemote（远端服务器卡）───────┐ │
│ [MCP]        │ │ 路径输入 + 前往 / 上级 / 刷新   │ │ 路径输入 + 前往 / 上级 / 刷新     │ │
│ [帮助]       │ │ TFTFileList（60 px 行高/38 表头）│ │ TFTFileList（60 px 行高/38 表头） │ │
│ [服务端]     │ └─────────────────────────────────┘ └──────────────────────────────────┘ │
│              │ ┌ CardQueue（传输队列）──────────┐ ┌ CardLog（活动日志，自动换行）────┐ │
│ [主题]       │ │ 方向 / 大小 / 进度 / 状态         │ │ 时间戳 + 操作记录                 │ │
│ v5.2.3       │ └─────────────────────────────────┘ └──────────────────────────────────┘ │
├──────────────┴────────────────────────────────────────────────────────────────────────────┤
│ PnlStatus (28)：连接状态与提示（左）                                  版本与端点信息（右）│
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

- 顶部：76 px 左侧图标轨（44×44 渐变 Z 品牌瓦片、激活项 46×42 圆角 14 渐变瓦片、24 px 图标、12 px
  粗体标签、底部主题与 `v5.2.3`）；64 px 顶栏左侧标题/副标题、中部连接信息、右侧断开与刷新按钮；28 px 状态条。
- 文件列表 `TFTFileList`：行高 60、表头 38；38×38 图标瓦片、名称 14.8 px 粗体、元信息 12.4 px；选中行为
  圆角 15 的浅靛底 + 左侧 4 px 靛紫指示条；滚动条加宽 4 px。队列 `TFTQueueList` 行高 48、表头 32、
  进度条 7 px、斑马行圆角；MCP/帮助卡片板 `TFTCardBoard` 圆角 14、图标 30 px 柔和瓦片、标题 14.8 px。
- 主菜单与右键菜单：文件（连接站点、断开、新建远端文件夹、刷新、退出）、编辑（上传/下载、复制、粘贴、全选、
  重命名、删除）、视图（显示传输队列、重置窗口布局、浅色/深色）、工具（MCP 与自动化、校验 SHA-256）、帮助。
  菜单项用 `Tag` 命令号统一分发到工具栏/快捷键同一处理路径。
- 双卡片等分：`PnlDual` 内 `CardLocal`（`alLeft`，50%）与 `CardRemote`（`alClient`），分栏宽度随窗口重算。
- 队列与日志：`CardQueue` 可折叠；`SplitterQueue` 可拖动调整比例；宽屏同时显示日志，窄屏自动隐藏日志卡；
  `MemoLog` 使用 Microsoft YaHei UI（不再用等宽字体显示中文）并自动换行；日志路径按 `demo\`、`~`、
  `<应用目录>` 清洗，界面与截图不暴露用户目录/盘符。
- 页面切换：左侧 `TZRailButton` 的 `BtnNavFiles` / `BtnNavMcp` / `BtnNavHelp` 切换
  `PnlFilesPage` / `PnlMcpPage` / `PnlHelpPage`；`BtnLaunchServer` 用 `ShellExecuteW` 启动同目录
  `zft_server_gui.exe`（未安装时给出中文安装提示）。
- MCP 页：`CardMcpState`（协议/地址/鉴权/沙箱/状态与操作按钮）+ `CardMcpTools`（14 个工具双列卡片，
  固定显示 3 整行并支持滚动）+ `CardMcpDoc`（可滚动、可复制的 `mcpServers` 配置块，保留等宽字体）。

## 3. 服务端控制台（`zftserverguimain.lfm`，默认 1120×820）

- 同一套 76 px 图标轨（服务 / 控制台 / 共享夹 / 主题 / 版本 `v5.2.3`）+ 76 px 顶栏（「服务端控制台」+
  副标题 + 紫色胶囊徽标 `ZFT 5.2.3`）。
- `CardStart`（高 240）：共享文件夹路径与「选择文件夹」、访问口令（掩码 + 随机生成）、服务端口、Web 端口；
  输入框嵌在圆角 `PnlHost/PnlUser/PnlPassword` 壳中；只读共享与自动打开 Web 控制台改为 `TZToggleSwitch`
  （宽 360 / 270，文案完整不裁切）。
- `CardStatus`（高 184）：大号状态文本（未启动/服务运行中/已停止）、四行详情（服务地址、Web 控制台、
  共享文件夹、局域网提示，完整显示不裁切）、「复制信息」「打开 Web」「停止」「启动服务」。
- `CardLog`（高 234，随窗口伸缩）：实时展示子进程 `zft_server.exe` 的 UTF-8 输出，YaHei 字体与路径清洗；
  界面不会闪退，端口占用/缺文件均有中文引导，自动演示模式把实际根目录放到临时目录、界面显示 `~\zFileTunnelShare`。
- 子进程以 `--root/--password/--listen/--web/--label/--no-browser/--no-pause` 启动，关闭窗口时自动停止服务。

## 4. 登录窗口（`zftstudio.login.lfm`，480×590）

- 独立模态对话框，`TZDialogHeader`（高 102，48×48 靛紫渐变图标瓦片 + 标题「连接到服务器」+ 副标题
  「zFileTunnel 加密隧道 · 安全传输文件」+ 徽标 `ZFT 5.2.3`）+ `CardBody` 白色圆角 18 卡片。
- 站点选择：`BtnSites` 圆角按钮 + 运行时 `TPopupMenu`（新建连接、已保存站点菜单），替代原生 `TComboBox`；
  服务器地址、用户名、口令分别放入圆角输入壳 `PnlHost/PnlUser/PnlPassword`；`ChkSaveSite` 改为
  `TZToggleSwitch`（紫色胶囊，只保存地址与用户名，不保存口令）；`LblError` 内联报错。
- 操作：`BtnDemo`（启动本地演示服务并自动连接 127.0.0.1:19897，无图标）、`BtnCancel`、`BtnLogin`（默认连接）。
- 5.2.1 登录交互修复：窗口打开时默认焦点在「口令」框（地址与用户名保持已填值），直接粘贴服务端随机口令不会覆盖服务器地址；在地址框或口令框粘贴服务端控制台「复制信息」摘要（`服务地址：… 口令：…`）可自动解析并填入地址与口令；`127.0.0.1` 自动补全 `:9897`；误填 Web 控制台地址（含 `http://…:9898`）、把口令填进地址框、粘贴整段摘要会立即显示中文修正提示；连接中显示「正在连接 …」并临时禁用按钮，口令错误/服务端未启动时显示明确中文错误。
- 底部安全说明：「认证会话 · AES-256-CBC + HMAC-SHA256 分块加密 · 路径沙箱」。

## 5. Web 控制台（`web/index.html`、`app.css`、`app.js` → `source/Z.FileTunnel.WebAssets.pas`）

- 5.2.0 起全量替换旧青绿配色：`--accent #4F46E5`、`--accent-strong #4338CA`、`--accent-2 #7C3AED`，
  蓝灰阴影 `rgba(15,23,42,…)`，圆角 18/12；`color-scheme=light`，`initTheme()` 固定应用浅色。
- 登录页：浅色画布 + 白色圆角卡片 + 靛紫渐变 Logo + 紫色主按钮；顶栏 76 px 白底半透明 sticky，侧栏白卡 +
  激活项浅靛底，统计卡/文件表与桌面 Flux Workbench 一致；客户端下载、新建文件夹、关于与安全等弹窗使用白卡 +
  蓝灰遮罩；页面默认浅色，登录页与侧栏主题按钮仍可会话内切换深色。
- `scripts/embed_web.py` 把 `web/` 打进 Pascal 常量 `Z.FileTunnel.WebAssets.pas`，所以桌面服务端不依赖外部前端文件。

## 6. 主题、配色与响应式

- 启动恒浅色（`FThemeMode := tmLight`，颜色/参数未知时回落浅色；`settings.ini` 不再把深色作为下次启动主题）；
  会话内点击图标轨「主题」或菜单仍可临时切深色并即时重绘，程序重启回到浅色。Web 同理（`initTheme` 固定 `light`）。
- 响应式断点（`ApplyResponsive`）：
  - 文件页 `ClientWidth < 1240` 进入窄窗布局：隐藏活动日志卡与部分快捷键提示，文件区与队列获得全部宽度；
  - 文件卡宽 `< 440`：`TFTFileList` 隐藏「类型」列；窄宽下项数标签只显示「N 项」；
  - MCP 页高度 `>= 700` 时工具区固定 286 px（3 整行），配置卡随页面高度伸缩并带滚动条；
  - 登录窗：`BtnCancel` / `BtnLogin` 在窄宽度下保持右对齐与最小点击宽度 104 px。

## 7. 交互路径

1. 启动 `zft_studio.exe` → 登录窗口；填地址/用户名/口令 → 「连接」；或点「启动本地演示」一键起回环服务并登录。
2. 左侧图标轨「文件」：双击文件夹进入；双击本地文件上传、双击远端文件下载；选中后用工具栏或右键执行
   上传、下载、新建文件夹、重命名、删除、校验 SHA-256；`Ctrl+C` / `Ctrl+V` 复制粘贴；`F5` 刷新。
3. 拖放：系统文件拖进窗口直接上传到当前远端目录；右键/菜单支持递归上传/下载目录。
4. 队列与日志：底部 `CardQueue` 显示方向、大小、进度条与完成状态，`CardLog` 记录操作与时间。
5. 图标轨「MCP」：查看接入状态、14 个工具说明、复制配置；「帮助」查看快速上手与排错；「服务端」拉起图形服务端。
6. 图标轨底部「主题」或菜单「视图」切换浅/深（仅当前会话）；菜单「视图 → 重置窗口布局」恢复默认尺寸。
7. 服务端开箱可用：双击 `zft_server_gui.exe` → 确认共享文件夹/口令 → 「启动服务」→ 自动打开 Web 控制台并保持运行；
   或双击 `zft_server.exe` 无参启动「一键本地分享」，控制台中文正常显示并自动打开浏览器。

## 8. 自动演示与截图配方

- 参数：`--smoke`、`--auto`、`--theme=light|dark|system`、`--base=<dir>`、`--log=<file>`、`--shot=<png>`、`--shot-login=<png>`、`--shot-mcp=<png>`、`--shot-queue=<png>`、`--shot-narrow=<png>`。
- 自动流程共 **58 项**断言（`SMOKE_OK pass=58 fail=0`）：Flux 结构（`TopBar` 64 / `PnlRail` 76 / `TZRailButton`、
  `flux_card_toolbar`、`flux_card_local`、`flux_flat_buttons`、`flux_widget_lists`、`flux_ui_icon_set`）、
  登录校验与重连、连接、本地/远端列表、上传/下载与 SHA-256、目录管理、队列折叠/展开、MCP 页与 14 工具、
  帮助页、主题切换、窄窗 1120×720 响应式、日志清洗与截图输出。
- 服务端 GUI 自检参数：`--auto --shot=<png>`，自动点击启动服务、等待服务运行、抓取客户区截图后停止并退出。
- Web 截图：运行 `zft_server.exe` 后由 Playwright + Edge headless（1440×920）依次截取登录浅/深、主界面浅/深、
  新建文件夹弹窗与下载客户端弹窗。
- 截图用 `CaptureFormClient` 只抓单一程序窗体客户区（Windows `PaintTo` + 客户区裁剪；Linux 直接 `PaintTo`），
  无盘符、无机器名、无桌面/其他窗口/鼠标指针；日志与路径字段做脱敏清洗。

## 9. 实机截图（Windows x64，smoke 58/0）

- 主窗口 1360×860（浅色 / 深色）：`docs/screenshots/zft_studio_light.png`、`docs/screenshots/zft_studio_dark.png`
- 登录窗口：`docs/screenshots/zft_studio_login_light.png`、`docs/screenshots/zft_studio_login_dark.png`
- MCP 页：`docs/screenshots/zft_studio_mcp_light.png`、`docs/screenshots/zft_studio_mcp_dark.png`
- 窄窗 1120×720：`docs/screenshots/zft_studio_narrow_light.png`、`docs/screenshots/zft_studio_narrow_dark.png`
- 图形服务端控制台（5.2.3 重设计，服务运行中）：`docs/screenshots/zft_server_gui.png`
- Web 控制台：`web_login_light.png`、`web_login_dark.png`、`web_console_light.png`、`web_console_dark.png`、
  `web_newfolder_light.png`、`web_clients_light.png`（均在 `docs/screenshots/`）
- Linux 桌面（GTK2 + Xvfb，5.2.2 smoke 58/0）：`zft_studio_linux_light.png`、`zft_studio_linux_dark.png`、`zft_studio_linux_login_light.png`、`zft_studio_linux_login_dark.png`、`zft_studio_linux_mcp_light.png`、`zft_studio_linux_mcp_dark.png`、`zft_studio_linux_narrow_light.png`、`zft_studio_linux_narrow_dark.png`（与 Windows 同一套 `.lfm/.pas` 与自绘控件源码）。

## 10. 已验证与边界

- 已验证：Windows x64（GDI+ `AntiAliasGridFit` 渲染）浅/深主题均 `SMOKE_OK pass=58 fail=0`；服务端 GUI 自动
  启动子进程并抓到运行中日志截图（1120×820，开关/状态卡无裁切、日志 YaHei 清晰）；主窗口、登录窗、MCP 页、
  窄窗布局经实机目检无重叠/裁切；Web 登录/主界面/弹窗 1440×920 实机截图目检统一浅色 Flux 风格；图标集 72 张随安装包分发。
- Linux 回退渲染使用 LCL Canvas；5.2.0 的重设计及 5.2.1 登录修复同时在 Linux x86_64 GTK2 + Xvfb 上实测（浅/深色均 `SMOKE_OK pass=58 fail=0`，8 张 Linux 截图已刷新，登录框密码选框在 GTK 下也已清理）。macOS LCL Cocoa 实机渲染与 4K 高 DPI 仍为未验证边界（macOS L3 源码级）。