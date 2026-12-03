# 《表情包大作战》工程实施基线与任务拆解 v0.1

> 日期：2026-12-03  
> 状态：工程准备规格；未绑定最终引擎，未创建正式 3D 工程，未实现或运行本文中的任务。  
> 用途：将产品、架构和核心原型规格转成可执行的工程任务，避免正式开工后边写边改架构。

## 0. 当前工程决策

1. 正式产品是第三人称 3D 卡通奇幻动作冒险手游；旧网页 Prototype 4.1-R 只作为历史机制实验，不迁移为正式客户端。
2. Unity 6 + URP 与 Godot 4.x 仍是候选。Godot Android Editor 4.8 RC1 已完成部分手机工作流验证，但复杂节点重排与跨脚本运行时调试尚未完成；不能据此冻结 Godot。
3. iQOO 13 已证明可运行 Gate 0 最小工程 APK，但这不等于正式游戏工程或正式控制器通过。
4. 当前用户以 Android 手机作为可用操作设备。不得把桌面开发环境视为已经存在；不得要求用户在手机上继续完成复杂场景树重排或运行时调试。
5. 在有可用桌面/远程桌面环境前，继续完成工程准备、接口设计、风险拆解与文档一致性工作；不制造一个无法可靠构建和验证的“正式工程”。
6. 不修改 main；所有工程准备提交只进入开发分支。

## 0.2 ENG-00 决策与退出条件

正式引擎选择与 ENG-01 准入统一遵循 [ENG-00 引擎决策与退出条件 v0.1](ENG-00-ENGINE-DECISION-AND-EXIT-CRITERIA-v0.1.md)。Godot Android Editor 4.8 RC1 的手机端部分通过只证明最小样本在该预览版上的有限可行性，不代表长期生产环境通过；Godot Stable 与 Unity 6 + URP 必须在同一灰盒、同一目标 Android 设备和可比较条件下完成验证。ENG-00 未通过前，不启动 ENG-01，不创建正式生产工程。评分必须有证据，未测项不得主观补分；任何硬门槛失败均阻止引擎冻结。

## 0.3 ENG-00 共用灰盒对照测试

Unity 6 + URP 与 Godot Stable 的对照必须执行 [ENG-00 共用灰盒对照测试合同 v0.1](ENG-00-COMMON-GRAYBOX-TEST-CONTRACT-v0.1.md)。合同统一了场景尺寸、角色/摄像机/触控参数、玩家运动、世界交互、种子状态、失败恢复、Android 构建、性能测量、开发效率任务和停止条件。正式测试前锁定合同版本；任何参数变更必须同步两套工程并重测受影响用例。合同文档完成不代表测试通过。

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
| ENG-00 | 环境与引擎决策 | 可复现桌面/远程构建环境、引擎对照记录 | 无 | Unity/Godot 用同一空场景完成目标机构建与启动；记录版本、包体、帧率/温度与工作流 |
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

- ENG-00 未通过，不启动 ENG-01 的正式引擎工程实现。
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
- 可用的桌面/远程桌面开发与构建环境；
- 最终引擎冻结；
- 正式 3D 工程骨架；
- Character Motor、Camera Rig、正式触控 UI；
- 欢笑脉冲、共振种子和核心可玩闭环的生产实现；
- 完整的自动化与 Android 真机回归流水线。

### 当前推进策略
电脑环境现已恢复，下一步先执行 [ENG-00A 电脑开发环境盘点 Runbook](ENG-00A-PC-ENVIRONMENT-INVENTORY-RUNBOOK-v0.1.md)，审查 OS/硬件/Git/Godot/Unity/Android 工具链实际结果；在此之前不假设任何引擎已安装或构建链路可用。

ENG-00A 通过后，分别验证 Godot Stable 与 Unity 6 + URP 的导入、角色移动/摄像机、Android 构建和目标机运行，再执行同条件灰盒比较。不能仅因某个编辑器在手机上更方便就做引擎选择。手机 Gate 0 样本保留不动；不要求用户再做手机端复杂编辑操作。

## 9. 与既有规格的关系

- 本文件负责工程任务顺序、目录基线、模块所有权和完成证据。
- [CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md](CORE-LOOP-MODULE-INTERFACE-CONTRACT-v0.1.md) 负责核心闭环模块端口、状态所有权、依赖方向、命令/结果/事实语义、token 幂等、时间边界及测试映射；实现时必须遵守该契约。
- 3D-CORE-ARCHITECTURE-v0.1.md 负责模块职责、状态机和玩法数据流。
- PLAYER-CONTROLLER-CAMERA-INPUT-SPEC-v0.1.md 负责运动/镜头参数和 PC-01 至 PC-14。
- FOREST-PHYSICS-INTERACTION-SPEC-v0.1.md 负责蘑菇、种子、弹跳和 PHY 测试。
- CORE-PLAYABLE-PROTOTYPE-SPEC-v0.1.md 负责首个切片的空间、流程、对象和 Gate 验收。
- 若文档发生冲突，以项目总纲的产品方向为准；实现细节必须在编码前更新相关规格，不得静默偏离。

**工程的第一个成功不是写出很多代码，而是在目标手机上稳定跑通一个真正可玩的、可恢复的核心闭环。**
