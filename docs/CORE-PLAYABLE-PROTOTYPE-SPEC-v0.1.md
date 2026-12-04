# 核心可玩原型实施规格 v0.1

> 适用：《表情包大作战》第一章《你为什么笑？》
> 状态：正式产品级切片规格；Godot 4.7.2 Stable 已冻结。仓库中已有首关技术灰盒与自动化闭环，但当前工程尚未完成 iQOO 13 / Android Editor 4.7.2 Stable 实机验收，也不代表正式美术/完整内容已完成。
> 执行环境与准入顺序：见 [Android-first 开发路线与 ENG-00 执行计划](ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md)。
> 目标：将核心设计收敛成真正可在目标手机运行、可重复、可恢复的 3D 核心切片。

## 0. 决策摘要

首个原型只验证一个问题：

**玩家能否通过舒适的第三人称移动与跳跃，使用欢笑脉冲激活共振种子，再借种子抵达一个原本无法直接到达的高处？**

本原型不等于第一章完整内容，不包含喜爱、怀疑、坚定、小怂 AI、吓人团、模仿者或完整村落。

交付顺序固定：
1. 玩家移动、转向、跳跃、镜头；
2. 蘑菇作为低风险移动/跳跃教学物；
3. 欢笑脉冲目标解析与种子激活；
4. 种子受控飞行、落地、成为弹跳面；
5. 玩家利用种子到达高台；
6. 失败复位、检查点和最小进度记录；
7. 阿笑只加入最小可读行为，不阻塞核心玩法。

任何阶段若操控或因果体验不成立，不得靠增加剧情、特效或新机关掩盖问题。

## 1. 首个场景边界

### 1.1 场景构成

只制作一块连续的小型灰盒空间，包含：
- StartSafeGround：玩家出生与基础移动教学区；
- RootArch：入口地标与简单转向/跳跃引导；
- ElasticMushroom_A：一株稳定弹性蘑菇；
- SeedNest_A：共振种子初始窝点；
- PulseObservationPad：玩家站稳、观察并施放欢笑脉冲的平台；
- SeedLandingZone_A：种子预设有效落地区；
- TargetHighPlatform：玩家最终抵达的高台；
- SafeRecoveryGround：所有失败都能返回的安全地面；
- Checkpoint_A：局部检查点；
- Asha_Prototype：阿笑占位角色与有限状态；
- OptionalMemoryPickup_A：高台上的可选经历碎片/观察点。

不制作整张森林，不制作村落居民，不制作远景可交互地标。背景可以有低成本轮廓，但不得形成虚假可达承诺。

### 1.2 空间路线

主路线：

StartSafeGround → RootArch → ElasticMushroom_A / PulseObservationPad → SeedNest_A 激活 → SeedLandingZone_A → TargetHighPlatform

安全回路：

任意失败点 → SafeRecoveryGround → Checkpoint_A 附近重新尝试

关键约束：
- 玩家首次看到种子和目标高台时，能够理解两者存在空间关联；
- 施放欢笑脉冲前，玩家必须有安全站立位置；
- 种子落地后不要求玩家抢时间；
- 高台不是窄边缘平台，目标落地区必须有足够容错；
- 不允许主线依赖隐藏弹跳、不可见吸附或自动传送。

### 1.3 对既有文档的统一解释

既有物理规格里的“蘑菇 → 观察平台 → 脉冲种子 → 种子弹跳”是首选教学顺序。首次遭遇文档中“先从蘑菇或普通跳跃抵达观察点”统一解释为：蘑菇是推荐路线，普通低台阶/缓坡是安全替代路线。两者都不得阻断主线。

## 2. 场景对象层级与职责

以下是逻辑层级，不要求引擎中必须使用相同节点名称：

- PrototypeLevel
  - Geometry
    - StartSafeGround
    - RootArch
    - ObservationPad
    - LandingZone
    - TargetHighPlatform
    - SafeRecoveryGround
  - Player
    - InputAdapter
    - PlayerState
    - CharacterMotor
    - CameraRig
    - ExpressionController
    - AnimationPresenter
  - WorldObjects
    - ElasticMushroom_A
    - ResonanceSeed_A
    - Checkpoint_A
    - OptionalMemoryPickup_A
  - Characters
    - Asha_Prototype
  - LevelSystems
    - TargetResolver
    - WorldInteraction
    - LevelFlow
    - SaveRepository
    - FeedbackPresenter

对象职责：
- 玩家位置、速度、跳跃和受力只由 Character Motor 结算。
- 蘑菇与种子只提交受控的弹跳请求，不直接写玩家位置/速度。
- Expression Controller 只发起能力请求，不直接引用场景中的具体种子对象。
- Target Resolver 只负责选目标，不改变世界状态。
- World Interaction 校验目标状态并执行一次有效交互。
- Level Flow 只根据已经发生的事实推进流程。
- Animation/Feedback 不得决定碰撞、激活、完成或存档。
- Save Repository 不保存临时刚体速度、粒子状态或每帧坐标。

## 3. 玩家控制与镜头实现边界

### 3.1 输入意图

Input Adapter 输出以下标准化意图：
- MoveVector2
- LookDelta
- JumpPressed
- JumpReleased
- ExpressionPressed(expressionId)
- ExpressionReleased(expressionId)
- InteractPressed
- PausePressed

首原型只开放移动、镜头、跳跃、欢笑和情境互动。暂不做能力组切换。

### 3.2 触控布局

- 左下虚拟摇杆；
- 右侧大面积镜头拖动区；
- 右下跳跃按钮；
- 当前只有一个欢笑按钮，靠近跳跃但保持触控间距；
- 情境互动只在有效目标附近显示；
- 镜头区触点、摇杆触点和按钮触点按开始位置锁定归属；
- 手指跨区滑动不得抢占其他控件；
- 任何时刻首原型不要求三种以上同时操作。

### 3.3 控制器参数

以 PLAYER-CONTROLLER-CAMERA-INPUT-SPEC-v0.1.md 的首轮建议值作为初始配置，不把它们视为已验证：
- 地面最大速度约 4.6 m/s；
- 起步加速度约 18 m/s²；
- 松杆减速度约 22 m/s²；
- 转向上限约 540°/s；
- 空中方向控制约 40%；
- 跳跃初速度约 7.1 m/s；
- 重力约 18 m/s²；
- coyote time 约 0.10 s；
- jump buffer 约 0.12 s；
- 摄像机距离约 4.2 m、目标高度约 1.6 m。

如果实际控制器不支持稳定的固定物理步进或碰撞回调去重，应先解决底层问题，不得继续叠加交互。

## 4. 核心交互状态机

### 4.1 弹性蘑菇

状态：
Idle → Compressing → Charged → Releasing → Recovery → Idle

规则：
- 只有有效顶部接触触发压缩；
- 接触期间只记录一次有效落地；
- 蘑菇离开接触/玩家起跳时最多提交一次 BounceImpulseRequest；
- 边缘擦碰不能产生完整弹射；
- 蘑菇不直接修改玩家运动状态；
- 形变网格与稳定碰撞面分离。

首原型可先做纯教学形变；若加入蘑菇弹射导致控制难以判断，先保留形变反馈、暂缓额外弹射强度。

### 4.2 欢笑脉冲

请求数据：
- expressionId = laugh_pulse
- origin
- direction
- range
- pulseToken

目标解析：
1. 只查询声明 ResonantReactive 的目标；
2. 目标必须在有效距离内；
3. 优先视线中心附近的有效目标；
4. 检查遮挡与目标状态；
5. 每个 pulseToken 最多返回一个目标。

首轮建议有效距离 6 m、中心优先角 12°、最大容许角 22°，均待实测。

若没有目标：
- 不改变任何对象状态；
- 不扣除永久资源；
- 提供轻量未命中反馈；
- 玩家可立即再次尝试。

### 4.3 共振种子

状态：
Dormant → Resonating → Launched → Airborne → Landed → Resetting → Dormant

规则：
- 只有 Dormant 接受一次有效脉冲；
- 同一脉冲不得激活多个目标；
- Resonating 只提供命中确认，不允许重复叠加；
- Launched/Airborne 使用受限轨迹和速度上限；
- 落入 SeedLandingZone_A 后进入 Landed；
- 落入无效区域或飞行超时后进入 Resetting；
- Landed 保持足够时间供玩家观察和操作，不设紧迫倒计时；
- 重复脉冲、重复碰撞必须幂等。

首轮发射速度、向上/水平分量、最长飞行时间等，采用物理交互规格的建议值作为调参起点；必须通过实际灰盒验证，不允许把数字当作定稿。

### 4.4 种子弹跳面

- 仅接受从上方进入的有效玩家落地；
- 侧面接触不触发；
- 一次接触只提交一次弹跳请求；
- Motor 统一限制垂直速度，不允许弹跳无限叠加；
- 弹跳后玩家仍能进行有限空中修正；
- 种子保持可用，失败不消耗种子；
- 玩家落空与种子复位互不阻塞。

## 5. 阿笑最小行为范围

阿笑在核心原型中不是完整伙伴 AI，只需让玩家读懂它在关注同一件事。

状态：
Idle → AttemptHelp → NoticePlayer → Demonstrate → ReactToSeed → Celebrate/Observe

规则：
- AttemptHelp：阿笑试图推动弹性植物，失败后停顿；
- NoticePlayer：玩家进入范围后转向并招手；
- Demonstrate：只播放一次不完整笑声示范；
- ReactToSeed：种子发射时看向种子并做短促追随动作；
- Celebrate/Observe：玩家登上高台后在地面庆祝或抬头观察。

不做：
- 自由导航全地图；
- 动态规划复杂路线；
- 战斗、跟随战斗或伙伴技能；
- 复杂对话树；
- 好感度数值；
- 长期日程与记忆模型。

阿笑不得抢走玩家控制权。任何动作都不能锁住玩家观看长过场。

## 6. 关卡流程与进度事实

建议流程状态：
1. prototype_started
2. movement_intro_completed
3. observation_pad_reached
4. laugh_pulse_unlocked
5. seed_activated
6. seed_landed_valid
7. seed_bounce_used
8. target_high_platform_reached
9. optional_memory_pickup_collected
10. prototype_completed

其中 optional_memory_pickup_collected 不作为完成必要条件。

事实写入规则：
- 输入被按下不等于教学完成；
- 脉冲播放不等于种子激活；
- 种子发射不等于有效落地；
- 玩家触碰高台侧面不等于抵达；
- 只有玩家稳定进入高台有效区域才记录完成；
- 每个关键事实幂等写入；
- 重载后从最近检查点重建临时对象状态。

## 7. 失败恢复

| 失败 | 处理 |
|---|---|
| 玩家跌落 | 返回最近安全落脚点，清空冲突输入 |
| 蘑菇重复触发 | 忽略重复接触令牌，不叠加弹射 |
| 脉冲未命中 | 轻反馈，保留种子状态 |
| 种子落错区域 | 自动沿安全轨迹回窝 |
| 种子飞行超时 | 自动回窝，不要求玩家追逐 |
| 玩家和种子同时跌落 | 分别恢复，不互相等待 |
| 玩家离开教学区 | 保留已完成事实；返回后按状态恢复，不重复强制教学 |
| 存档损坏/版本不兼容 | 使用安全默认档和最近检查点，不永久软锁 |

目标：失败后 3 秒内重新可操作；这是待实测目标，不是已达成事实。

## 8. 开发分阶段与验收门槛

### Gate 0 — 工程/设备准备
必须先有可用桌面开发与构建环境、目标 Android 设备、版本管理和可复现构建流程。
通过标准：能构建并运行一个空场景到目标设备。引擎未冻结前不进入大规模制作。

### Gate 1 — 移动手感
只包含灰盒地面、墙体、玩家、镜头、摇杆和跳跃。
通过标准：
- PC-01 至 PC-14 全部有运行记录；
- 连续普通跳跃稳定；
- 镜头碰撞不穿墙、不突跳；
- 多指触控无明显抢占；
- 跌落恢复无卡死。
如果没有 Android 设备测试记录，不得通过移动端门槛。

### Gate 2 — 蘑菇与落点
加入一株蘑菇、宽平台和安全回落区。
通过标准：
- 蘑菇只对有效顶部接触响应；
- 不重复弹射、不横向异常弹飞；
- 玩家能预测跳跃结果；
- 不依赖正式美术或特效。

### Gate 3 — 欢笑与种子
加入一个种子、欢笑按钮、Target Resolver 和 World Interaction。
通过标准：
- 有效命中稳定激活；
- 未命中不改变世界状态；
- 同一脉冲最多激活一次；
- 种子不会飞出可恢复区域；
- 种子落地后稳定成为弹跳面。

### Gate 4 — 完成路线
接通种子弹跳到高台、检查点、失败复位和最小存档。
通过标准：
- 未看过说明的测试者能通过环境反馈理解主要因果；
- 连续尝试结果可预测；
- 失败后快速恢复；
- 完成状态重载后保持正确；
- 可选奖励不阻断主线。

### Gate 5 — 阿笑与体验观察
最后加入阿笑最小行为和必要视听反馈。
通过标准：
- 阿笑不锁玩家控制；
- 不依赖对白也能理解其在帮助；
- 玩家能描述自己做的动作如何改变种子；
- 记录首次移动时间、种子激活尝试数、登高尝试数、失败恢复时间和主观乐趣反馈。

## 9. 测试清单与证据

核心原型至少覆盖：
- 控制器：PC-01 至 PC-14；
- 物理：PHY-01 至 PHY-16；
- 进度：首次进入、能力解锁、种子激活、有效落地、高台抵达、失败重试、退出重进、存档迁移；
- 触屏：摇杆+镜头、摇杆+跳跃、镜头+表达、按钮连续点击、屏幕边缘/安全区；
- 稳定性：低帧率、暂停恢复、切后台恢复、重复碰撞、场景重载。

每次测试记录：
- 引擎与版本；
- 构建 SHA/版本号；
- Android 设备型号与系统版本；
- 测试用例 ID、步骤、预期、实际结果；
- 复现步骤与视频/截图（如有）；
- 结论：通过/失败/阻塞/未测。

没有真实执行记录的项目统一标记“未测”，不能根据文档存在或代码写完推断通过。

## 10. 暂缓范围

核心原型不包含：
- 完整六区地图；
- 喜爱、怀疑、坚定；
- 表达组合；
- 小怂、吓人团、模仿者；
- 完整表情簿和收藏系统；
- 通用 AI、行为学习或任意动作录制；
- 战斗、装备、技能树、货币、商城；
- 联机、云存档和在线服务；
- 正式角色模型、复杂动画、配音和大规模特效。

## 11. 当前阻塞与下一步

正式引擎已冻结为 Godot 4.7.2 Stable + GDScript + Android Mobile Renderer；执行路线采用 Android-first，不要求先恢复 Windows PC，也不再进行 Unity/Godot 双引擎对照。

仓库已有首关技术灰盒集成场景和自动化核心闭环，但当前分支工程尚未在 iQOO 13 / Godot Android Editor 4.7.2 Stable 完成导入、运行、非 Gradle APK、独立启动和完整真机闭环验收。自动化结果不能替代设备验收。

下一步：
1. 按 [Android-first 开发路线与 ENG-00 执行计划](ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md) 完成当前工程导入、运行与导出验证；
2. 在目标设备实测触控、完整玩法、失败恢复、存档和性能；
3. 根据真实设备反馈修正安全区、UI 布局或可复现缺陷；物理参数保持冻结，除非用户实测明确暴露手感问题；
4. ENG-00 全部硬门槛通过后，再按 Gate 1 → Gate 5 顺序整理和推进正式产品切片，不跨门槛堆内容。

**核心判断标准：玩家因为自己的操作而理解世界回应了自己，并愿意再尝试一次。**
