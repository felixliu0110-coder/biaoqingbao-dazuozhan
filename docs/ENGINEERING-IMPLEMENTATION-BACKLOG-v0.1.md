# 《表情包大作战》工程实施基线与任务拆解 v0.2

> 日期：2026-12-03  
> 状态：工程准备规格；已冻结 Godot 4.7.2 Stable + GDScript + Mobile Renderer 为唯一生产引擎基线；正式工程与本文任务仍未实现/运行。  
> 用途：将产品、架构和核心原型规格转成可执行的工程任务，避免正式开工后边写边改架构。

## 0. 当前工程决策

1. 正式产品是第三人称 3D 卡通奇幻动作冒险手游；旧网页 Prototype 4.1-R 只作为历史机制实验，不迁移为正式客户端。
2. 根据项目玩法范围、官方资料、相似开源项目参照与当前设备资源约束，选择 Godot 4.7.2 Stable + GDScript + Android Mobile Renderer；不再制作 Unity 对照工程。选型依据见 [ENGINE-DECISION-GODOT-4.7.2-v0.1.md](ENGINE-DECISION-GODOT-4.7.2-v0.1.md)。
3. iQOO 13 已证明可运行 Gate 0 最小工程 APK，但这不等于正式游戏工程或正式控制器通过。
4. 当前执行约束为 Android-first：用户主要使用 iQOO 13 手机；不把 Windows PC 作为开工前置条件。复杂代码修改由助手在 GitHub 工作分支完成，手机承担工程导入、运行、APK 导出和真机验收。
5. 按 Android-first ENG-00 流程验证 Godot Android Editor 4.7.2 Stable、当前工程导入/运行、非 Gradle APK 导出和 iQOO 13 真机闭环；在硬门槛完成前，不宣称生产链路通过。
6. 不修改 main；所有工程准备提交只进入开发分支。

## 0.2 ENG-00 决策与退出条件

引擎方向已选择 Godot 4.7.2 Stable，但 ENG-00 生产准入仍未通过。执行统一遵循 [ENG-00 Android-first 单引擎准入 v0.3](ENG-00-ENGINE-DECISION-AND-EXIT-CRITERIA-v0.1.md)：验证 Android Editor 4.7.2 Stable、当前工程导入/运行、非 Gradle APK 构建、iQOO 13 真机、核心闭环、性能稳定性与干净仓库恢复。不要求先完成 Windows 桌面编辑器验证，不再要求 Unity/Godot 同条件对照，也不维护 Unity 灰盒。Godot 4.8 RC1 的手机端部分通过只属于预览版历史样本，不能替代 4.7.2 Stable 与当前工程生产链路验证。

## 0.3 历史灰盒测试合同

[ENG-00 共用灰盒对照测试合同 v0.1](ENG-00-COMMON-GRAYBOX-TEST-CONTRACT-v0.1.md) 已转为历史测试设计资料，不再要求制作第二套引擎工程。可择需复用其中的设备、角色运动、触控、物理交互、恢复和性能用例；实际执行以 Godot 单引擎准入文档和核心原型验收基线为准。

## 0.1 核心验收口径

正式实施与测试统一遵循 [核心原型验收基线 v0.1](CORE-PROTOTYPE-ACCEPTANCE-BASELINE-v0.1.md)。其中种子状态与事实边界以 `ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md` 的 P0 契约为权威；本文及旧物理规格中的旧状态名只作历史术语映射，不得另建第二套状态机。

## 1. 工程实施总原则

- 先建立可运行的最小工程，再按 Gate 逐层增加系统。
- 第一目标不是做完整森林，而是打通“玩家移动/跳跃 → 欢笑脉冲 → 共振种子响应 → 种子弹跳 → 抵达高台”。
- 一个事实只有一个权威写入者：玩家运动由 Character Motor；目标选择由 Target Resolver；世界变化由 World Interaction/目标对象状态机；进度由 Level Flow；持久化由 Save Repository。
- Input、Animation、VFX、Audio、UI 不得越权修改世界玩法状态。
- 物理关键路径采用可预测、限幅、可复位的规则；不把核心关卡成败交给随机刚体堆叠。
- 所有跨模块调用必须有明确输入、输出、失败结果和幂等规则。
- 不先做通用 ECS、复杂事件总线、技能编辑器、开放世界流送或在线服务。
- 所有性能参数、控制器数值和目标帧率先作为待测基线，不能写成已达成。

## 2. 正式工程目录基线（引擎无关）

以下为逻辑目录。引擎冻结后再映射成 Unity Assets 或 Godot res://；不要求两种引擎的文件结构完全一致。

    game/
      app/
        bootstrap/          # 启动、场景切换、应用生命周期
        configuration/      # 输入/画质/设备配置
      core/
        contracts/          # 共享接口、事件与结果类型
        math/               # 仅放确有复用价值的数学工具
        diagnostics/        # 调试开关、日志、运行时诊断
      gameplay/
        player/
          input/
          state/
          motor/
          camera/
          expression/
          animation/
        interaction/
          targeting/
          world/
        world_objects/
          elastic_mushroom/
          resonance_seed/
          checkpoint/
          pickup/
        characters/
          asha/
        level/
          flow/
          recovery/
          progression/
      presentation/
        ui/
        vfx/
        audio/
        materials/
      data/
        expressions/
        tuning/
        save/
      scenes/
        bootstrap/
        prototype/
        shared/
      assets/
        greybox/
        characters/
        environments/
        animations/
        audio/
        materials/
      tests/
        unit/
        integration/
        device/
      docs/

目录规则：
- 目录按玩法职责划分，不按程序员姓名或临时迭代编号划分。
- 单个模块先保持少量文件；只有职责或测试确实需要时再拆分。
- 灰盒资源与正式美术资源分开，灰盒对象可替换，不让正式美术资产成为早期玩法依赖。
- 外部来源资产必须记录来源、许可、版本和商业使用限制。
- 不把导出 APK、临时缓存、编辑器导入缓存和自动生成文件提交到 Git。
- 大体积源资产是否使用 Git LFS，待正式引擎与素材管线确认后单独决策。

## 3. 首个可玩切片场景结构

逻辑场景树建议如下，具体节点名可按引擎惯例调整：

    PrototypeLevel
    ├── LevelGeometry
    │   ├── StartSafeGround
    │   ├── RootArch
    │   ├── ElasticMushroom_A
    │   ├── PulseObservationPad
    │   ├── SeedLandingZone_A
    │   ├── TargetHighPlatform
    │   └── SafeRecoveryGround
    ├── Player
    │   ├── InputAdapter
    │   ├── PlayerState
    │   ├── CharacterMotor
    │   ├── CameraRig
    │   ├── ExpressionController
    │   └── AnimationPresenter
    ├── WorldObjects
    │   ├── ResonanceSeed_A
    │   ├── Checkpoint_A
    │   └── OptionalMemoryPickup_A
    ├── Characters
    │   └── Asha_Prototype
    ├── LevelSystems
    │   ├── TargetResolver
    │   ├── WorldInteraction
    │   ├── LevelFlow
    │   ├── SaveRepository
    │   └── RecoveryController
    └── Presentation
        ├── HUD
        ├── FeedbackPresenter
        └── Audio

重要说明：
- ElasticMushroom_A 在首个闭环中可先做低风险教学物；若影响控制器验证，可暂时关闭弹射，仅保留顶部碰撞与形变反馈。
- 首版种子是有限状态对象，不是自由滚动的通用刚体谜题。
- 阿笑只实现有限状态和可读反馈，不先做完整导航 AI。
- OptionalMemoryPickup_A 是可选内容，不影响核心闭环完成。
- 不制作六区完整地图、复杂村落或远景可达承诺。

## 4. 模块所有权与调用契约

| 模块 | 唯一职责/权威 | 接收 | 输出/事实 | 禁止事项 |
|---|---|---|---|---|
| Input Adapter | 输入采集与归一化 | 摇杆、镜头拖动、按钮 | MoveVector、LookDelta、JumpPressed、ExpressionPressed | 不写角色位置、不直接触发种子 |
| Player State | 玩家动作许可与状态转换 | 输入意图、Motor 事实、受击事实 | 当前状态、允许动作 | 不负责物理移动、不以动画事件作为唯一事实 |
| Character Motor | 玩家运动唯一权威 | Move、Jump、BounceImpulseRequest、外部冲量 | 位置/速度/落地/弹跳事实 | 其他模块不得直接改写玩家运动 |
| Camera Rig | 相机跟随与观察 | LookDelta、玩家姿态、遮挡查询 | 相机姿态 | 不决定玩家移动规则 |
| Expression Controller | 表达动作生命周期 | ExpressionPressed、当前能力、玩家状态 | ExpressionRequest / Released | 不持有具体关卡目标引用 |
| Target Resolver | 有效目标选择 | 起点、方向、距离、角度、遮挡、能力标签 | 单个 TargetHandle 或 Miss | 不修改目标状态 |
| World Interaction | 交互规则执行入口 | ExpressionRequest、TargetHandle、Token | InteractionSucceeded / Rejected | 不读取 UI、不播放表现来代替逻辑 |
| Resonance Seed | 种子状态权威 | 有效交互、飞行/落地结果、复位请求 | SeedStateChanged、SeedLandedValid | 不重复消费同一 pulseToken |
| Level Flow | 关卡进度事实 | 已成功发生的 gameplay facts | 进度节点变化 | 不根据按钮点击或动画播放直接推进 |
| Save Repository | 持久化权威 | 版本化 ProgressSnapshot | SaveResult / LoadResult | 不保存每帧坐标、粒子、临时刚体速度 |
| Animation/Feedback | 表现 | 已确认的状态与事件 | 动画/VFX/音频/触觉 | 不决定命中、激活、完成、存档 |

命名与事件约定：
- 事件用已发生事实的过去式，例如 JumpStarted、Landed、ExpressionReleased、SeedActivated、SeedLandedValid、TargetHighPlatformReached。
- 请求与事实分开命名：ExpressionRequest 不是 ExpressionReleased；BounceImpulseRequest 不是 BounceStarted。
- 关键请求携带唯一 token；同一 token 重复到达必须幂等。
- 失败结果必须可区分，例如 NoTarget、OutOfRange、Occluded、TargetBusy、InvalidState。
- 不为首切片建立全局任意订阅总线；由明确拥有者持有引用或通过局部信号/事件连接。

## 5. 数据与存档边界

首切片只持久化稳定进度事实：
- saveVersion；
- prototypeId；
- lastCheckpointId；
- unlockedExpressionIds；
- completedMilestoneIds；
- collectedOptionalIds；
- lastUpdatedAt（仅作诊断，不参与玩法判定）。

不持久化：
- 玩家每帧坐标、速度和旋转；
- 种子当前飞行轨迹；
- 粒子、动画播放进度；
- 临时目标句柄；
- 输入触点状态。

读取时：
1. 检查文件存在性与版本；
2. 解析失败或版本不兼容时回退安全默认档；
3. 根据 lastCheckpointId 重建场景；
4. 根据 milestone IDs 重建种子、能力和教学状态；
5. 对未知 ID 忽略并记录诊断，不使玩家软锁。

## 6. 可执行任务拆解

任务按依赖关系执行；每项都需要提交、自动化/人工证据和明确状态。

| ID | 工作包 | 主要产物 | 依赖 | 完成标准 |
|---|---|---|---|---|
| ENG-00 | Godot 单引擎环境与生产准入 | Godot 桌面/Android 可复现工作流、核心闭环与目标机验收证据 | 无 | Godot 4.7.2 Stable 从干净 Git 工作区导入运行，Android 构建可在 iQOO 13 启动；核心玩法、性能和恢复有证据 |
| ENG-01 | 正式工程骨架 | 项目入口、目录、版本控制、忽略规则、构建说明 | ENG-00 | 干净克隆可导入、构建、启动；无 Gate0 临时工程依赖 |
| ENG-02 | 场景启动与灰盒空间 | PrototypeLevel、地面、墙体、平台、检查点占位 | ENG-01 | 场景层级清楚，碰撞稳定，目标设备启动正常 |
| ENG-03 | Character Motor | 地面移动、转向、重力、跳跃、落地、跌落恢复 | ENG-02 | PC-01 至 PC-14 有记录；运动仅由 Motor 写入 |
| ENG-04 | Camera Rig | 第三人称跟随、镜头拖动、碰撞/遮挡处理 | ENG-02、ENG-03 | 镜头不穿墙、不突跳，触屏旋转可控 |
| ENG-05 | Mobile Input Adapter | 摇杆、镜头区、跳跃/表达按钮与多点触控仲裁 | ENG-03、ENG-04 | 触点归属稳定，跨区不抢占，安全区正确 |
| ENG-06 | World Interaction Contract | 目标接口、请求/结果、幂等 token、拒绝原因 | ENG-01 | 单元/集成测试覆盖有效、无效、重复请求 |
| ENG-07 | Resonance Seed | 状态机、受限发射、有效落地、复位 | ENG-06 | 种子状态测试通过；无重复激活或软锁 |
| ENG-08 | Laugh Pulse | 表达输入、起手/释放、目标解析、种子交互 | ENG-05、ENG-06、ENG-07 | 一次脉冲最多激活一个有效目标；未命中不改世界 |
| ENG-09 | Mushroom / Bounce | 蘑菇顶部接触、弹跳请求、Motor 限幅 | ENG-03、ENG-07 | 接触去重、侧碰不误触、玩家运动仍由 Motor 控制 |
| ENG-10 | Vertical Slice Route | 高台路线、检查点、失败复位 | ENG-03 至 ENG-09 | 玩家可连续完成“激活种子→借种子弹跳→抵达高台” |
| ENG-11 | Save / Progress | 版本化存档、进度事实、重载恢复 | ENG-10 | 退出重进后关键进度正确；损坏档安全回退 |
| ENG-12 | Asha Minimal Behavior | 有限状态、关注/示范/反应/庆祝 | ENG-08、ENG-10 | 阿笑行为可读，不锁玩家控制，不阻塞主线 |
| ENG-13 | Device QA & Tuning | Android 性能、触控、失败恢复、温度记录 | ENG-10 至 ENG-12 | 所有设备用例有实测记录；达到明确性能目标 |

### 执行规则

- ENG-00 未通过，不启动 ENG-01 的正式引擎工程实现。引擎方向已选定不代表准入通过。
- ENG-03/04/05 未通过，不加入表达系统。
- ENG-06/07/08 未通过，不加入更多表达能力。
- ENG-10 未通过，不扩展第一章六个区域。
- ENG-11 未通过，不建设完整收藏/成长系统。
- ENG-12 是最后加入的体验增强，不得掩盖移动或表达闭环问题。
- 任务完成必须提供变更文件、commit SHA、测试命令/设备、结果和未测项。

## 7. 首轮测试分层

每个工作包分别保留以下证据，不得互相替代：
1. 设计审查：规格与实现是否一致；
2. 静态审查：代码/资源结构、引用、配置；
3. 自动化测试：实际执行的单元/集成测试；
4. 引擎验证：项目在指定引擎版本成功导入/解析/运行；
5. 构建验证：生成可安装构建产物；
6. 真机验证：目标 Android 设备安装、运行、触控和性能；
7. 玩家体验验证：未参与设计的目标玩家完成测试并反馈。

“代码存在”不等于“引擎可运行”；“编辑器运行”不等于“Android 构建”；“APK 安装”不等于“玩法验收”。

## 8. 当前状态与下一步

### 已具备
- 产品方向与第一章玩法范围；
- 引擎无关核心架构；
- 玩家控制、物理交互、首个遭遇和核心原型规格；
- Gate 0 最小 Godot 工程与 iQOO 13 实机证据；
- 手机端基础场景/脚本编辑能力边界记录。

### 尚未具备
- 当前根目录技术灰盒在 Android Editor 4.7.2 Stable 的导入/运行和真机闭环验收；
- 当前工程 4.7.2 匹配导出模板与非 Gradle APK 的重复构建证据；
- 正式 3D 产品工程骨架与正式美术内容；
- 真实 Android 性能、温度、暂停恢复和长期稳定性记录。

### 当前推进策略
按 [Android-first 开发路线与 ENG-00 执行计划](ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md) 使用 Godot Android Editor 4.7.2 Stable 推进。当前不要求用户恢复 Windows PC，也不提前安装 Unity、Android Studio、JDK、SDK、NDK 或 GABE。先由助手审查和维护 GitHub 工作分支，再由用户在 iQOO 13 导入当前工程、运行首关技术灰盒、完成非 Gradle APK 导出和必要的实机验收。4.8 RC1 的独立 Gate 0 最小工程结果保留为历史证据，不自动视为当前 4.7.2 工程通过。

## 9. 与既有规格的关系

- 本文件负责工程任务顺序、目录基线、模块所有权和完成证据。
- [CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md](CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md) 负责核心闭环模块端口、状态所有权、依赖方向、命令/结果/事实语义、token 幂等、时间边界及测试映射；实现时必须遵守该契约。
- 3D-CORE-ARCHITECTURE-v0.1.md 负责模块职责、状态机和玩法数据流。
- PLAYER-CONTROLLER-CAMERA-INPUT-SPEC-v0.1.md 负责运动/镜头参数和 PC-01 至 PC-14。
- FOREST-PHYSICS-INTERACTION-SPEC-v0.1.md 负责蘑菇、种子、弹跳和 PHY 测试。
- CORE-PLAYABLE-PROTOTYPE-SPEC-v0.1.md 负责首个切片的空间、流程、对象和 Gate 验收。
- 若文档发生冲突，以项目总纲的产品方向为准；实现细节必须在编码前更新相关规格，不得静默偏离。

**工程的第一个成功不是写出很多代码，而是在目标手机上稳定跑通一个真正可玩的、可恢复的核心闭环。**


## 10. 2026-12-04 当前实现状态校正

本节用于校正本文早期“工程准备规格；正式工程与本文任务仍未实现/运行”等历史表述。当前仓库根目录已经存在 Godot 4.7.2 Stable 技术灰盒工程，不能再把 ENG-03 至 ENG-11 全部描述为尚未实现；但技术实现和 ENG-00 生产准入/真机验收仍须分开。

### 已进入根工程并通过自动化验证的部分

- CharacterMotor、PlayerState、CameraController、InputAdapter、InputRouter、PlayerInputBridge；
- 动态触控摇杆、LOOK、跳跃、欢笑、情境交互输入；
- ExpressionSystem、TargetResolver、WorldInteraction；
- ResonanceSeed、SeedLandingZone、BounceSurface、ContactGate；
- Checkpoint、LevelFlow、CompletionZone、ProgressSnapshot、SaveRepository；
- 阿笑首版反馈/交互；
- 首关灰盒集成场景与输入/玩家运行时验证场景。

### 当前控制问题收敛状态

- 动态摇杆已实现：按下显示、松开/取消隐藏，触点位置作为本次摇杆中心。
- MOVE/LOOK 触点归属隔离及左右多指并行已有自动化回归。
- 玩家转向与 CameraRig yaw 解耦。
- 摇杆上下方向映射已修正，方向回归测试纳入完整 CI。
- Godot 4.7.2 Stable 完整 CI：Run `47264520393`，精确验证提交 `f16a0938ed4190f651a4db7ab6baca5f498edaf0`，**798/798 断言通过**。
- 当前分支 HEAD `930c08c9529097808184322504d98694438ebafc`；其后续提交只更新文档。

### ENG-00 仍未通过的硬门槛

1. 当前分支在 iQOO 13 / Godot Android Editor 4.7.2 Stable 的干净导入、运行与重开；
2. 方向修复后的手机复测（用户此前确认其他触控行为正常，当前只待摇杆上下/斜向方向确认）；
3. 当前工程非 Gradle APK 导出、独立安装和重启；
4. 真机完成核心首关闭环与失败恢复；
5. safe-area、Android 暂停/恢复、帧率/帧时间、温度与长时间稳定性证据。

因此，代码模块已经实现或自动化通过，不代表 ENG-00 生产准入已经通过；也不允许提前宣布正式产品切片完成。运动、跳跃、镜头、表达和种子弹跳参数继续冻结，直到目标设备手感验收完成。



## 11. 2026-12-04 当前工作包状态校正

本节覆盖本文开头“正式工程与本文任务仍未实现/运行”、第 8 节旧“尚未具备”清单，以及 ENG-00 未完成前所有任务均不存在的过时理解。工作包定义和依赖关系继续有效，但当前根目录技术灰盒已经实现了多个工作包的核心内容。

| 工作包 | 当前状态 | 证据/边界 |
|---|---|---|
| ENG-00 | 关键 Android-first 验收项目通过；ENG-00I 量化采样暂停；ENG-00J 未签核 | iQOO 13 真机核心路线、APK 冷启动存档、越界恢复和干净恢复通过；815/815 CI。温度正常为用户观察，不等于量化性能数据 |
| ENG-01 | 未启动（正式生产工程骨架） | 当前根工程是技术灰盒，不因已有代码自动视为正式生产骨架 |
| ENG-02 | 技术灰盒场景已存在 | 首关灰盒与验证场景已实现；正式空间内容仍未制作 |
| ENG-03 | 技术灰盒已实现并验证 | CharacterMotor/PlayerState、跳跃、落地、外部冲量、重生清理；自动化与真机控制通过 |
| ENG-04 | 技术灰盒已实现并验证 | CameraController/CameraRig、跟随和 LOOK；真机 MOVE/LOOK 隔离通过；高级遮挡策略仍不等于完整产品相机 |
| ENG-05 | 技术灰盒已实现并验证 | 动态摇杆、多点触控归属、跳跃/欢笑/互动和 HUD safe-area；目标机基础控制通过 |
| ENG-06 | 技术灰盒已实现并自动化验证 | TargetResolver、WorldInteraction、pulse token 与失败结果边界 |
| ENG-07 | 技术灰盒已实现并自动化验证 | ResonanceSeed 状态机、有效落地、Returning 和 bounce reservation |
| ENG-08 | 技术灰盒已实现并验证 | 欢笑脉冲完整链路；首关核心路线真机通过 |
| ENG-09 | 技术灰盒已实现并自动化/真机验证 | 蘑菇与种子弹跳请求由 Motor 结算；首关路线通过 |
| ENG-10 | 技术灰盒首条路线已实现并真机通过 | 激活种子、有效落地、弹跳抵达高台；不代表正式纵切片内容完成 |
| ENG-11 | 最小进度/存档技术实现已完成并验证 | 版本化快照、原子写入/备份回滚、完整首关跨独立进程恢复；Android APK 强停冷启动通过 |
| ENG-12 | 最小阿笑反馈已实现 | 有限行为/反馈存在；更完整伙伴自主行为与玩家体验观察未完成 |
| ENG-13 | 部分通过/部分暂停 | 真机触控、安装、恢复、失败重生通过；用户暂停量化性能/温度采样；长期压力数据未采集 |

### 当前执行约束

1. 不重复执行用户已通过的基础控制、首关路线、存档冷启动、最新 HEAD 干净恢复和越界恢复测试。
2. 不因 ENG-00I 量化采样暂停而继续要求用户操作手机；若后续出现卡顿或发热问题再恢复针对性测量。
3. ENG-00J 尚未签核前，不启动正式 ENG-01；可继续进行设计审查、代码审查、测试质量与不改变已冻结玩法参数的安全修复。
4. 不将技术灰盒工作包状态等同于正式产品交付；每个模块仍须区分技术实现、自动化、真机和玩家体验证据。


## 12. PulseToken 会话级幂等记录修复（2026-12-04）

### 审查发现

此前 TargetResolver 的 resolution cache 与 WorldInteraction 的 settlement ledger 都采用 256 条 FIFO 淘汰策略。超过容量后，旧 PulseToken 的解析结果和结算记录会被删除；如果同一 token 被重放，系统可能重新解析当前世界状态，甚至再次调用目标效果。这与“一个 PulseToken 在同一会话中只解析、结算一次”的核心契约冲突。

### 修复

- TargetResolver 不再按条数淘汰解析记录；每个 token 的原始 TargetResolveResult 在会话期间保留。
- WorldInteraction 不再按条数淘汰结算记录；同一 token 重放始终返回第一次结算结果。
- 明确的会话边界仍由 `WorldInteraction.clear_session_ledger()` 清理 ledger 与 resolver cache；场景/会话销毁也会释放对象。
- 新增 `tests/world/pulse_idempotency_lifetime_test.gd`：生成 270 个唯一 token（超过原 256 容量），再移动目标并重放最早 token，验证解析结果仍是原结果、结算仍为原结果、目标接收次数不增加。
- CI 新增独立回归步骤，使用 Godot 4.7.2 Stable 执行该测试。

### 资源边界

记录量现在随单次会话内有效表达次数线性增长，而不是固定 256 条。首关单次游玩规模很小；如未来引入长时间无缝世界或高频表达，需要基于实际会话生命周期设计分段/持久化幂等键方案，不能简单恢复 FIFO 淘汰而破坏契约。

### 验证状态

GitHub Actions Run `47279501901`（commit `4c893d1913720b3af13542fcdd70f9699b90fcd4`）已 completed / success。新回归 6/6 通过；原有 InputRouter 41、TouchControls 49、Player Runtime 79、Seed Bounce 483、First Encounter 76、Completion Zone 18、Progress Repository 30、LevelFlow Save 25 均通过；Writer/Reader 跨进程存档测试步骤也成功。完整断言数在原 815 基线上新增 6 项，为 **821/821，0 failed**。测试清理修正后未再出现 ObjectDB/resource 泄漏警告。


## 13. 2026-12-09 替代路线与伙伴表现回归证据

提交 `7096de0ee1bdb2dfcd47503454f406f6d65d1590` 的 Godot 4.7.2 Stable Runtime Validation Run **48211583315** 与 Android Debug Build Run **48211583310** 均成功。

本轮新增/强化的替代路线物理测试从原始出生点开始，不传送到起跳位置；等待真实接地后步行到开阔起跳区，依次通过三个真实 StaticBody3D 石阶到达原有 HighPlatform。四段跳跃都由 CharacterMotor 与 move_and_slide 执行，并验证目标平台落点碰撞体；最终仍由原 CompletionZone 产生完成事实。测试还确认 ResonanceSeed 仍为 Dormant，未伪造种子激活里程碑。

结果：
- 替代路线测试 54/54；
- 首遭遇场景 144/144；
- 阿笑独立移动/手部结构与手势 75/75；
- 章节共享运行时遭遇集成 83/83；
- CompletionZone 物理边界 18/18；
- LevelFlow 存档事务 37/37；
- 跨进程存档 Writer 6/6、Reader 8/8；
- Runtime Validation 全工作流成功；Android Debug Build 成功。

阿笑测试明确检查左右 Hand 节点存在、左右手各有五个手指网格，并检查欢笑时双手均产生可见世界位移；这属于场景节点/运行时数值自动化断言，不代替真机画面检查。

**状态边界：** 自动化与 Android CI 构建通过；未进行本轮 Android 真机替代路线视觉/操作验收。ENG-00J 仍未签核，ENG-01 仍未启动。后续继续限于设计一致性、代码审查、技术灰盒和自动化质量，不越过生产工程准入门槛。
