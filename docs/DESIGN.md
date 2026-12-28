# 设计说明 · zFileTunnel-LF 5.2.2

## 1. 总体架构

```text
 zft_studio (LCL GUI) ─┐
 zft_cli (console)    ─┼─ TFTClient ── LingoFuse 加密网格 ── TFTLServer ── 服务器文件系统
 zft_mcp (MCP stdio/HTTP)┘                                      │
 zft_server (console) ── TFTLServer + 内置 Web 控制台 (HTTP + 同源会话)
```

- **协议核心** `Z.FileTunnel.Core.pas`：认证握手、目录/文件命令、分块加密、续传、哈希与路径沙箱。
- **服务端** `Z.FileTunnel.Server.pas` + Web 服务：LingoFuse 网格监听、用户口令、可选只读、内置 Web 控制台。
- **客户端** `Z.FileTunnel.Client.pas`：同步 API，上传/下载按块回调进度；供 CLI、桌面端、MCP 复用。
- **MCP 桥接** `Z.FileTunnel.MCP.pas`：把客户端能力映射为 14 个 MCP 工具；所有本地路径收敛到
  `--local-root` 沙箱，HTTP 支持 Bearer 与 `X-MCP-Token`，`--readonly` 拒绝写入类工具。
- **桌面端** `demos/zft_studio/`：标准 LCL `.lfm + .pas`，主题/图标资源在 `assets/`。
- **Web 控制台** `web/` + 服务端嵌入式静态资源：登录会话、文件浏览、上传/下载、客户端下载。

## 2. 关键设计决策

- **传输安全**：复用 LingoFuse 会话与加密网格，不另起明文通道；Web 用同源会话 Cookie。理由：避免 FTP 明文与旁路端口，暴露面收敛到单一入口。
- **路径安全**：服务端与 MCP 双层路径沙箱，拒绝 `..` 与越界绝对路径。理由：防止智能体或客户端误操作宿主机。
- **智能体接口**：MCP 协议 `2025-06-18`，工具粒度覆盖目录/文件/文本/搜索。理由：适配 Z-AgentHub，也兼容通用 MCP 客户端。
- **桌面 UI**：Z-Studio 2.15 Flux Workbench 体系 + `.lfm` 窗体与 `.pas` 成对，禁止纯代码拼 UI；登录窗 84 px 渐变品牌头 `TZDialogHeader`、主窗 76 px 图标导航轨 + 64 px 顶部命令栏、`TZCardPanel` 卡片、`TZFlatButton` 胶囊按钮、自绘 `TFTFileList`/`TFTQueueList`/`TFTCardBoard` 与 72 张 Suite UI 图标；`ZFTStudioSurface` 在 Windows 走 GDI+ 双缓冲、Linux/macOS 走 LCL Canvas 回退。理由：与 Z 系工具体系界面统一，跨平台视觉一致，深色无白块。
- **响应式**：默认 1280×800；日志卡与队列卡之间可拖动分栏；<1120 px 隐藏日志卡；<1000 px 隐藏类型列并收缩工具栏；双文件卡等分不重叠。理由：窗口可自由缩放，1000×640 仍完整可用。
- **图标**：`assets/zft.ico` 由 `windres` 生成 `.res` 嵌入 Windows exe；Linux 用 PNG；macOS 用 `.icns`。理由：三平台都有一致的青绿底白箭头品牌图标。
- **安装**：Windows Inno Setup 6（`installers/windows/zFileTunnel-LF.iss`）+ `scripts/build_windows_installer.ps1`，用户级安装并自带 5 个 exe、`z_ipc_64.dll`、`assets/`、`docs/`、`web/`、`agent-kb/`；Linux tar.gz + `install.sh`；macOS 源码构建 `.app`。理由：无外部运行时依赖，向导/静默安装与卸载可靠。

## 3. 模块与文件

- `source/`：核心、服务端、客户端、MCP、Web、JSON 等单元。
- `demos/zft_studio/`：`zftstudio.main.pas/.lfm`、`zftstudio.login.pas/.lfm`、`zftstudio.theme.pas`、
  `zftstudiosurface.pas`、`zftstudiogdiplus.pas`、`zftstudiorender.pas`、`zftstudiouikit.pas`、`zftstudiowidgets.pas`、
  `zft_studio.lpr/.lpi/.rc/.res`。
- `demos/zft_server/`、`zft_cli/`、`zft_mcp/`、`zft_selftest/`。
- `assets/`：`zft.ico`、`zft.icns`、`zft_icon_*.png`、`zft_icon.svg`、`icons/` 主题 glyph。
- `agent-kb/`：Z-AgentHub 智能体知识体系（规则、工具表、配置片段、playbooks）。
- `installers/`：Windows/Linux/macOS 安装与打包脚本、`deps-manifest.json`、`mcp-config.example.json`。
- `docs/`：`PRODUCT.md`、`DESIGN.md`、`UI_DESIGN.md`、`protocol.md`、`security.md`、`verification.md`、
  `screenshots/`。
- `scripts/`：`make_icons.py`、`mcp_smoke.py`、`test_agenthub_e2e.py`、`web_smoke.py`、
  `build_windows_installer.ps1` 等。

## 4. 数据流

1. 登录：`TFTClient.Connect` 完成 LingoFuse 连接与认证，服务端记录用户与只读标记。
2. 浏览：`List(path)` 返回条目；桌面端/CLI/Web/MCP 共用同一协议路径语义。
3. 上传/下载：按 `chunkSize` 分块，客户端计算进度与 SHA-256；支持续传与覆盖开关。
4. MCP：JSON-RPC 请求 → `TFTMCPCore.HandleRequest` → 工具函数 → `TFTClient`；
   HTTP 模式复用 `TFTMCPCore`，`/health` 动态返回工具数量。
5. Web：浏览器 Cookie 会话 → 服务端文件操作 API → `TFTLServer` 同一存储与沙箱。

## 5. 质量门禁

- 编译：`build.ps1`（FPC 控制台程序 + lazbuild LCL Studio）与 pmmake 工程生成。
- 测试：`zft_selftest`、`scripts/web_smoke.py`、`scripts/mcp_smoke.py`（50 断言）、
  `scripts/test_agenthub_e2e.py`（真实 Z-AgentHub，14 断言）、`zft_studio --smoke --auto`（42 断言）。
- 仓库：`verify-selfcontained.ps1`、`audit_repo.py`、`check-md-layout.ps1`、
  `check-submit-privacy.ps1`、`git diff --check`。
- 平台：Windows x64 实测；Linux x86_64（GTK2 + Xvfb）实测；macOS L3 源码/脚本级。