# 界面设计说明（zft_studio，4.0.0）

## 1. 设计目标与参考

- 定位：成熟 FTP 客户端形态的跨平台加密文件工作室 —— 启动弹独立登录对话框，进入后直接看到
  「本地 ↔ 服务器」双栏、顶部操作工具栏、可折叠的传输队列与日志。
- 4.0.0 按 2026-12-26 最新 UI 知识库与产品规范重构，参考 FileZilla（双栏 + 底部传输队列）、
  WinSCP Commander（工具栏 + 双面板 + 状态栏）、Cyberduck（简洁连接对话框）、ForkLift（双栏与拖放）：
  - **去掉侧边导航**，主视区全部让给文件双栏；
  - **登录改为独立对话框 `FormZFLogin`**（站点下拉、地址、用户名、口令、保存站点、本地演示）；
  - **窗口可自由缩放**，默认 1280×800，最小实测 936×640；响应式隐藏非关键信息；
  - **主题三态**（跟随系统 / 浅色 / 深色），运行中即时切换不重建窗口；
  - 所有控件均在 `.lfm` 中声明、`.pas` 中绑定事件，禁止运行期用 `Create` 拼布局。
- 视觉：青绿（Teal/Emerald）强调色。浅色为浅青灰底 + 白卡片；深色为墨绿黑底 + 深青卡片。
  正文 `Font.Height = -13`（高密度 LCL 工具允许），表格行高 30，按钮同类等宽等距。
- 不变量：`Application.Scaled := False`；文件表隐藏原生滚动条（`ssNone`）避免深色白条；
  字体按平台回退（Windows：Microsoft YaHei UI / Segoe UI + Consolas；Linux：Noto Sans CJK SC /
  WenQuanYi Micro Hei / DejaVu Sans；macOS：PingFang SC / Helvetica Neue + Menlo）。

## 2. 主窗口布局（`zftstudio.main.lfm`）

```text
┌ PnlHeader (64) ─────────────────────────────────────────────────────────┐
│ [Logo] zFileTunnel / LF 加密文件隧道 · 4.0  [连接状态卡] [MCP][帮助][主题][连接] │
├ PnlToolbar (52) ────────────────────────────────────────────────────────┤
│ [上传][下载][新建文件夹][重命名][删除] | [刷新]   快捷键提示（宽屏显示）        │
├ PnlWorkspace ───────────────────────────────────────────────────────────┤
│ PnlFilesPage:                                                           │
│   ┌ 左：本地目录 ─────────────┐ ┌ 右：服务器目录 ────────────────────┐   │
│   │ 路径栏 + 打开/上级/刷新    │ │ 路径栏 + 打开/上级/刷新              │   │
│   │ TStringGrid（名称/大小/    │ │ TStringGrid（名称/大小/类型/修改时间）│   │
│   │ 类型/修改时间）            │ │                                     │   │
│   └───────────────────────────┘ └─────────────────────────────────────┘   │
│   ┌ PnlQueueDock（可折叠）: 传输队列 + 进度条 + 日志（宽屏显示） ─────────┐   │
│   └──────────────────────────────────────────────────────────────────────┘   │
├ PnlStatus (30)：LblStatus（业务状态） / LblStatusRight（连接与远端项数）   │
└─────────────────────────────────────────────────────────────────────────┘
```

- **顶部品牌栏**：`ImgLogo`（PNG 应用图标）、`LblBrand`、`LblBrandSub`、连接状态卡
  （`LblConnDot`、`LblConnHost`、`LblConnDetail`）、`BtnHeaderMcp`、`BtnHelp`、`BtnTheme`、`BtnConnect`。
- **工具栏**：`BtnUpload`、`BtnDownload`、`BtnMkdir`、`BtnRename`、`BtnDelete`（危险色）、
  `BtnRefreshAll`、`LblShortcutHint`。
- **主菜单**：文件（连接站点、断开、新建远端文件夹、刷新、退出）、编辑（上传/下载、复制、粘贴、
  全选、重命名、删除）、视图（显示传输队列、重置窗口布局、跟随系统/浅色/深色主题）、
  工具（MCP 与自动化、校验远端 SHA-256）、帮助。
- **文件双栏**：`PnlLocal` / `PnlRemote`，各含路径 `TEdit`、按钮与 `TStringGrid`；中间 `TSplitter`；
  拖动时双栏等分（`PnlLocal.Width := Max(280, (Parent.ClientWidth - Splitter.Width) div 2)`）。
  文件名列自适应，修改时间宽列 `yyyy-mm-dd hh:nn`、窄列 `mm-dd hh:nn`。
- **传输队列与日志**：`PnlQueueDock` 可折叠（折叠高度 38）；含 `GridQueue`、进度轨道/填充、日志框
  `MemoLog`（等宽、只读、保留最近 400 行）。
- **页面切换**：点击 `MCP` / `帮助` 切换到 `PnlMcpPage` / `PnlHelpPage`，顶部有「← 返回文件」；
  MCP 页展示接入状态、14 个工具说明与可复制配置。

## 3. 登录对话框（`zftstudio.login.lfm`）

- 尺寸 464×528，独立模态对话框；顶部品牌横幅（Logo + 标题 + 副标题）。
- 表单：已保存站点 `ComboSites`、服务器地址 `EdtHost`（提示 `地址:端口`）、用户名 `EdtUser`、
  口令 `EdtPassword`（掩码）、`ChkSaveSite`（明确不保存口令）。
- 操作：`BtnDemo`（启动本地演示）、`BtnCancel`、`BtnLogin`（默认连接）；底部安全说明
  「认证会话 · AES-256-CBC + HMAC-SHA256 分块加密 · 路径沙箱」。
- 回车提交登录；错误信息内联显示在 `LblError`，不弹系统消息框。

## 4. 主题与响应式

- 主题三态：`跟随系统` / `浅色` / `深色`，由 `zftstudio.theme.pas` 的 `GZFTPalette` 提供调色板；
  `ApplyThemeTo` 按控件 `Tag` 语义批量着色，运行中切换只刷新颜色和 PNG glyph，不重建窗口。
- 响应式断点（`ApplyResponsive`）：
  - `ClientWidth < 1120`：隐藏队列内日志框和工具栏快捷键提示；
  - `ClientWidth < 1000`：隐藏连接卡第二行说明并压缩连接卡宽度；
  - 任意宽度：双栏等分（最小 280），表格列宽自适应。
- 主题切换与窗口尺寸、队列折叠状态写入 `settings.ini`，下次启动恢复。

## 5. 交互路径

1. 启动 → 登录对话框；填地址/用户/口令 → 「连接」；或「启动本地演示」一键起回环服务并登录。
2. 主界面双击文件夹进入；双击本地文件上传、双击远端文件下载；选中后可用工具栏/右键菜单执行
   上传、下载、新建文件夹、重命名、删除、复制、粘贴（`Ctrl+C` / `Ctrl+V`）、校验 SHA-256；
   `F5` 刷新。
3. 拖放：把系统文件拖进窗口直接上传到当前远端目录；界面显示拖放高亮反馈。
4. 队列：`PnlQueueDock` 展开显示传输进度、完成状态与日志；可折叠为 38 px 单行。
5. `MCP` 页：查看接入状态与 14 个工具，一键复制配置；`帮助` 页列出操作说明与快捷键。
6. 菜单「视图 → 重置窗口布局」恢复 1280×800、双栏与队列面板。

## 6. 自动演示与截图配方

- 参数：`--smoke`（自动演示后退出并写日志）、`--auto`（演示后停留）、`--theme=light|dark`、
  `--shot=<png>`、`--shot-login=<png>`、`--shot-mcp=<png>`、`--shot-queue=<png>`、
  `--shot-narrow=<png>`、`--log=<file>`。
- 自动流程共 42 项断言（`SMOKE_OK pass=42 fail=0`）：登录校验、连接、本地/远端列表、上传/下载、
  哈希校验、新建/重命名/删除、拖放上传、复制粘贴、队列折叠、MCP 页、帮助页、主题切换、
  日志、窄窗 936×640 布局、截图输出。
- 截图使用 `CaptureFormClient`：Windows 下 `PaintTo` 后按客户区裁剪；Linux 下直接
  `PaintTo` 到 PNG；只抓程序窗口自身，不含桌面、系统窗口与鼠标。

## 7. 实机截图（Windows，smoke 42/0）

| 状态 | 浅色 | 深色 |
| --- | --- | --- |
| 主窗口 1280×800 | `docs/screenshots/zft_studio_light.png` | `docs/screenshots/zft_studio_dark.png` |
| 登录对话框 | `docs/screenshots/zft_studio_login_light.png` | `docs/screenshots/zft_studio_login_dark.png` |
| MCP 与自动化页 | `docs/screenshots/zft_studio_mcp_light.png` | `docs/screenshots/zft_studio_mcp_dark.png` |
| 窄窗口 936×640 | `docs/screenshots/zft_studio_narrow_light.png` | `docs/screenshots/zft_studio_narrow_dark.png` |

## 8. 已验证与边界

- 已验证：Windows x64 浅/深主题与登录、MCP、队列、936×640 窄窗，`--smoke --auto` 42/0；
  Linux x86_64（GTK2 + Xvfb）见 `docs/verification.md` 与 Linux 截图；深色主题无白色滚动条，
  登录框底部安全说明完整显示。
- 未验证：macOS LCL Cocoa 实机渲染与 4K 高 DPI 屏；由于 `Application.Scaled := False`，
  不依赖系统缩放，高 DPI 效果以普通缩放为准。