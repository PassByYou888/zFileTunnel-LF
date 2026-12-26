# 文档索引

- [architecture.md](architecture.md)：核心分层（含 `Z.FileTunnel.Web`、`Z.FileTunnel.MCP` 与内嵌前端）、进程角色、LingoFuse / Web / MCP 三条数据流、并发模型与跨平台说明。
- [protocol.md](protocol.md)：17 个 LingoFuse API、TDFE 帧字段顺序、错误码、认证公式、分块密封、操作语义、Web 控制台 HTTP API，以及 3.0.0 新增的 MCP stdio/HTTP 接口与 9 个工具定义。
- [security.md](security.md)：威胁模型、口令与会话、路径沙箱、Web 控制台 Cookie/CSRF/HTTPS 部署建议、MCP `local-root`/只读/HTTP 令牌安全与风险披露。
- [UI_DESIGN.md](UI_DESIGN.md)：3.0.0 重构后的 `zft_studio` 标准 LCL 控件（`.lfm` + `.pas`，`TSpeedButton`/`TEdit`/`TStringGrid`/自绘细进度条）、主题配色、四个工作区、交互路径、Windows/Linux 截图配方与界面边界。
- [verification.md](verification.md)：63 项自测、35 项 Web 接口测试、38 项 MCP 端到端测试、Windows/Linux 跨进程 CLI、双平台 GUI 冒烟、安装程序实测、本轮修复与未验证边界。
- [self-contained-build.md](self-contained-build.md)：随仓依赖、pmmake 与直编路径、Web 前端资源内嵌生成、五个 demo 的 `Z.Define.inc` 副本与安装脚本构建。
- [dependency-patch-znetv2.md](dependency-patch-znetv2.md)：随仓 zNetV2 为 FPC 兼容所做修改的说明。

实机截图位于 `docs/screenshots/`（4 张 3.0.0 重构后的 `zft_studio` 桌面端 + 6 张 Web 控制台），并由仓库根 `README.md` 与 `README_en.md` 的「运行截图与演示」章节直接引用。