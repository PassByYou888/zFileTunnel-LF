# 文档索引

- [PRODUCT.md](PRODUCT.md)：5.2.0 产品定义（定位、目标用户、核心能力、非目标、成功标准、版本与分发）。
- [DESIGN.md](DESIGN.md)：5.2.0 总体架构、关键设计决策、模块划分、数据流与质量门禁。
- [architecture.md](architecture.md)：核心分层（含 `Z.FileTunnel.Web`、`Z.FileTunnel.MCP` 与内嵌前端）、进程角色、LingoFuse / Web / MCP 三条数据流、并发模型与跨平台说明。
- [protocol.md](protocol.md)：17 个 LingoFuse API、TDFE 帧字段顺序、错误码、认证公式、分块密封、操作语义、Web 控制台 HTTP API，以及 5.2.0 的 MCP stdio/HTTP 接口与 14 个工具定义。
- [security.md](security.md)：威胁模型、口令与会话、路径沙箱、Web 控制台 Cookie/CSRF/HTTPS 部署建议、MCP `local-root`/只读/HTTP 令牌安全与风险披露。
- [UI_DESIGN.md](UI_DESIGN.md)：5.2.0 整体重设计后的 `zft_studio`、`zft_server_gui` 与 Web 控制台（Z-Studio 2.15 Flux Workbench 浅色靛紫体系：76 px 图标导航轨、64 px 顶部命令栏、双 `TZCardPanel` 文件卡 + 60 px 行高自绘列表、`TZToggleSwitch` 胶囊开关、AntiAliasGridFit 字体修复、可折叠队列/自动换行日志卡、MCP 14 工具页、72 张 Suite 图标、默认浅色与会话内深色切换、响应式断点、`.lfm` + `.pas`）、交互路径、截图配方与界面边界。
- [verification.md](verification.md)：5.2.0 全量验证记录（自测、Web、MCP、真实 Z-AgentHub、双平台桌面 GUI、安装程序、仓库门禁与未验证边界）。
- [self-contained-build.md](self-contained-build.md)：随仓依赖、pmmake 与直编路径、Web 前端资源内嵌生成、六个 demo 的 `Z.Define.inc` 副本与安装脚本构建。
- [dependency-patch-znetv2.md](dependency-patch-znetv2.md)：随仓 zNetV2 为 FPC 兼容所做修改的说明。

实机截图位于 `docs/screenshots/`（Windows 8 张 5.2.0 `zft_studio` 截图 + 1 张 `zft_server_gui` 截图 + Linux 8 张 `zft_studio` 截图 + 6 张 Web 控制台截图，共 23 张），并由仓库根 `README.md` 与 `README_en.md` 的「运行截图与演示」章节直接引用。