# 文档索引

- [architecture.md](architecture.md)：核心分层（含 `Z.FileTunnel.Web` 与内嵌前端）、进程角色、LingoFuse 与 Web 两条数据流、并发模型。
- [protocol.md](protocol.md)：17 个 LingoFuse API、TDFE 帧字段顺序、错误码、认证公式、分块密封、操作语义，以及 Web 控制台 HTTP API 与安全头。
- [security.md](security.md)：威胁模型、口令与会话、路径沙箱、Web 控制台 Cookie/CSRF/HTTPS 部署建议与风险披露。
- [UI_DESIGN.md](UI_DESIGN.md)：`zft_studio` 窗体控件与自绘控件（`TZCard`/`TZFlatButton`/`TZProgressBar`）、主题配色、交互路径、Windows/Linux 截图配方与界面边界。
- [verification.md](verification.md)：63 项自测、35 项 Web 接口测试、Windows/Linux 跨进程 CLI、双平台 GUI 冒烟、本轮修复缺陷与未验证边界。
- [self-contained-build.md](self-contained-build.md)：随仓依赖、pmmake 与直编路径、Web 前端资源内嵌生成、为什么每个 demo 需要 `Z.Define.inc` 副本。
- [dependency-patch-znetv2.md](dependency-patch-znetv2.md)：随仓 zNetV2 为 FPC 兼容所做修改的说明。

实机截图位于 `docs/screenshots/`（4 张 `zft_studio` 桌面端 + 6 张 Web 控制台），并由仓库根 `README.md` 与 `README_en.md` 的「运行截图与演示」章节直接引用。