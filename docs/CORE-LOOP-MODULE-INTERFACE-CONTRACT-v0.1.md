# 核心闭环模块接口契约 v0.1

> 日期：2026-12-03
> 状态：引擎无关的接口与依赖契约；仅完成设计，未实现、未构建、未运行测试。
> 上位规则：[工程设计审计：核心闭环契约收敛](ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md)。
> 验收口径：[核心原型验收基线](CORE-PROTOTYPE-ACCEPTANCE-BASELINE-v0.1.md) 与 [ENG-00 共用灰盒对照测试合同](ENG-00-COMMON-GRAYBOX-TEST-CONTRACT-v0.1.md)。

## 0. 本文件的约束力

本文件把 P0-01 至 P0-04 转换为模块端口、数据结构、依赖方向、时间语义和测试映射。它不选择 Unity 或 Godot，不规定具体脚本语言、节点类型或引擎 API。

发生冲突时：
1. 产品范围与玩家体验以项目总纲为准；
2. 核心玩法权责以工程设计审计 P0 契约为准；
3. 本文件补充模块间接口与时序，不得放宽上位规则；
4. 引擎适配实现不得改变上述语义。若确需改变，先更新规格并提升版本，再编码。

**接口契约不是要求“一模块一脚本”。** 一个实现单元可以承载多个低耦合职责；拆分依据是状态所有权、独立测试价值和依赖方向，而不是类/文件数量。

## 1. 架构边界与依赖方向

### 1.1 逻辑层次

- 输入适配层：InputAdapter。
- 玩家动作与运动层：PlayerState、CharacterMotor、CameraRig。
- 表达与交互层：ExpressionController、TargetResolver、WorldInteraction。
- 世界对象层：ResonanceSeed、BounceSurface、ContactGate。
- 关卡与持久化层：LevelFlow、Checkpoint/Recovery、SaveRepository。
- 表现层：AnimationPresenter、FeedbackPresenter、UI Presenter。

### 1.2 允许的依赖方向

```text
InputAdapter ──> PlayerState ──commands──> CharacterMotor
      │                 ▲                       │
      └──> CameraRig    └──── MotorSnapshot ────┘

PlayerState ──permission/context──> ExpressionController
ExpressionController ──ResolveRequest──> TargetResolver
TargetResolver ──ResolveResult───────> ExpressionController
ExpressionController ──InteractionCommand──> WorldInteraction
WorldInteraction ──Activate(token)──> ResonanceSeed
ResonanceSeed ──BounceSurface state/config──> ContactGate
ContactGate ──BounceImpulseRequest──> CharacterMotor

CharacterMotor / ResonanceSeed / WorldInteraction
        └── confirmed facts ──> LevelFlow ──> SaveRepository

MotorSnapshot / confirmed gameplay facts
        └──> AnimationPresenter / FeedbackPresenter / UI Presenter
```

图中回传的只读快照/事实不构成反向写权限。模块不得通过持有对方内部对象引用绕过接口。

### 1.3 禁止依赖

- Presenters 不得依赖 SaveRepository 写入能力，不得反向调用玩法模块改变结果。
- CharacterMotor 不得依赖 UI、动画、表达类型或具体种子类。
- PlayerState 不得写 Motor 内部位置、速度、接地变量。
- ExpressionController 不得直接引用并修改 ResonanceSeed。
- TargetResolver 不得调用目标的 Activate/ApplyImpulse 等变更方法。
- ResonanceSeed、BounceSurface 不得写玩家 Transform/velocity。
- LevelFlow 不得依赖输入按钮、动画事件或特效完成回调作为进度事实。
- SaveRepository 不得保存临时目标句柄、触点、种子飞行状态或每帧运动状态。
- 不建立无约束全局事件总线；首切片使用明确接口调用和窄范围事实订阅即可。

## 2. 模块接口与状态所有权

| 模块 | 拥有的权威状态 | 输入端口 | 输出端口/事实 | 明确禁止 |
|---|---|---|---|---|
| InputAdapter | 当前触点到控件的绑定、输入采样缓存 | 设备触控/按键/生命周期 | InputIntent、InputCancelled | 写玩家运动或世界状态 |
| PlayerState | 动作许可、动作阶段、取消规则 | InputIntent、MotorSnapshot、受击/交互结果 | MotorCommand、ExpressionPermission、状态事实 | 写位置/速度/grounded |
| CharacterMotor | 玩家位置、速度、接地、运动积分与运动结果 | Move/Jump/ExternalImpulse/Stop/ResetMotion | MotorSnapshot、Landed、OutOfBounds、ImpulseApplied | 读取 UI 或解释表达玩法 |
| ExpressionController | 当前表达动作阶段、单次释放生命周期 | 输入意图、PlayerState许可、能力配置 | ResolveRequest、InteractionCommand、ExpressionOutcome | 直接修改目标 |
| TargetResolver | 单次查询的临时计算上下文，不拥有世界状态 | ResolveRequest、世界查询接口 | ResolveResult | 激活目标、施加冲量、重试选目标 |
| WorldInteraction | token 结算记录/幂等账本 | InteractionCommand、目标能力接口 | InteractionResult、Accepted事实 | 写玩家速度或接管目标内部 FSM |
| ResonanceSeed | 种子权威 FSM、种子运动参数 | Activate(token)、物理/计时事实、Reset | SeedStateChanged、SeedLandedValid、Returning | 写玩家运动或存档 |
| BounceSurface | 可接触有效区域与表面配置 | SeedState、碰撞接触候选 | ContactCandidate | 直接给玩家施加冲量 |
| ContactGate | 当前接触边沿与已消费 contact_token | ContactCandidate、种子可用状态 | BounceImpulseRequest 或 Rejected | 修改玩家速度、推进关卡 |
| LevelFlow | 关卡阶段、已确认里程碑集合 | 已确认玩法事实、检查点事实 | MilestoneCommitted、CompletionChanged | 消费输入意图/动画事件 |
| SaveRepository | 已持久化 ProgressSnapshot 版本 | Save/Load 请求 | SaveResult、LoadedSnapshot | 决定玩法是否成功 |
| Presenters | 仅表现缓存 | 只读快照/事实 | 动画、音效、VFX、UI | 反向改变玩法事实 |

### 2.1 InputAdapter

建议端口：
- `OnPointerDown(pointerId, position)`：按下时确定并绑定唯一控件归属。
- `OnPointerMove(pointerId, position)`：只更新原控件，不因跨区改变归属。
- `OnPointerUp(pointerId)`：释放并清理绑定。
- `OnFocusLost(reason)`：清空所有触点与缓存输入，发出 InputCancelled。

输出为规范化意图，不直接传递引擎原始事件对象。触点异常结束按取消处理；表达按下与释放必须由同一 pointerId 配对。

### 2.2 PlayerState

输入是 InputIntent 和只读 MotorSnapshot。它判断当前动作是否允许，并输出明确命令，不操作 Motor 内部字段。

Motor 事实是运动状态的最终依据。例如动画报告 Landing，但 MotorSnapshot.grounded=false 时，PlayerState 不得进入 Grounded。重生期间先进入恢复/锁定动作阶段，待 Motor.ResetMotion 完成并返回新快照后才恢复正常许可。

### 2.3 CharacterMotor

唯一写入玩家运动结果。建议命令：
- `Move(moveVector, sourceFrame)`
- `Jump(jumpRequestId)`
- `ExternalImpulse(impulseRequest)`
- `Stop(reason)`
- `ResetMotion(checkpointTransform, resetEpoch)`

每个物理 tick 输出不可变 MotorSnapshot，至少含：
- `tickId`
- `position`
- `velocity`
- `grounded`
- `verticalPhase`（Rising / Falling / Stable）
- `landedEventId?`
- `fallingOutOfBounds`
- `activeResetEpoch`

ResetMotion 必须清除线/角速度、外部冲量队列、跳跃缓存、移动输入缓存和旧接触状态，再设置检查点位置。旧 resetEpoch 的延迟命令必须拒绝，避免重生后旧冲量重新生效。

### 2.4 ExpressionController 与 TargetResolver

一次有效释放创建一个全局会话内唯一的 PulseToken。起手取消、受击取消、失焦取消都不创建结算 token。

ExpressionController 在释放边沿生成 ResolveRequest；Resolver 对该 token 执行且只执行一次查询。查询结果必须缓存到该 token 的生命周期记录，禁止下一帧重新查询并悄悄换目标。

ResolveResult 只能是：
- `Resolved(TargetHandle, selectionEvidence)`
- `Failed(NoTarget | OutOfRange | Occluded | Unsupported | TargetBusy)`

首切片排序固定为：能力兼容 → 视线无遮挡 → 夹角最小 → 距离最近 → 稳定实例 ID。稳定实例 ID 必须在同一场景会话内可重复比较，不得使用不稳定的容器遍历顺序作平局裁决。

目标句柄是短期引用，不得存档。WorldInteraction 在结算时必须再次校验句柄仍有效、对象仍启用、仍可接受该能力；校验失败返回 Rejected/InvalidState，不改变世界状态。此处是安全复核，不是重新选目标。

### 2.5 WorldInteraction

它是世界玩法效果唯一入口。对每个 PulseToken 维护单次结算记录：
- 尚未处理：允许开始校验；
- 处理中：重复提交返回 InProgress/同一事务结果，不启动第二次结算；
- 已接受/已拒绝：重复提交返回首次终态结果。

结算过程必须先完成 token 幂等检查，再校验 TargetHandle 和目标能力，最后调用目标的受控接口。只有目标明确返回 Accepted 才产生 SeedActivated 等事实。失败结果不得产生冲量、状态迁移或进度。

### 2.6 ResonanceSeed FSM

权威状态仅为：
`Dormant → Launched → Settling → BounceReady → Cooldown → Dormant`；
异常路径 `Launched / Settling → Returning → Dormant`。

- Activate(token) 仅在 Dormant 接受；重复 token 返回第一次处理结果。
- Resonating 仅为短暂表现，不是权威状态、不存档、不发里程碑。
- Airborne 仅为 Launched 内部表现/运动阶段。
- 进入 SeedLandingZone 后才可进入 Settling；达到接触、速度和姿态门槛后进入 BounceReady。
- 进入 BounceReady 的同一事务产生 SeedLandedValid 事实，不能由动画或区域触发器单独发出。
- 成功使用后进入 Cooldown；超时/无效落点/越界进入 Returning。
- 种子重建由关卡持久化事实决定，不恢复旧刚体速度。

### 2.7 BounceSurface 与 ContactGate

BounceSurface 只定义有效顶部区域、法线/容差和种子当前是否允许弹跳。ContactGate 将物理接触候选转换为一次性请求：
- 仅接受 BounceReady；
- 必须通过顶部法线/接触位置/相对运动判定；
- 以接触边沿创建唯一 ContactToken；
- 同一持续接触期间不得重复创建 token；
- 接触结束后才允许下一次独立接触候选；
- 每个 ContactToken 最多产生一个 BounceImpulseRequest。

Motor 最终仍需校验玩家状态、resetEpoch 和请求有效期。拒绝或过期请求不改变玩家速度。弹跳成功后由权威事实通知种子进入 Cooldown。

### 2.8 LevelFlow 与 SaveRepository

LevelFlow 只消费已确认事实：
- SeedActivated：WorldInteraction 已接受 Activate；
- SeedLandedValid：Seed FSM 已进入 BounceReady；
- PlayerReachedHighPlatform：玩家有效碰撞体进入高台完成区并稳定接触。

PulseAccepted 可用于诊断，不作为完成里程碑。主线完成条件只有 PlayerReachedHighPlatform。里程碑写入按稳定 ID 幂等。

SaveRepository 保存版本化 ProgressSnapshot。建议最小字段：
- `schemaVersion`
- `saveRevision`
- `checkpointId`
- `milestoneIds[]`
- `completedLevelIds[]`（仅实际需要时）
- `updatedAt`（诊断用途）

写入必须先写临时数据、校验成功后原子替换；失败保留最后有效档。未知里程碑忽略并记录诊断。加载后先恢复持久化里程碑，再重建临时世界对象。玩家位置、种子刚体状态、触点、目标句柄、动画进度和短期冷却不进入首切片存档。

## 3. 最小数据结构

| 类型 | 必需字段 | 说明 |
|---|---|---|
| PulseToken | sessionId, sequence | 单次有效释放唯一；取消不分配 |
| TargetHandle | stableInstanceId, generation | generation 防止对象销毁后句柄复用 |
| ResolveRequest | pulseToken, abilityId, origin, direction, maxRange, maxAngle | 查询输入快照 |
| ResolveResult | pulseToken, outcome, targetHandle?, failureCode?, evidence? | 对 token 一次性固定结果 |
| InteractionCommand | pulseToken, targetHandle, abilityId, effectPayload | 不含可变场景对象引用以外的隐藏状态 |
| InteractionResult | pulseToken, status, reason?, targetResult? | Accepted/Rejected/InProgress |
| MotorSnapshot | tickId, position, velocity, grounded, verticalPhase, landedEventId?, resetEpoch | Motor 只读事实 |
| BounceImpulseRequest | requestId, contactToken, impulse, sourceId, resetEpoch, expiresAtTick | 由 Motor 校验并结算 |
| SeedSnapshot | stableInstanceId, state, stateSinceTick, activationToken?, cooldownEndTick? | 运行时快照，不写长期档 |
| Milestone | milestoneId, sourceEventId, confirmedAt | 幂等进度事实 |
| ProgressSnapshot | schemaVersion, saveRevision, checkpointId, milestoneIds[] | 持久化稳定事实 |

所有 token/ID 必须在其声明作用域内唯一。跨场景会话的存档 ID 使用稳定业务 ID；运行时 token 绑定 sessionId，禁止把运行时对象地址当持久化 ID。

## 4. 命令、结果与事实事件

三者不可混用：

- **Command（命令）**：请求模块尝试做事，例如 Jump、Activate、ResetMotion。命令不代表成功。
- **Result（结果）**：该命令被接受、拒绝或处理中，例如 InteractionResult。
- **Fact/Event（事实事件）**：已经确认发生的事情，例如 Landed、SeedLandedValid、PlayerReachedHighPlatform。

规则：
1. 命令不能直接推进 LevelFlow。
2. 被拒绝的命令不得伪装成事实事件。
3. Presenters 只订阅事实/只读快照，不订阅意图并推断成功。
4. 事实事件带唯一 eventId/sourceEventId，消费方按 ID 去重。
5. 不需要跨模块广播的结果，优先同步返回，不为了“事件化”而增加全局总线。

## 5. 时间语义与竞态处理

### 5.1 输入帧与物理 tick

- InputAdapter 在渲染/输入帧采样意图，附带 inputSequence。
- PlayerState 对输入进行许可判定；Motor 在固定物理 tick 消费最新有效命令。
- MotorSnapshot 只描述某个已完成的 tick，不得把本帧预测位置当作已确认事实。
- 所有跳跃缓存、脉冲释放和冲量请求都需有创建序号与有效期，过期后丢弃。

### 5.2 PulseToken 生命周期

`Windup → Released(token assigned) → Resolved(once) → Settled(once) → Presented → Closed`

取消路径：
`Windup → Cancelled → Closed`，不创建 token、不解析目标、不产生世界效果。

同一 token 的 Resolver 结果不可变；WorldInteraction 幂等记录覆盖重复回调和重复命令。场景卸载时关闭未结算 token，不能在新场景复用。

### 5.3 种子落地与接触

- 物理检测确认进入落地区后进入 Settling。
- Settling 需连续满足冻结的物理 tick 条件，阈值由 P2 实测确定。
- 达标的物理 tick 原子地切换 BounceReady 并产生 SeedLandedValid。
- ContactGate 只在 BounceReady 生效。
- 接触边沿按物理接触对追踪；同一接触持续多 tick 不重复发请求。
- 玩家 ResetMotion 增加 resetEpoch；旧 epoch 的冲量请求一律拒绝。

### 5.4 关卡与存档顺序

事实确认 → LevelFlow 幂等登记里程碑 → SaveRepository 持久化 → Presenter 呈现持久化结果。
如果持久化失败，当前运行时已确认事实仍有效，但 UI 必须区分“本局已确认”与“存档成功”；不得谎报已持久化。重试写入不得重复奖励。

## 6. 失败、取消与恢复语义

| 情况 | 必须行为 | 禁止行为 |
|---|---|---|
| 输入触点异常结束/失焦 | 清空触点，Windup 取消 | 沿用旧输入或释放脉冲 |
| PlayerState 拒绝表达 | 返回拒绝原因，不分配 token | Resolver 仍执行 |
| Resolver 未命中/失败 | 固定失败结果，关闭 token | 每帧自动换目标 |
| 目标结算前失效 | WorldInteraction 拒绝 | 对附近另一个目标补命中 |
| 同 token 重复提交 | 返回首次/处理中结果 | 重复激活或叠加冲量 |
| 种子落点无效/超时 | Returning，最终回 Dormant | 卡在 Settling/BounceReady |
| 玩家侧碰种子 | 不产生 BounceImpulseRequest | 侧面弹射 |
| 玩家持续顶部接触 | 一个 ContactToken 只结算一次 | 每物理帧重复弹跳 |
| 玩家重生 | Motor 清除旧运动与输入，增加 resetEpoch | 旧冲量在重生后生效 |
| 玩家与种子同时失败 | 各自独立复位 | 互相等待对方完成 |
| 高台侧壁碰撞 | 不生成完成事实 | 仅凭碰撞回调通关 |
| 存档写入失败 | 保留最后有效档，记录错误并允许继续 | 覆盖有效档或重复发奖励 |

## 7. 自动化测试映射

### 7.1 单元测试（不依赖引擎场景）

| 测试组 | 最小测试 | 关联 |
|---|---|---|
| PlayerState | 动画落地但 Motor 未 grounded；受击取消 Windup；空中动作许可 | CONTRACT-01 |
| Token/Resolver | 一次释放一个 token；取消不分配；相同 token 只解析一次；稳定排序 | CONTRACT-02/03 |
| WorldInteraction | 重复提交幂等；目标失效拒绝；Rejected 不发事实 | CONTRACT-02/04 |
| Seed FSM | 非 Dormant 拒绝激活；无效落点 Returning；Settling 阈值边界；超时回窝 | CONTRACT-05 |
| ContactGate | 侧碰拒绝；持续接触只发一次；接触结束后新边沿可再次判断 | CONTRACT-06/07 |
| Motor | 冲量请求去重；过期/旧 resetEpoch 拒绝；ResetMotion 清缓存 | CONTRACT-01/08 |
| LevelFlow | 侧壁不完成；重复里程碑幂等；已确认事实不回滚 | CONTRACT-09/10 |
| SaveRepository | 原子替换失败保留旧档；未知 ID 忽略；损坏档回退；版本迁移 | CONTRACT-11 |
| InputAdapter | pointerId 绑定、跨区不换控件、失焦清空 | CONTRACT-12 |

### 7.2 集成测试（引擎运行环境）

| 测试 | 验证链路 | 关联 |
|---|---|---|
| IT-01 | Input → PlayerState → Motor → MotorSnapshot | ENG-GB-10–20 |
| IT-02 | Expression → Resolver → WorldInteraction → Seed FSM | ENG-GB-40–44 |
| IT-03 | Seed FSM → BounceSurface → ContactGate → Motor impulse | ENG-GB-45–50 |
| IT-04 | Motor/Seed facts → LevelFlow → SaveRepository → reload/rebuild | ENG-GB-60–66 |
| IT-05 | FocusLost → Input clear → PlayerState cancel → no stale action | ENG-GB-30–34 |

单元测试通过不能替代引擎集成测试；桌面集成测试不能替代 Android 构建与真机测试。

### 7.3 与现有合同的关系

- CONTRACT-01 至 CONTRACT-12 是玩法语义用例；本文件细化每项的模块责任。
- ENG-GB-01 至 06 验证工程导入/构建/恢复，不由本文件中的单元测试代替。
- ENG-GB-10 至 20 验证移动、跳跃、镜头与 Motor。
- ENG-GB-30 至 34 验证真实多指触控与生命周期。
- ENG-GB-40 至 50 验证解析、幂等、种子和弹跳。
- ENG-GB-60 至 66 验证里程碑、重生和持久化。
- ENG-GB-70 至 74 验证性能、稳定性和可复现构建；不属于单元测试覆盖范围。

## 8. P0 实现顺序与准入条件

ENG-00 通过且引擎冻结后，才进入正式工程实现。建议顺序：

1. Core contract types：ID、结果类型、命令/事实类型。
2. CharacterMotor + MotorSnapshot + ResetMotion。
3. PlayerState 对 MotorSnapshot 的消费与命令输出。
4. InputAdapter 的 pointer ownership / focus cancellation。
5. PulseToken + TargetResolver 的一次性结果。
6. WorldInteraction 幂等账本与目标接口。
7. ResonanceSeed FSM 与 Returning。
8. BounceSurface + ContactGate + Motor impulse。
9. LevelFlow 里程碑幂等。
10. SaveRepository 原子写入与重载重建。
11. Presenters 接入只读事实。
12. 完成集成测试后才进行首个完整垂直切片体验验证。

每一步先有单元测试，再接入下一层；不能为了快速演示绕过接口直接互相改内部状态。

## 9. 本契约的审查结论与未决项

### 已明确

- 单一状态写入者和模块依赖方向；
- 命令、结果、事实三分法；
- PulseToken 一次解析、一次结算与幂等；
- Seed FSM 权威状态和 SeedLandedValid 产生时机；
- ContactToken 边沿去重、Motor 冲量唯一结算与 resetEpoch；
- LevelFlow 只消费确认事实；
- 存档只保存稳定进度，原子写入失败保护；
- 单元/集成/设备测试边界。

### 编码前仍需按引擎实现细化

- 引擎物理查询和碰撞回调如何可靠提供顶部接触法线/接触点；
- 稳定实例 ID 的生成与场景重载策略；
- 固定物理 tick 的频率、阈值和 Settling 连续确认帧数；
- 冲量幅度、方向、最大速度和过期 tick；
- 原子存档替换在选定引擎/目标平台上的具体实现；
- 目标设备性能与输入延迟的实际测量方式。

这些数值与平台机制属于 ENG-00 后的引擎映射和 P2 灰盒调优，不得在本设计文档中伪装成已验证结论。

## 10. 完成声明

本文件完成的是引擎无关的接口契约设计。它没有创建或修改游戏代码，没有创建 Unity/Godot 正式工程，没有执行自动化测试、引擎运行、Android 构建或真机验收。

**ENG-00 仍未通过；ENG-01 正式工程仍未启动。**
