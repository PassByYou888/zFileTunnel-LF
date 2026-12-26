# 设计说明 · zFileTunnel-LF 4.0.0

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
- **桌面 UI**：标准 LCL 控件 + `.lfm`，禁止纯代码拼 UI；`TSpeedButton` + 自绘细进度条。理由：满足 Z-KB LCL 规范，跨 Windows/Linux 一致，深色无白块。
- **响应式**：默认 1280×800；<1120 px 隐藏日志与快捷键提示；<1000 px 收缩连接卡；双栏等分。理由：窗口可自由缩放，936×640 仍完整可用。
- **图标**：`assets/zft.ico` 由 `windres` 生成 `.res` 嵌入 Windows exe；Linux 用 PNG；macOS 用 `.icns`。理由：三平台都有一致的青绿底白箭头品牌图标。
- **安装**：Windows IExpress 自解压 + `install.ps1`；Linux tar.gz + `install.sh`；macOS 源码构建 `.app`。理由：无外部运行时依赖，安装包自带 docs/web/assets/agent-kb。

## 3. 模块与文件

- `source/`：核心、服务端、客户端、MCP、Web、JSON 等单元。
- `demos/zft_studio/`：`zftstudio.main.pas/.lfm`、`zftstudio.login.pas/.lfm`、`zftstudio.theme.pas`、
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