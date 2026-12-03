# 《表情包大作战》3D 技术方案 v0.2

> 更新日期：2026-12-03  
> 状态：**Godot 4.7.2 Stable 已选为唯一生产引擎基线；桌面与 Android 生产链路待验证。**  
> 选型依据：[单引擎技术决策：Godot 4.7.2 Stable v0.1](ENGINE-DECISION-GODOT-4.7.2-v0.1.md)。

## 1. 技术目标

交付真正可在 Android 手机上运行的第三人称 3D 卡通奇幻动作冒险游戏。技术方案支持：
- 实时 3D 场景、角色控制、摄像机和动画；
- 触屏输入、物理碰撞、环境交互；
- 表达能力、角色行为和章节流程；
- 本地版本化存档与失败恢复；
- 资源导入、性能监控和 Android 构建。

## 2. 已冻结的引擎基线

| 项目 | 决策 |
|---|---|
| 引擎 | Godot 4.7.2 Stable |
| 桌面版本 | Windows x86_64 Standard，非 .NET |
| 语言 | GDScript |
| Android 渲染器 | Mobile Renderer |
| 主机环境 | Windows 11 x64 |
| 目标平台 | Android，首要 ABI ARM64（导出时确认） |
| 项目路径 | D 盘项目目录 |
| 引擎路径 | `D:\Projects\biaoqingbao-dazuozhan\engines\Godot-4.7.2` |

截至 2026-12-03，Godot 官方发布归档将 4.7.2 标记为 Stable，4.8 为 RC1。生产基线固定 4.7.2；4.8 RC1 仅作为历史手机实验样本，不作为正式工程版本。

不再制作 Unity 6 + URP 对照工程。只有当 Godot 出现可复现、无法合理解决的核心阻断，或项目目标发生实质变化时，才重新开启其他引擎评估。

## 3. 选型摘要

本项目首个核心切片是第三人称移动/跳跃、摄像机、多指触控、欢笑脉冲、目标解析、共振种子状态机、受控弹跳、失败恢复和本地存档。Godot 4.x 的 CharacterBody3D、Camera3D、PhysicsDirectSpaceState3D、Area3D、GDScript、场景系统与 Android 导出能力覆盖当前切片所需基础功能。

Unity 的商业资产、动画生产工具、移动 SDK 和人才生态更成熟，但当前没有已确认的 Unity 独占需求。对当前独立开发规模，减少工具链复杂度、引擎订阅资格约束和双工程维护成本，比提前引入大型商业生态更重要。

这是一项基于项目适配与资源约束的工程决策，不是 Godot 在所有维度优于 Unity 的结论，也不是性能测试结果。

## 4. 项目架构映射

| 引擎无关模块 | Godot 实现方向 | 状态所有权要求 |
|---|---|---|
| InputAdapter | 输入动作映射 + 输入适配脚本 | 触点绑定与取消由输入层拥有 |
| PlayerState | GDScript 状态控制器 | 只决定动作许可，不写运动结果 |
| CharacterMotor | CharacterBody3D | 玩家位置/速度/接地唯一权威 |
| CameraRig | Camera3D + SpringArm3D（按遮挡需要） | 只负责观察，不改玩家运动 |
| ExpressionController | GDScript 表达生命周期控制器 | 管理准备/释放/取消，不直接改目标 |
| TargetResolver | PhysicsDirectSpaceState3D 查询 | 每个 pulse token 只解析一次 |
| WorldInteraction | 普通业务对象/窄接口 | 世界效果唯一结算入口、token 幂等 |
| ResonanceSeed | Node3D + 独立有限状态机 | 种子状态唯一权威 |
| BounceSurface | Area3D / 碰撞区域 | 仅产生接触候选 |
| ContactGate | 接触边沿与 contact token 去重逻辑 | 不直接写玩家速度 |
| LevelFlow | 关卡流程控制脚本 | 只消费已确认事实 |
| SaveRepository | 本地文件存储服务 | 版本化快照、原子写入/回退 |
| Presenters | AnimationPlayer/AnimationTree、音效、VFX、UI | 只呈现已确认结果 |

表中是实现映射建议，不要求一模块一脚本。具体节点、脚本拆分和信号连接必须遵守核心模块接口契约，不能为了符合表格机械拆分。

## 5. 渲染与性能策略

- Android 首版使用 Mobile Renderer。
- 采用风格化低成本材质，控制透明叠加、实时灯光、动态阴影距离、粒子数量和后处理。
- 先完成灰盒，再按可见收益逐项替换模型、动画、材质与特效。
- 目标设备基线为 iQOO 13 / Android 16；先以稳定 30 FPS 为目标，再评估 60 FPS。
- 必须记录帧时间分布、内存、运行时长、热状态和异常；不能只报告平均 FPS。
- Intel Iris Xe 是当前桌面编辑器主机 GPU；桌面视口运行与 Android 目标机表现分开记录。
- 如果 Mobile Renderer 在主机或目标机出现明确兼容问题，先保留最小复现，再评估 Compatibility；任何切换都需要目标设备回归。

所有性能数字均为待验证目标，不代表当前已达到。

## 6. Android 工具链策略

先验证 Godot 桌面编辑器与最小项目，不提前安装整套 Android 工具链。确认编辑器可用后，按 Godot 4.7.2 官方 Android 导出说明配置导出模板及必要的 Android SDK/JDK 依赖，记录精确版本。优先采用官方支持的最小、可复现配置，不混用 Unity 安装的 Android 工具链版本，除非官方文档确认兼容。

## 7. 相关规格

- [3D 核心架构与最小可玩闭环](3D-CORE-ARCHITECTURE-v0.1.md)
- [核心闭环模块接口契约](CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md)
- [工程设计审计：核心闭环契约](ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md)
- [核心原型验收基线](CORE-PROTOTYPE-ACCEPTANCE-BASELINE-v0.1.md)
- [ENG-00 单引擎环境验证与正式工程准入](ENG-00-ENGINE-DECISION-AND-EXIT-CRITERIA-v0.1.md)

## 8. 不允许的技术捷径

- 不把网页 CSS 伪 3D 或旧 JavaScript 原型当作正式 3D 游戏。
- 不把旧 Prototype 代码直接扩展成正式客户端。
- 不绕过 CharacterMotor 直接修改玩家位置/速度。
- 不让动画、音效或 UI 回调决定玩法成功。
- 不把设计文档、静态检查、编辑器运行、APK 构建、真机运行和玩家体验混为同一验收等级。
- 不在没有目标设备证据时宣称性能达标。
