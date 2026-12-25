# 第三方归属与许可通知

本仓库的原创部分位于 `source/`、`demos/`、`docs/`、构建脚本与 `llms.txt`；`dep/` 下是 Z 系上游依赖的随仓副本。本文件逐项列出第三方来源、许可、修改声明与残余边界。许可全文见 `LICENSES/`。

## 一、zFileTunnel-LF 原创部分

- 文件范围：`source/Z.FileTunnel.*.pas`（5 个单元）、`demos/zft_server`、`demos/zft_cli`、`demos/zft_selftest`、`demos/zft_studio` 与 `demos/pmmake.pms`、`build.ps1`、`build.cmd`、`scripts/verify-selfcontained.ps1`、`docs/`、`README*.md`、`llms.txt`、`.gitignore`。
- 版权：Copyright (c) 2026 老张 (PassByYou888)。
- 许可：MIT License，全文见根 `LICENSE` 与 `LICENSES/MIT-zFileTunnel-LF.txt`。
- 说明：`source/` 依赖 zNetV2 的公共单元（`Z.Core`、`Z.PascalStrings`、`Z.Status`、`Z.DFE`、`Z.MemoryStream` 等）与 `dep/lingofuse` 的网格导出单元，这些属于下方依赖副本，不是本仓库原创。原创示例中的 LCL 界面（`.lfm` + `.pas`）及 `docs/screenshots/` 两张实机截图均为作者原创资产。

## 二、dep/zNetV2

- 来源：Z 系上游仓库 zNetV2（`PassByYou888/zNetV2`），随仓副本包含 `source/`、`binary/`、`docs/`、`README.md`、`README_EN.md`、`llms.txt`、`LICENSE`。
- 版权：Copyright (c) 2026 老张。
- 许可：MIT License，上游许可原文保留在 `dep/zNetV2/LICENSE`，副本全文见 `LICENSES/MIT-zNetV2.txt`。
- 修改声明（与同系 zShell 随仓副本一致，为 FPC 兼容所做）：
  - `dep/zNetV2/source/Z.Define.inc` 使用 Z 系知识库规定的替换版（MD5 `DA6A5FD9DC60344B1DED002E1691243`），不是上游母体开发版。
  - `dep/zNetV2/source/Z.FP.Net.CrossSocket.Base.pas` 增加手动生命周期类 `TZManualLifecycleObject`，`TAbstractCrossSocket` 改继承该类，修复 FPC 下临时接口释放导致握手后立即断连的问题；详见 `docs/dependency-patch-znetv2.md`。
  - 其余 zNetV2 文件与上游拷贝保持一致。
- 依赖闭包说明：本仓库 `uses` 闭包落在 `dep/zNetV2/source/` 与 `source/sec/` 下的网络、DFE、Core 等单元；`Z.ShellRunner` 随副本保留但本仓库未使用。`demos/zft_*/Z.Define.inc` 是 `dep/zNetV2/source/Z.Define.inc` 的逐字节副本，供 lazbuild 在没有额外 `-Fi` 路径时找到 include。

## 三、dep/zIPC

- 来源：Z 系上游仓库 zIPC（`PassByYou888/zIPC`），随仓副本包含 `source/`（C/C++ 源码、`CMakeLists.txt`、`build_on_linux.sh`）、`LICENSE`、`readme.md`、`update.md`、`BUILD_LINUX.md`、`llms.txt`。
- 版权：Copyright (c) 2026 老张。
- 许可：MIT License，上游许可原文保留在 `dep/zIPC/LICENSE`，副本全文见 `LICENSES/MIT-zIPC.txt`。
- 修改声明：本副本与上游拷贝一致，本仓库未改动其源码。

## 四、dep/lingofuse

- 来源：Z 系上游 LingoFuse（TCP 网格、跨语言调用与 C ABI 导出），随仓副本包含 `Z.LingoFuse_Core.pas`、`Z.LingoFuse_Export.pas`、`Z.Net.C4.LingoFuse.pas` 与 `Z.LingoFuse_System_ProcessID.inc` 等文件。
- 版权：Copyright (c) 2026 老张。
- 许可：MIT License，许可原文副本见 `LICENSES/MIT-LingoFuse.txt`（取自 LingoFuse 上游仓库根 `LICENSE`）。
- 修改声明：Pascal 单元中的 `{$I ...}` 包含路径指向 `..\zNetV2\source\Z.Define.inc`，以便直接复用 `dep/zNetV2` 中的同一份 `Z.Define.inc`；其余文件与上游拷贝一致。
- 依赖闭包说明：`dep/lingofuse` 依赖 `dep/zNetV2/source`（含 `source/sec`）下的网络与基础单元；本仓库 `Z.FileTunnel.LingoFuse.pas` 调用其公开导出单元 `Z.LingoFuse_Export.pas` 的 `LF_*` 接口。

## 五、dep/zNetV2/binary 中的第三方原生二进制

`dep/zNetV2/binary/` 除了 Z 系自己的 `z_ipc_32.dll`、`z_ipc_32d.dll`、`z_ipc_64.dll`、`z_ipc_64d.dll` 外，还随上游 zNetV2 二进制目录携带以下第三方动态库与说明文档。它们不是本仓库原创，本仓库的四个示例在运行时只在加载 IPC 单元时依赖 `z_ipc_64.dll`，不链接下列内存分配器与压缩库。

- jemalloc：`jemalloc_IA32.dll`、`jemalloc_X64.dll`，说明见 `jemalloc4p.md`；上游为 Jason Evans / Facebook jemalloc，通常按 BSD-2-Clause 分发。
- tcmalloc minimal：`libtcmalloc_minimal_ia32.dll`、`libtcmalloc_minimal_x64.dll`，说明见 `tcmalloc4p.md`；上游为 Google gperftools tcmalloc，通常按 BSD-3-Clause 分发。
- mimalloc：`mimalloc64.dll`、`mimalloc32.dll`、`mimalloc-redirect.dll`、`mimalloc-redirect32.dll`，说明见 `mimalloc4p.md`；上游为 Microsoft mimalloc，按 MIT 分发。
- Snappy：`snappy_x64.dll`、`snappy_x86.dll`，说明见 `Z.Snappy.md`；上游为 Google Snappy，通常按 BSD-3-Clause 分发。

残余边界：以上第三方库的完整上游许可原文本轮未逐一放入 `LICENSES/`，只保留了上游 zNetV2 随附的说明文档并在此标注常见许可类型。商业分发或对许可链要求可证明的场景，请先到各上游仓库核对并补齐许可全文，或从副本中移除未使用的 DLL 后自行分发。

## 六、仍需注意的来源与合规边界

- zNetV2、zIPC 与 LingoFuse 的 MIT 许可文本与随仓副本一致，但本仓库不宣称对其上游全部历史文件的独立审计已经完成；如上游后续更新许可或归属，以对应上游仓库为准。
- zFileTunnel-LF 协议、认证、分块加密、路径沙箱与界面代码为本仓库原创；如后续新增第三方代码、表、资源或预编译二进制，必须同步更新本文件、`LICENSES/`、源文件版权头与本清单。
- 本仓库不包含任何专利授权；项目按现状提供，不构成安全认证、合规担保或法律意见。使用者应自行评估分发、闭源集成、商业部署与安全风险。

## 七、维护规则

1. 新增或升级任何第三方文件：先在 `THIRD_PARTY_NOTICES.md` 登记文件范围、版权、上游、许可、兼容性与修改声明。
2. 许可全文放入 `LICENSES/` 并在 `LICENSES/README.md` 建立索引；不得删除上游源文件头与许可文件。
3. 修改第三方源码时保留原版权头，并在本文件与源码注释中写明修改内容与日期。
4. 二进制第三方组件需同时保留其上游许可文本；无法确认许可时必须在 README 与本文件中显著披露，不得沉默处理。