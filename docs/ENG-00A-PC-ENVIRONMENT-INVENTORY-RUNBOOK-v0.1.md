# ENG-00A 电脑开发环境盘点 Runbook v0.1

> **已被 2026-12-04 Android-first 路线取代，不再是当前执行手册。**
> 当前不要求用户使用 Windows PC；请改用 [Android-first 开发路线与 ENG-00 执行计划](ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md)。
> 本文件仅保留历史 PC 环境盘点脚本和未来桌面环境恢复时的只读检查方法；其中 Unity/Godot 双引擎比较、PC 主开发环境等安排已废止。

> 日期：2026-12-03  
> 状态：执行手册；盘点脚本已提交，尚未在用户电脑执行。  
> 目标：确认电脑是否具备运行 Godot Stable、Unity 6 + URP、Git 和 Android 构建链路的基础条件。  
> 安全等级：只读盘点，不安装、不卸载、不改系统配置、不启动或修改项目工程。

## 1. 当前阶段

电脑现在作为《表情包大作战》的主开发环境，iQOO 13 仍作为 Android 真机验证设备。

ENG-00A 先盘点环境，不立即创建正式工程。ENG-00B / 00C 分别验证 Godot Stable 与 Unity 6 + URP；ENG-00D 才做同条件灰盒比较。ENG-00 未通过前，ENG-01 正式工程不启动。

## 2. 仓库同步

仓库：`felixliu0110-coder/biaoqingbao-dazuozhan`  
分支：`reconstructed/prototype-4.1-r-phase7-k`

在电脑现有项目目录打开 PowerShell，执行：

```powershell
git status --short --branch
git branch --show-current
git pull --ff-only origin reconstructed/prototype-4.1-r-phase7-k
```

要求：
- 当前分支必须是 `reconstructed/prototype-4.1-r-phase7-k`。
- 若工作区有未提交修改，先停止，不要覆盖或清理用户文件。
- `git pull --ff-only` 若失败，不要 reset、rebase 或强制覆盖；保留错误输出再处理。
- 拉取后再次执行 `git status --short --branch`，确认工作区状态。

如果电脑尚未克隆仓库，可在用户指定的项目父目录执行：

```powershell
git clone --branch reconstructed/prototype-4.1-r-phase7-k https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan.git
cd biaoqingbao-dazuozhan
```

## 3. 运行只读盘点脚本

在仓库根目录执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\eng00-pc-preflight.ps1
```

脚本路径：[scripts/eng00-pc-preflight.ps1](../scripts/eng00-pc-preflight.ps1)

脚本只读取：
- Windows 版本、Build、CPU、内存、GPU 和当前磁盘剩余空间；
- 当前仓库分支、commit、工作区状态；
- Git、Godot CLI、ADB、Java、Gradle、VS Code、.NET 命令是否可用及可读取的版本；
- Godot 可执行文件候选路径；
- Unity Hub 与已安装 Unity Editor 版本；
- Android SDK 路径及 platform-tools / platforms / build-tools / NDK 目录是否存在；
- Android / Java 环境变量是否存在（只报告是否存在，不输出值）。

不会读取或输出密码、Git Token、SSH 私钥、云凭据或完整环境变量。脚本不会安装软件、修改注册表、修改 PATH、启动编辑器、构建 APK 或更改工程文件。

将脚本输出的完整 JSON 结果复制给项目负责人审查。若路径中仍包含个人目录信息，可先将其替换为 `<USERPROFILE>`。

## 4. 盘点判定

| 项目 | 盘点结果 | 后续动作 |
|---|---|---|
| Windows / CPU / RAM / GPU | 待盘点 | 判断编辑器与构建主机能力 |
| Git | 待盘点 | 确认分支、commit、工作区和同步能力 |
| Godot Stable | 待盘点 | 锁定准确版本，独立目录验证 |
| Unity Hub / Unity 6 | 待盘点 | 确认可用 Editor 版本及 URP 安装能力 |
| Android SDK / ADB | 待盘点 | 确认设备识别与安装链路 |
| JDK / Gradle / NDK | 待盘点 | 按选定引擎的官方要求核对版本，不盲目混装 |
| 磁盘空间 | 待盘点 | 评估两套引擎并存和构建缓存空间 |

注意：
- “命令不存在”不一定等于软件未安装；可能是 PATH 未配置。应结合脚本输出的安装目录与 Unity Hub 检查。
- SDK/NDK/JDK 不要求在盘点前全部预装。Unity 与 Godot 的 Android 工具链要求不同，后续按候选引擎精确版本安装，避免提前混装。
- Unity 6 不是一个足够精确的版本号；正式对照必须记录完整 Editor patch version 与 URP 包版本。
- Godot 必须使用 Stable，不把 4.8 RC1 结果算作稳定版对照。

## 5. ENG-00A 退出条件

以下全部确认后，才进入候选引擎桌面基线：
- [ ] 电脑 OS / CPU / RAM / GPU / 磁盘条件已记录；
- [ ] Git 仓库位于指定分支，commit 可追溯，工作区状态明确；
- [ ] Godot Stable 候选版本可确定；
- [ ] Unity Hub / Unity 6 候选版本可确定；
- [ ] Android 设备可通过 ADB 或引擎官方部署流程识别；
- [ ] 两套工具链所需的 SDK / JDK / NDK 安装方案明确；
- [ ] 工程与构建目录有足够空间，且不会污染现有手机 Gate 0 样本。

## 6. 本轮之后的顺序

1. 审查盘点 JSON，确定 ENG-00A 是否通过。
2. 建立两个独立、可删除重建的对照工程目录；不修改手机 Gate 0 原始样本。
3. Godot Stable 导入/运行/Android 构建。
4. Unity 6 + URP 导入/运行/Android 构建。
5. 实现同一灰盒合同并在同一 iQOO 13 上执行。
6. 完成性能、稳定性、开发效率、构建复现和硬门槛评估。
7. 只有 ENG-00 全部通过后，才启动 ENG-01。

**本 Runbook 与脚本的完成仅代表准备好采集电脑环境信息，不代表 ENG-00A 已通过、任何引擎已安装或任何工程已运行。**
