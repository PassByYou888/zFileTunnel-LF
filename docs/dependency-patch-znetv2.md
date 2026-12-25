# 随仓 zNetV2 的 FPC 兼容补丁说明

本仓库的 `dep/zNetV2`、`dep/zIPC` 与 `dep/lingofuse` 取自同系 zShell 仓库的随仓副本，目的与 zShell 相同：让依赖闭包在 FPC 3.2.2 下可稳定完成 LingoFuse 握手与调用。

## 修改点

1. `dep/zNetV2/source/Z.Define.inc`：使用 Z 系知识库规定的替换版（MD5 `DA6A5FD9DC60344B1DED002E1691243`），不是上游母体开发版。
2. `dep/zNetV2/source/Z.FP.Net.CrossSocket.Base.pas`：增加手动生命周期类 `TZManualLifecycleObject`，`TAbstractCrossSocket` 改继承该类，修复 FPC 下临时接口释放导致握手后立即断连的问题。
3. `dep/lingofuse` 中的 Pascal 单元：`{$I ...}` 包含路径指向 `..\zNetV2\source\Z.Define.inc`，复用同一份定义。
4. `demos/zft_*/Z.Define.inc`：为 lazbuild 准备的逐字节副本，不属于上游源码修改。

## 复核方式

- 查看 `dep/zNetV2/source/Z.FP.Net.CrossSocket.Base.pas` 中 `TZManualLifecycleObject` 的定义与 `TAbstractCrossSocket` 的继承声明。
- 复算 `Z.Define.inc` 的 MD5 应为 `DA6A5FD9DC60344B1DED002E1691243`，并与四个 demo 目录下的副本逐字节一致。
- 重新运行 `Binary\zft_selftest.exe`，确认同进程 LingoFuse loopback 与真实跨进程 `zft_server.exe` + `zft_cli.exe` 均能完成握手与认证。
- 若上游 zNetV2 更新后已自行修复该问题，可删除本补丁并重新跑全量自测与跨进程验证。