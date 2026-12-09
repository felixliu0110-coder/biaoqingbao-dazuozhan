# 《表情包大作战》单引擎技术决策：Godot 4.7.2 Stable v0.1

> 决策日期：2026-12-03  
> 状态：**引擎方向已选定；桌面编辑器与 Android 生产构建仍待验证。**  
> 适用分支：`reconstructed/prototype-4.1-r-phase7-k`  
> 本文件取代“必须先完成 Unity/Godot 双引擎对照才可选择引擎”的旧决策流程。

## 0. 决策摘要

本项目正式选择 **Godot 4.7.2 Stable（Windows x86_64 Standard，非 .NET）+ GDScript + Mobile Renderer（Android 目标）** 作为唯一生产引擎基线。

- 不再安装、维护或制作 Unity 对照工程。
- Godot 4.8 RC1 仅保留为此前 iQOO 13 手机端实验样本，不作为生产版本。
- 当前电脑工作目录统一放在 D 盘。
- 本决策是基于项目范围、已知开发环境、官方资料和相似开源项目的工程判断，不是性能测试结论。
- 选择引擎不等于 ENG-00 已通过，更不等于正式游戏已经实现。Godot 桌面导入、运行、Android 构建、iQOO 13 真机回归仍须逐项取得真实证据。

## 1. 项目需求画像

项目是 Android 优先的第三人称 3D 卡通奇幻动作冒险游戏。首个核心可玩闭环为：

玩家移动/跳跃 → 释放欢笑脉冲 → 目标解析与一次性结算 → 共振种子响应并有效落地 → 种子成为弹跳面 → 玩家抵达高台 → 失败恢复与进度保存。

首个切片的技术重点是：
- 第三人称 Character Motor、摄像机和多指触控；
- 可预测的运动、碰撞、弹跳与恢复；
- 目标解析、token 幂等、种子有限状态机；
- 轻量角色行为、表现反馈和本地版本化存档；
- Android 构建、低成本资产生产和可持续迭代。

当前没有已确认的需求要求使用大型开放世界流送、复杂联网、海量实体模拟、专业影视级渲染或 Unity 独占 SDK。项目应优先把有限资源投入核心玩法、关卡和玩家体验，而不是维护两套引擎工程。

## 2. 已知开发环境约束

ENG-00A 电脑只读盘点结果：
- Windows 11 Pro，64 位；
- Intel Core i5-12500H，16 逻辑处理器；
- RAM 15.63 GB；
- Intel Iris Xe 集成显卡；盘点结果显示约 1 GB 图形内存，实际共享内存与驱动能力仍以运行时为准；
- Git 2.55.0 已安装；
- Godot、Android SDK、ADB、Java、Gradle 当时未发现；
- VS Code 已安装；
- 项目 ZIP 已迁移至 D 盘，关键脚本路径检查返回 True；
- D 盘剩余空间 166.54 GB。

判断：
- 该电脑具备开始轻量 Godot 3D 桌面开发验证的合理基础，但 16 GB RAM 与集成显卡要求控制编辑器并行数量、场景规模、贴图尺寸、阴影和后处理。
- 不能仅凭硬件型号宣称达到 30 FPS；必须在实际灰盒和目标 Android 设备测量。
- 暂不安装 Unity、Android Studio、Android SDK、NDK 或独立 JDK。先确认 Godot 桌面编辑器可启动、项目可导入和运行，再按 Android 导出实际需求安装最小工具链。

## 3. 为什么选择 Godot，而不是 Unity

### 3.1 对当前玩法的能力覆盖

Godot 4.x 已提供实现本项目所需的基础能力：
- `CharacterBody3D`：角色运动与碰撞控制；
- `Camera3D`、`SpringArm3D`：第三人称摄像机；
- `PhysicsDirectSpaceState3D`：射线、形状和空间查询，可用于目标解析与遮挡检测；
- `Area3D`、碰撞层/遮罩：落地区、高台完成区与交互范围；
- GDScript、资源/场景系统和信号：实现模块边界、状态机和表现层；
- 本地文件 API：实现版本化进度保存与恢复；
- Android 导出模板：生成 Android 构建产物。

上述是引擎能力映射，不代表这些模块已经实现。具体模块权责继续遵守：
- `ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md`
- `CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md`
- `CORE-PROTOTYPE-ACCEPTANCE-BASELINE-v0.1.md`

### 3.2 生产复杂度与项目规模

Godot 的场景/节点与 GDScript 组合足以支撑当前有限规模的 3D 垂直切片。相较 Unity，Godot 可减少当前阶段的编辑器、包管理、项目配置和商业资产依赖负担。项目暂时不需要为庞大的第三方商业生态付出额外的工具链与维护成本。

这不是说 Godot 在动画、商业插件、广告归因、商业 SDK 或大型团队协作方面优于 Unity。Unity 在这些方面具有真实优势；但这些优势目前不是本项目首个可玩切片的关键路径。

### 3.3 许可与长期成本

Godot Engine 使用 MIT 许可，可用于商业游戏；发布时需按官方要求附带引擎版权与许可声明，并单独管理第三方资源许可。

Unity Personal 的资格受其当前财务门槛和条款约束。此项不是选择 Godot 的唯一理由，但 Godot 的许可与成本结构更简单、可预测。

### 3.4 相似开源项目作为可行性参照

以下项目说明 Godot 4 的第三人称与触屏控制路径已有公开实现可供审阅：
- [selgesel/godot4-third-person-controller](https://github.com/selgesel/godot4-third-person-controller)：Godot 4 第三人称控制器，README 标注触屏支持。
- [emanuelbertey/third-person-Godot-4](https://github.com/emanuelbertey/third-person-Godot-4)：在原项目基础上扩展 PC/触屏、Android、菜单与存档的社区项目；README 标注 MIT。
- [godotengine/godot-demo-projects](https://github.com/godotengine/godot-demo-projects)：官方示例工程库，可用于核对场景、物理和渲染用法。

这些项目只作为实现模式和技术可行性参照；没有在本项目电脑上逐个构建、审计其完整代码或验证其当前 Android 兼容性。不得直接把第三方控制器整套复制进生产工程。应先检查许可证、代码质量、版本适配与输入/状态权责，再决定是否借鉴局部实现。

### 3.5 Unity 的保留优势与当前不选原因

Unity 6 + URP 的优势包括成熟的商业资产与插件生态、动画生产工具、移动端 SDK 和更广泛的商业团队人才池。其 Android 构建依赖 Unity 版本对应的 SDK/NDK/JDK 工具链；编辑器本身也需要 Windows/macOS/Linux 桌面工作站或笔记本。

本项目当前是小规模独立开发、玩法系统优先、Android 优先，已拥有可运行的 Windows 桌面环境。Unity 的生态优势尚不足以抵消当前阶段更重的工具链和项目管理负担。因此停止 Unity 并行评估，把时间集中到一套 Godot 工程。

## 4. 版本、语言与渲染基线

| 项目 | 决策 |
|---|---|
| 引擎 | Godot 4.7.2 Stable |
| Windows 编辑器包 | x86_64 Standard，非 .NET |
| 脚本语言 | GDScript |
| Android 目标渲染器 | Mobile |
| 主机开发环境 | Windows 11 x64 |
| 主要目标平台 | Android ARM64（最终 ABI 仍需在导出配置中确认） |
| 项目根目录 | `D:\Projects\biaoqingbao-dazuozhan\project\biaoqingbao-dazuozhan-reconstructed-prototype-4.1-r-phase7-k` |
| 引擎目录 | `D:\Projects\biaoqingbao-dazuozhan\engines\Godot-4.7.2` |
| 构建目录 | `D:\Projects\biaoqingbao-dazuozhan\builds` |

版本依据：Godot 官方发布归档截至 2026-12-03 将 4.7.2 标记为 Stable；4.8 当前为 RC1，不用预览版作为生产基线。若开始正式工程前官方出现新的稳定维护版，先评估修复内容与兼容风险，再决定是否升级；不得自动追随最新版。

官方下载：
- [Godot 4.7.2 Stable 官方归档](https://godotengine.org/download/archive/4.7.2-stable/)
- [Godot Windows 官方下载页](https://godotengine.org/download/windows/)

下载选择：Windows x86_64 Standard（非 .NET / Mono）。本项目采用 GDScript，不需要 C# 运行时或 .NET SDK。

渲染策略：
- Android 生产目标优先采用 Mobile Renderer。
- 首版控制动态阴影范围、透明叠加、粒子数量、材质复杂度、实时灯光和后处理。
- 不预设 Forward+；若未来有明确视觉需求，再单独评估性能和设备覆盖。
- Windows 编辑器首次启动时验证 Intel Iris Xe 驱动与 Vulkan/渲染器初始化；若 Mobile 无法稳定运行，记录错误后评估 Compatibility，不在没有证据时更改 Android 目标渲染器。

## 5. 已有证据与未完成事项

### 已有证据
- iQOO 13 / Android 16 上，Godot Android Editor 4.8 RC1 的最小工程已完成部分导入、运行、触控、APK 导出/安装、重启和 ZIP 恢复验证。
- 该证据只属于 4.8 RC1 的最小实验工程，不等于 4.7.2 Stable 桌面编辑器通过，也不等于正式玩法通过。
- ENG-00A 已取得 Windows PC 环境盘点结果。
- 项目已迁移至 D 盘，预检脚本存在性验证通过。

### 仍待完成
- Godot 4.7.2 桌面编辑器首次启动与版本识别；
- Intel Iris Xe 上 Mobile Renderer 初始化；
- 空白/最小 Godot 工程导入、运行、关闭后重开；
- 本项目正式 Godot 工程骨架创建与 Git 版本管理；
- Android 导出模板、SDK/JDK 的最小配置；
- 干净工作区 Android 构建；
- iQOO 13 安装启动、核心交互、性能和稳定性回归；
- 玩家体验验证。

未完成项一律标记“未测”，不得以 4.8 RC1 手机样本替代。

## 6. ENG-00 单引擎准入流程（取代双引擎对照）

| 阶段 | 工作内容 | 退出条件 | 当前状态 |
|---|---|---|---|
| ENG-00A | Windows PC 环境盘点与项目路径确认 | OS/CPU/RAM/GPU/Git/磁盘信息可追溯 | 已取得盘点；D 盘路径已确认 |
| ENG-00B | Godot 4.7.2 桌面编辑器安装/启动 | 版本正确；编辑器启动；Mobile 渲染器无阻断错误 | 未测 |
| ENG-00C | 最小工程导入、运行、关闭重开 | 干净工程可重复导入运行；无资源丢失 | 未测 |
| ENG-00D | 正式工程骨架与核心模块映射 | 目录、启动场景、输入、日志和契约边界建立 | 未开始 |
| ENG-00E | Android 导出链路 | 可复现生成 APK，记录模板/SDK/JDK/构建信息 | 未测 |
| ENG-00F | iQOO 13 真机回归 | 安装启动、移动/跳跃/触控、性能和稳定性有真实记录 | 未测 |
| ENG-00G | ENG-01 正式工程准入 | 关键硬门槛通过、风险与回退方案归档 | 未通过 |

不再创建 Unity 对照工程，不再执行双引擎同条件评分。旧的共用灰盒对照合同转为历史测试设计资料，保留其中可复用的设备、输入、物理和性能测试用例，但不再要求制作第二套工程。

## 7. ENG-00 硬门槛

进入正式 ENG-01 前必须满足：
1. Godot 精确版本与导出模板版本可追溯；
2. 项目从 Git 干净工作区可导入、运行；
3. Android 构建可重复生成可安装 APK；
4. APK 可在 iQOO 13 / Android 16 安装并启动；
5. CharacterMotor、摄像机和双区触控没有未解决的阻断问题；
6. 核心脉冲—种子—弹跳链路可稳定复现；
7. 失败恢复与进度存档通过核心用例；
8. 性能目标有实际设备测量记录，至少记录帧时间/帧率、内存、运行时长、热状态与异常；
9. 干净 Git 恢复和再次构建有证据；
10. 未测项、已知风险和回退方式已归档。

30 FPS 是首轮性能目标，不是当前已达到的结论；帧时间 P95≤33.3ms 等指标仍需在目标设备测量。一次成功启动不代表稳定性通过。

## 8. 停止与回退规则

- Godot 编辑器无法启动：先排查下载包完整性、显卡驱动、渲染 API 和系统日志；不立即改引擎。
- Mobile Renderer 在主机或目标设备出现明确兼容问题：保存最小复现，评估 Compatibility Renderer 的影响；变更需记录并在目标机复测。
- Android 构建失败：按 Godot 4.7.2 对应文档检查模板、SDK、JDK 与导出设置；不安装 Unity 工具链作为临时补丁。
- 核心玩法无法稳定实现或性能硬门槛持续失败：暂停 ENG-01 扩张，重新评估技术决策。只有出现可复现的 Godot 阻断证据，才重新开启 Unity 评估；不因主观偏好恢复双引擎比较。
- 所有引擎升级先在独立分支/副本完成导入、自动化测试、Android 构建和真机回归；失败可回退锁定版本。

## 9. 官方资料

- [Godot 4.7.2 官方发布归档](https://godotengine.org/download/archive/4.7.2-stable/)
- [Godot Windows 官方下载](https://godotengine.org/download/windows/)
- [Godot 系统要求](https://docs.godotengine.org/en/stable/about/system_requirements.html)
- [Godot Android 导出](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)
- [Godot MIT 许可说明](https://godotengine.org/license/)
- [Unity 6 系统要求](https://docs.unity3d.com/6000.0/Documentation/Manual/system-requirements.html)
- [Unity Android 环境设置](https://docs.unity3d.com/6000.0/Documentation/Manual/android-sdksetup.html)
- [Unity 许可与资格说明](https://unity.com/pages/license-compliance)

## 10. 决策复核原则

本决策不追求“理论上永远最强”的引擎，而是选择当前最能让项目稳定产出可玩版本的工具。复核只由可复现的技术阻断、项目规模发生实质变化、平台目标变化或许可政策变化触发。

**当前结论：Godot 4.7.2 Stable 是项目唯一生产引擎基线；ENG-00 尚在执行，ENG-01 尚未准入。**
