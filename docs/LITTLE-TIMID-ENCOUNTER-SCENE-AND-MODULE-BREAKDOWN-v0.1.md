# 小怂断根风道：Godot 场景树与模块职责拆分 v0.1

> 状态：遭遇运行时骨架、双路线物理证据和首版桥体运动已落地。BridgeDeck 已改为单体 AnimatableBody3D，RootBridgeMotionController 根据当前 run 的风压与通行稳定事实驱动小幅确定性俯仰，并启用 physics sync；RootBridgeController 仍只负责规则。自动化验证覆盖失稳/稳定/阵风下运动幅度响应及 run 结束复位；直接路线已通过真实 CharacterMotor + TETHER + 小怂固定贡献在运动桥面上完成挑战闭环。观察路线现已通过真实 CharacterMotor + 近端/远端 TETHER 会话交接 + 小怂固定贡献，在运动桥面上完成同 run 挑战闭环；长时间碰撞稳定性和 Android 真机体验仍未完成。
> 引擎基线：Godot 4.7.2 Stable / GDScript / Android Mobile Renderer。
> 目标：把双路线灰盒规格映射成可维护的 Godot 场景结构，复用现有玩家/输入/交互/存档权威，不复制它们。
> 上位规格：[双路线灰盒空间规格](LITTLE-TIMID-ROOT-GORGE-GRAYBOX-ROUTES-v0.1.md)、[经历记录与表情簿 ADR](EXPERIENCE-RECORDING-AND-EMOTION-BOOK-ADR-2026-12-05.md)。

## 1. 关键技术裁决

### 1.1 遭遇是可实例化子场景，不是第二套完整关卡

建议建立独立场景：

`scenes/encounters/little_timid_root_gorge.tscn`

由章节/地图主场景实例化到：

`Chapter01/World/Encounters/LittleTimidRootGorge`

它只拥有断根风道自己的几何、风压、桥体、小怂、路线证据和遭遇反馈。它**不拥有、不复制**：
- Player / CharacterBody3D / CharacterMotor / PlayerState；
- InputAdapter / InputRouter / TouchControls / CameraRig；
- ExpressionSystem / TargetResolver / WorldInteraction；
- LevelFlow / SaveRepository / ProgressSnapshot；
- 全局 HUD、全局音频总线或章节入口。

这些服务由父场景创建，再通过明确的 NodePath 或初始化接口注入遭遇场景。当前 `first_encounter_graybox.tscn` 把玩家、输入、世界交互、LevelFlow 和阿笑集中在同一技术灰盒根场景；小怂遭遇不能复制这种“单场景演示装配”作为正式地图架构。

### 1.2 首轮不做真实绳索求解或全局风场

- 风压是一个有限状态周期和强度值，只影响当前遭遇桥体与少量环境提示；不对玩家、所有植被和粒子施加全场物理力。
- 两条藤蔓先作为受控连接/锚点玩法对象，不引入 Verlet rope、PinJoint3D 链、复杂绳索求解或自由摆荡。
- 桥体规则与桥体运动分离：`RootBridgeController` 是通行规则权威；`RootBridgeMotionController` 是 `BridgeDeck` 的唯一 Transform 写入者，不允许风脚本、小怂脚本或动画同时写桥体。
- 当前首版使用单个 `AnimatableBody3D` + 简单连续碰撞形状，以 `sync_to_physics` 在物理帧驱动小幅确定性俯仰；不是视觉假摆动，也不引入多段刚体链。
- 这只完成了桥体运动接线与自动化状态响应，玩家站立时的动态碰撞稳定性仍需单独实测；若出现穿透、弹飞或抖动，应降低幅度/响应速度或退回静态碰撞，不为视觉效果牺牲可玩性。

### 1.3 一个遭遇权威，不建设通用事件总线

首轮只新增一个 `LittleTimidEncounterController`，负责 run 生命周期、路线证据、贡献有效性和最终结算。Wind、Bridge、LittleTimid 各自拥有自己的局部状态并向遭遇权威报告已发生事实。表现节点只订阅事实。

不创建通用 CampaignEventBus、通用 EncounterFramework、通用 NPC Utility AI 或通用经历数据库。

## 2. 建议场景树

以下是职责结构，不要求一次性把所有节点实现出来。带 `[script]` 的节点才拥有逻辑脚本；纯几何和标记节点不需要脚本。

```text
LittleTimidRootGorge (Node3D)                         [scene root]
├── Geometry (Node3D)
│   ├── StartSafeGround (StaticBody3D)
│   ├── DirectApproach (StaticBody3D)
│   ├── ObservationSlope (StaticBody3D)
│   ├── LowRootBranch (StaticBody3D)
│   ├── AnchorSidePlatform (StaticBody3D)
│   ├── BridgeAssembly (Node3D)
│   │   ├── NearAnchor (StaticBody3D)
│   │   ├── FarAnchor (StaticBody3D)
│   │   ├── BridgeDeck (AnimatableBody3D) [single moving collision body]
│   │   └── BridgeVisuals (Node3D)
│   ├── EastLanding (StaticBody3D)
│   └── MossRecoveryGround (StaticBody3D)
│
├── Mechanisms (Node3D)
│   ├── WindCycle (Node)                              [WindCycleController]
│   ├── RootBridge (Node)                             [RootBridgeController: rules]
│   ├── BridgeMotion (Node)                           [RootBridgeMotionController: sole bridge transform writer]
│   ├── TetherSession (Node)                          [parent-owned TetherSessionController; injected]
│   └── VineConnectionTargets (Node3D)
│       ├── NearVineTarget (Node)                     [future interaction adapter]
│       └── FarVineTarget (Node)                      [future interaction adapter]
│
├── Characters (Node3D)
│   └── LittleTimid (instance: little_timid.tscn)
│       ├── CharacterBody3D
│       ├── CollisionShape3D
│       ├── VisualRoot
│       ├── Waypoints (Node3D)
│       └── LittleTimidController (Node)              [behavior authority]
│
├── RouteEvidence (Node3D)
│   ├── EncounterBounds (Area3D)                      [run boundary only]
│   ├── RouteGateMarkers (Node3D)                     [data-only directed gate markers]
│   │   ├── Direct
│   │   │   ├── DirectEntry (Node3D)
│   │   │   ├── DirectBridgeCommit (Node3D)
│   │   │   └── DirectEastExit (Node3D)
│   │   └── Observation
│   │       ├── ObservationEntry (Node3D)
│   │       ├── ObservationStand (Node3D)
│   │       ├── RootBranchPass (Node3D)
│   │       ├── AnchorSideArrival (Node3D)
│   │       ├── ObservationBridgeCommit (Node3D)
│   │       └── ObservationEastExit (Node3D)
│   └── EncounterController (Node)                    [LittleTimidEncounterController]
│
└── Presentation (Node3D)
    ├── WindSignals (Node3D)
    │   ├── LeafIndicators
    │   └── SeedPodIndicators
    ├── BridgeFeedback (Node3D)
    ├── LittleTimidSpeech (Node3D)
    └── AudioEmitters (Node3D)
```

说明：
- `EncounterBounds` 只负责判断遭遇上下文何时开始/离开，不承担路线完成判定。
- 路径门是放置在世界中的有向平面标记；首版不需要每个 gate 都挂 Area3D 和独立脚本。
- `RouteGateMarkers` 里的 Node3D 使用自身局部坐标定义平面朝向和有效截面；可用仅编辑器可见的 Gizmo/辅助 Mesh 展示，不参与碰撞。
- `BridgeDeck` 当前为单体 `AnimatableBody3D`，以 `sync_to_physics` 驱动碰撞运动；是否保留该运动必须以玩家站立/跨越时无穿透、弹飞和抖动为准。
- `LittleTimid` 是独立可复用角色场景；遭遇场景只设置它的路径点、行为参数和桥端位置，不把角色模型复制进多个关卡。

## 3. 模块职责与唯一写入权

| 模块 | 唯一权威 | 可以读取 | 不允许 |
|---|---|---|---|
| WindCycleController | 风阶段、相位与强度 | Encounter run active、暂停/重置命令 | 直接移动玩家、直接改桥体 Transform |
| RootBridgeController | 桥体通行规则状态 | 风阶段、藤端连接状态、小怂固定端事实 | 写 BridgeDeck Transform、玩家速度、路线或存档 |
| RootBridgeMotionController | 唯一驱动 BridgeDeck 的物理运动 | RootBridge 当前稳定状态、同 run 风压 | 改写通行规则、玩家速度、路线或存档 |
| LittleTimidController | 小怂自身行为状态、NPC 自身移动与贡献事实 | 风阶段、桥体状态、玩家距离/可见性、遭遇允许条件 | 写玩家 Motor、替玩家完成挑战、直接写 ProgressSnapshot |
| LittleTimidEncounterController | run 生命周期、路线证据、贡献有效期、遭遇结算 | Motor 已完成 tick 后的位置、桥体/小怂已确认事实、LevelFlow 恢复事实 | 写玩家运动、改输入、操作动画当事实、直接写存档 |
| Directed gate markers | 只提供几何数据 | 自身 Transform/尺寸/方向 | 处理玩家状态或发放奖励 |
| Presentation | 动画、材质、音效、提示 | 已确认事实/只读快照 | 改玩法状态或决定是否成功 |

### 3.1 WindCycleController

权威状态：
- `WEAK`
- `BUILDING`
- `GUST`
- `EASING`

输出只包含 `phase_id`、`phase_elapsed`、`normalized_pressure`。弱风/蓄风/强风/回落的时间比例留待灰盒观察，不在文档中冻结具体秒数。

规则：
- 玩家可在安全区等待任意多个周期，不因等待超时失败。
- 风周期不读取玩家心理/输入，不触发小怂自动躲藏。
- 新 run 可从弱风相位开始，便于重试可预测；run 内正常循环。
- 暂停/应用失焦时按游戏暂停语义停止推进，不用现实时间跳过阶段。

### 3.2 RootBridgeController

首轮权威状态建议：
- `UNSTABLE`：桥体处于自然摆动/未满足固定条件；
- `PLAYER_TENSIONED`：玩家的连接操作已被交互层确认并形成有效受力；
- `COMPANION_ANCHORED`：小怂的固定端事实已确认；
- `PASSAGE_STABLE`：玩家连接、小怂固定和风压窗口共同满足当前可通行条件；
- `RECOVERING`：风压窗口结束或连接失效，回到非稳定状态。

桥体控制器只负责桥的规则与桥体表现/碰撞代理。它不自行判定玩家从哪条路线来。小怂“开始抓住藤”不等于 `COMPANION_ANCHORED`；必须由行为状态机确认固定动作完成，且固定端实际约束已经生效。

桥体物理实现分阶段：
1. **空间阶段（已完成自动化灰盒）**：验证 BridgeDeck 宽度、跨距、路线门与地面身份。
2. **因果阶段**：静态碰撞 + 明确的桥体状态反馈，验证玩家连接与小怂固定是否改变“可通过窗口”。
3. **运动阶段（代码已接入，物理体验待验收）**：单一 BridgeDeck 已换为受控 AnimatableBody3D。必须在真实玩家站立、移动、跳跃与跨越时验证无穿透/弹飞/抖动；若不稳定，降低运动参数或回退静态碰撞，不为视觉摆动牺牲可玩性。

### 3.3 LittleTimidController

行为状态只描述小怂自己：
- `OBSERVING`
- `ALERTED`
- `SIGNALING`
- `APPROACHING_ANCHOR`
- `ANCHORING`
- `ANCHOR_ACTIVE`
- `RECOVERING`
- `POST_ENCOUNTER`

规则：
- 小怂的移动路径使用关卡作者放置的少量 Waypoints；首版不做 NavMesh、动态寻路或通用 Utility AI。
- 小怂有自己的 NPC 移动/碰撞实现；它不调用玩家 CharacterMotor，也不修改 PlayerState。
- 玩家满足“连接保持、桥体可控、存在安全窗口、侧台路线可达”等条件后，小怂才具备自主固定的机会；行为状态机结合自己的观察结果决定是否行动。
- 小怂固定事实必须在固定动作结束、锚点有效、桥端约束实际生效后发出。
- 固定状态失效时发出明确事实；不能只停播动画而让 BridgeController 继续认为贡献有效。
- 小怂不能因为玩家失败而永久失去协作资格；失败后回到观察/警觉状态，等待下一次尝试。

### 3.4 TetherSessionController（玩家侧已实现；遭遇消费已接入）

代码审查确认当前 `ExpressionSystem` 只允许装备 `laugh`：`set_equipped_expression()` 对其他 ID 返回 `unsupported_expression`，起手阶段也只接受 `laugh`。当前 `WorldInteraction` 虽然通过通用 `expression_id` 和目标接口结算，但它只能消费 `ExpressionSystem.pulse_released` 发出的单次释放脉冲。因此，当前代码**没有喜爱能力，也没有持续藤蔓连接会话**。

喜爱不是把 laugh 改名为 love 就能完成。欢笑是单次 pulse；牵念连结需要持续状态和明确结束边界。已实现并通过 CI 的能力包括：
- `begin`：解析锚点并创建唯一 `tether_session_id`；
- `maintain/update`：Motor physics_tick 驱动只读张力快照，不写玩家速度；
- `end/cancel`：松开、失焦、目标失效、重生或场景卸载结束会话；
- owner/context 校验、目标 generation 二次校验和 inactive/zero-tension 取消快照；
- TetherableAnchor 不允许连接小怂等有自主意志的角色。

该持续动作应由独立的 `TetherSessionController` 管理；`WorldInteraction` 继续负责现有单次 pulse 结算，不把每个物理 tick 伪装成新的 pulse。RootBridgeController 只消费已确认的连接状态，不管理输入手势。具体输入采用按住维持还是点按切换，需结合触屏可用性验证后冻结，不能假设当前 ExpressionSystem 已支持。

### 3.5 LittleTimidEncounterController

只处理一个小怂遭遇，不做通用章节事件总线。

输入依赖（由父场景注入）：
- Player CharacterBody3D；
- CharacterMotor；
- LevelFlow（只读取/订阅重生与场景进度事实）；
- RootBridgeController；
- LittleTimidController；
- 路线门标记集合。

运行时状态：
- `run_id`：每次遭遇尝试新建的临时唯一 ID；
- `run_status`：inactive / active / completed / aborted；
- `locked_route_id`：尚未锁定 / direct_bridge / observation_detour；
- `route_gate_index`：当前路线下一个必需 gate；
- `contribution_validity`：小怂固定端是否在当前 run 生效；
- `completion_facts`：挑战是否完成、路线是否证明、伙伴贡献是否成立。

规则：
- 只有从遭遇边界进入后创建 run；内部观察坡台、固定端侧台、桥面各自的 Area 不创建/结束 run。
- 角色路线 gate 只通过 Motor 完成物理 tick 后的采样判定，不依赖 Area overlap。
- 进入某条路线的首个专属 gate 后锁定路线；若玩家回到共同起点并主动重选，清空旧路线序列后从新路线起点开始。
- 玩家坠入软苔回落区、LevelFlow 执行重生/检查点传送、遭遇场景卸载时，当前未完成 run abort；所有路线进度与本次贡献关联失效。
- 遭遇完成只在对岸有效落脚与稳定接触成立后结算；不是通过出口 Area 就立即成功。
- 结算时分开确认 `root_bridge_crossed`、`route_id`、`shared_root_bridge` 和 `contribution_ids`；不能把它们压成一个布尔值。
- 该控制器只发出遭遇已确认事实；未来由经历记录权威接收并幂等记录。当前不写 ProgressSnapshot schema v1。

## 4. 路线门采样与 Motor 接入

当前 CharacterMotor 在 `move_and_slide()` 之后发出 `snapshot_updated`，快照包含单调递增的 `physics_tick`。当前 MotorSnapshot 不包含玩家 position 字段，因此遭遇权威在收到该信号时读取 Player.global_position；该读取发生在 Motor 本 tick 物理移动完成之后。

首轮推荐：
1. `LittleTimidEncounterController` 只连接一次当前 CharacterMotor 的 `snapshot_updated`。
2. 每个新 `physics_tick` 读取玩家根节点 global_position。
3. 对每条当前有效的 gate marker，将前后位置转换到 gate 局部坐标。
4. 计算线段与局部平面的交点，检查穿越方向、截面边界和 gate 的启用条件。
5. 通过后只产生一次 gate-crossed 事实，再由当前路线有序状态推进。
6. 需要稳定落脚的 ObservationStand、AnchorSideArrival、EastExit 还需读取 Motor grounded、有效 floor collider 与连续稳定 tick；不能只依赖平面穿越。
7. 若同一 tick 重复发出 snapshot，按 physics_tick 去重。

### 4.1 重要边界：重生与传送基线

当前 `CharacterMotor.reset_motion()` 会把玩家移动到检查点并发出快照，但现有 `MotorSnapshot` 没有 reset_epoch 字段。不能仅凭位置跳变猜测这是传送还是高速移动。

因此遭遇权威必须显式接收 LevelFlow 的恢复/重生事实，在 reset 完成后调用自己的 `invalidate_position_baseline()`：
- 清除上一 tick 位置；
- 清除所有尚未完成的 gate 候选；
- abort 当前 run；
- 等下一次真实物理 tick 重新建立基线。

不为小怂遭遇擅自修改 CharacterMotor 运动契约；若将来全游戏需要统一 reset_epoch，再单独升级 MotorSnapshot 契约并补全全局测试。

## 5. 对外事实接口（概念）

小怂/桥/遭遇之间使用少量有意义的事实，而不是暴露内部状态变量：

| 事实 | 唯一来源 | 含义 |
|---|---|---|
| `WindPhaseChanged` | WindCycleController | 风周期阶段已改变 |
| `PlayerVineConnectionAccepted` | WorldInteraction / 藤蔓目标 | 玩家连接操作被接受并生效 |
| `LittleTimidAnchorActivated` | LittleTimidController + Bridge 验证 | 小怂固定端真实生效 |
| `LittleTimidAnchorReleased` | LittleTimidController / Bridge | 固定端失效 |
| `BridgePassageBecameStable` | RootBridgeController | 当前桥体达到可通过状态 |
| `RouteGateCrossed` | EncounterController | 玩家按有效方向穿越指定 gate |
| `RootBridgeCrossed` | EncounterController | 玩家完成桥段并抵达有效出口 |
| `LittleTimidEncounterCompleted` | EncounterController | 挑战完成事实，含路线/贡献证据 |

Presentation 可订阅以上事实；不能反向发出事实。

## 6. 灰盒制作与实现顺序

按依赖拆开，避免同时调空间、物理、AI 和路线系统：

1. **纯空间 Blockout**：只建 S/O1/O2/A/B/E/R 几何与碰撞；不放小怂、不做风、不做路线代码。验证 direct 与 observation 两条路径都可走，镜头看得见目标。
2. **静态桥与玩家连接假体**：桥面保持静态；用一个可调连接状态替代真实藤蔓，验证连接方向和桥体反馈是否能让玩家理解因果。
3. **风周期**：加入四阶段环境信号，桥体暂不移动；验证玩家不看文字也能观察到安全窗口。
4. **小怂最小状态机**：加入观察、一次提示、按 Waypoints 到固定端、固定/松开；先不加完整同行和回访。
5. **桥体因果闭环**：玩家连接 + 小怂固定 + 风窗口共同影响桥体可通过状态。
6. **两条路线空间打磨**：确保观察绕行有信息收益、路线长度/难度合理，且两条路线均经过同一桥段。
7. **路线证据**：加入 EncounterController 和 directed gate marker，先测试方向、截面、顺序、重生作废。
8. **经历事实适配**：只输出 root_bridge_crossed / shared_root_bridge / route_id / contribution_ids，不写存档、不做表情簿 UI。
9. **碰撞运动 Gate（可选）**：只有静态桥的因果玩法成立后，才验证 AnimatableBody3D 小幅运动。
10. **Presentation 完善**：最后加入正式动画、材质、音效和镜头反馈。

任何一步失败，优先缩减机制，不向前堆表现掩盖问题。

## 7. 自动化测试分层

### A. 场景/依赖
- 遭遇场景单独实例化时不创建第二个 Player、InputSystem、ExpressionSystem、WorldInteraction、LevelFlow 或 SaveRepository。
- 父场景注入的 Player/Motor/LevelFlow 引用无效时，场景明确失败关闭，不静默工作。
- LittleTimid 离场/重入后不会重复订阅或继续接收旧服务事件。

### B. 风与桥
- 风阶段顺序固定且可暂停/恢复。
- 等待多个风周期不会失败或扣资源。
- 玩家连接失效时桥体不能继续维持 PLAYER_TENSIONED。
- 小怂动画播放但锚点未真实激活时，桥体不得进入 COMPANION_ANCHORED。
- 小怂松手/失去锚点时，桥体贡献状态同步失效。
- 同一桥体状态输入重复到达不重复播放逻辑结算。

### C. 路线证据
- 仅进入 EncounterBounds 或 gate 可视范围不算路线完成。
- 反向穿越、截面外擦过、倒序、跳 gate 均拒绝。
- 单 tick 高速跨越可识别。
- A 路线前半段不能与 B 路线后半段拼接。
- 观察坡台与固定端侧台要求真实稳定落脚。
- 同一 physics_tick 不重复推进 gate。
- 重生/传送后第一段位移不生成虚假 gate-crossed。
- 场景卸载后旧 run 不复活。

### D. 经历结算
- 玩家无小怂贡献完成挑战，只确认 root_bridge_crossed。
- 小怂贡献与玩家完成在同一 run，才确认 shared_root_bridge。
- observation_detour + little_timid_fixed_anchor 可以组合。
- 路线证据缺失时仍保留已证明的共同经历，但 route_id 为空。
- 重复出口事实不会重复确认经历或奖励。

## 8. 明确不做

- 不把当前首关技术灰盒复制成小怂场景的完整运行时服务集合；
- 不把桥面、藤蔓、风和小怂状态写进一个脚本；
- 不做通用 NPC AI、NavMesh 寻路或任意行为树；
- 不做全局风场、复杂绳索求解、刚体链和多段桥体连锁；
- 不让动画、Area overlap、对白或 HUD 决定路线/贡献；
- 不修改 CharacterMotor 的运动写入权；
- 不让小怂脚本直接写 LevelFlow/SaveRepository；
- 不扩展 ProgressSnapshot schema v1；
- 不把设计文档标记为已实现、已 CI 或真机通过。

## 9. 当前结论

小怂遭遇首轮的场景/玩法权威是 `WindCycleController`、`RootBridgeController`、`LittleTimidController`、`LittleTimidEncounterController`，以及父场景提供的 Player/CharacterMotor/WorldInteraction/LevelFlow。真正实现喜爱持续连接时，再增加独立的 `TetherSessionController`；当前不得把它视为已有模块。路线 gate 先作为数据标记，由遭遇权威统一采样；表现独立订阅事实。

这是一套足以搭建和验证双路线遭遇的最小结构，不是通用框架。先验证空间与因果，再决定是否增加真实桥体运动和更复杂角色行为。


## 10. 现有表达运行时依赖审查（2026-12-05）

已读取当前分支的 `scripts/player/expression_system.gd`、`scripts/world/world_interaction.gd` 与 `scripts/world/target_resolver.gd`：

- `ExpressionSystem.equipped_expression_id` 默认且当前只支持 `laugh`；`set_equipped_expression()` 对非 laugh ID 明确拒绝，`_begin_expression()` 也硬性检查 laugh。
- `ExpressionSystem` 的成功释放产生一次 `pulse_token` 并发出 `pulse_released`；取消不会生成 token。
- `WorldInteraction` 对每个 pulse token 做一次性解析结果结算和目标二次校验；目标接口是 `supports_expression / can_receive_expression / receive_expression`。
- `TargetResolver` 已提供稳定目标 ID、generation handle、视线/距离/角度筛选与 token 解析缓存。

因此：
1. 现有目标解析和单次世界交互底层可作为未来能力扩展的基础，但当前仅验证了 laugh 脉冲链路。
2. 喜爱牵念连结尚未进入运行时；藤蔓连接不能被描述为“现有功能”。
3. 不得把持续连接实现为每帧创建新 pulse token，也不得让目标对象绕过 WorldInteraction 随意写世界状态。
4. 在小怂遭遇进入桥体玩法实现前，必须先补齐并测试持续连接的 begin/update/end/cancel 契约；这属于独立的表达行动工作包，不能藏在 RootBridgeController 内。
5. 本审查未修改任何运行时代码，也未证明喜爱能力可用；它只是明确了实现依赖和后续门槛。


## 11. 喜爱牵念连结的独立运行时契约（2026-12-05）

小怂桥体玩法依赖的玩家侧连接能力已单独形成契约，见[喜爱牵念连结：持续行动运行时契约](TETHER-SUSTAINED-ACTION-RUNTIME-CONTRACT-v0.1.md)。

首版语义为按住维持、松开结束、系统异常取消。它使用独立 TETHER 输入 action、TetherSessionController、TetherTargetResolver / generation handle，并在 CharacterMotor 每个新 physics_tick 后生成只读连接张力快照。它不复用欢笑 pulse，不写玩家运动，不直接控制小怂，也不写存档。

实现顺序必须先验证输入终止事件可靠性、目标句柄生命周期和会话取消，再接藤蔓测试目标，最后接 RootBridgeController。当前代码仍没有 TETHER action 或连接会话；本节只引用实现契约，不代表已实现。


## 12. 喜爱持续连接与小怂遭遇机制阶段状态（2026-12-05）

玩家侧持续连接核心现已实现：独立 TETHER 输入、generation-guarded 锚点解析、单活动 session 状态机、owner/context 生命周期，以及基于 CharacterMotor `physics_tick` 的只读张力快照。控制器不写玩家运动。对应自动化：TetherTargetResolver 14/14、TetherSessionController 15/15；完整 Godot 4.7.2 CI Run `47461162316` 成功。

小怂遭遇场景现已存在，包含 StartSafeGround、DirectApproach、ObservationSlope、LowRootBranch、AnchorSidePlatform、AnimatableBody3D BridgeDeck、EastLanding、MossRecoveryGround，以及 NearVineTarget / FarVineTarget 两枚 TetherableAnchor。LittleTimidEncounterController 通过 bind_runtime 接收父场景 TetherSessionController、Resolver、Player 和 Motor；begin_run 创建唯一临时 run_id 并启用 tether context，abort/finish/scene_unload 立即取消连接。它没有复制玩家、输入、存档或全局服务。当前仍未创建小怂角色/行为状态机、DirectedRouteGate 和 Android 真机双指测试仍未完成。


## 13. TETHER 运行时验证场景（2026-12-05）

`scenes/player_runtime_lab.tscn` 已作为独立验证场景接入 TetherTargetResolver、TetherSessionController、TetherableAnchor 与 PlayerInputBridge。自动化测试真实实例化该场景，并通过 InputRouter 路由 TETHER BEGIN/END，验证会话确实进入 ACTIVE 并可靠回到 IDLE。

此场景不属于第一章正式关卡，不把测试锚点视为小怂遭遇内容。正式遭遇仍需按本文件职责边界配置控制器、EncounterRun context、藤端和桥体状态。


## 14. 小怂遭遇运行时骨架（2026-12-05）

新增：
- `scenes/encounters/little_timid_root_gorge.tscn`：独立可实例化子场景，不复制 Player/Input/LevelFlow/SaveRepository；当前包含第一版比例未定的方块空间和静态桥面。
- `scripts/world/little_timid_encounter_controller.gd`：接收父场景服务注入，拥有本遭遇 run 生命周期；每次 begin 创建新 run_id，并将它设置为 TetherSessionController context；abort/finish/卸载关闭 context，自动取消活动连接。
- NearVineTarget / FarVineTarget：两枚独立稳定 ID 的 TetherableAnchor，由遭遇控制器绑定父场景 resolver，不自行创建第二套 Resolver。

自动化测试真实实例化 PlayerRuntimeLab + 小怂遭遇场景，注入父级 Player/Motor/Resolver/TetherController，验证两枚锚点注册、run context 生效、有效 run 内 BEGIN 成功、abort 立即取消活动 session 并发布 inactive 快照、重试使用新 run_id、finish 关闭活动连接。测试 14/14。

Godot 4.7.2 Stable CI Run `47462037518` completed / success；完整回归 **944 assertions passed，0 failed**。这只证明遭遇场景骨架和 tether context 生命周期成立，不代表小怂、桥体受力、风周期、路线证据或玩家体验已经实现。


## 15. 风周期与桥体通行规则（2026-12-05）

新增 `WindCycleController`：
- 仅属于当前遭遇 run；run 开始时从 `WEAK` 重置，run abort/finish 时停止。
- 四阶段顺序固定为 `WEAK → BUILDING → GUST → EASING → WEAK`。
- 输出 `phase_id`、`normalized_pressure`、`run_id`；不施加全局风力，不直接移动桥体或玩家。
- 各阶段持续时间为可调导出参数；当前默认值和压力曲线只用于代码闭环/灰盒占位，不是最终手感定值。
- `advance_cycle(delta)` 提供确定性推进入口，便于自动化验证；正常游戏由 `_process(delta)` 推进，场景树暂停时随 Godot pause 语义停止。

新增 `RootBridgeController`：
- 唯一负责桥体通行规则，不拥有桥面 Transform/碰撞体写入。
- 只接受当前 run 的 TetherSnapshot、伙伴固定事实和风压事实。
- TetherSnapshot 必须匹配 run_id，来自允许的藤端 target ID，session 有效、validity 为 valid、physics_tick 新鲜且 normalized_tension 达到阈值。
- 状态：UNSTABLE / PLAYER_TENSIONED / COMPANION_ANCHORED / PASSAGE_STABLE / RECOVERING。
- 只有玩家有效牵念 + 伙伴固定端有效 + 当前风压不超过安全阈值时，才进入 PASSAGE_STABLE。
- 风压进入强风或连接/伙伴贡献失效时，通行状态关闭；下一次安全风窗且两项贡献仍有效时可恢复。
- 同 physics_tick 的活动快照重复忽略；同 tick 对应活动 session 的 inactive 终止快照允许覆盖，避免 END 与取消发生在同一物理 tick 时残留张力。旧 session 的迟到快照不能清除新 session。

`LittleTimidEncounterController` 现在将 Tether context、WindCycle 和 RootBridge 统一到同一个 run_id；run abort/finish 时先关闭 Tether context，再停止风周期并重置桥体规则。当时小怂真实行为状态机尚未实现；当前状态与伙伴事实来源已在第17节更新。

自动化：小怂遭遇运行时 30/30；完整 CI Run `47462614817` completed / success，完整回归 **960 assertions passed，0 failed**。桥面保持静态碰撞；没有真实绳索、桥体摆动、全局风场或 Android 真机体验验收。


## 17. 小怂行为状态机与伙伴事实来源（2026-12-05）

新增 LittleTimidCompanion 首版行为骨架，状态为 OBSERVING → ALERTED → SIGNALING → APPROACHING_ANCHOR → ANCHORING → FIXED_ANCHOR_ACTIVE；固定前连接中断/风压过高会进入 RECOVERING/ALERTED。伙伴只在当前 run 的有效 TETHER 与安全风压条件下，按 authored waypoint 接近固定端，并在抵达后经过稳定沉降时间才确认固定事实。

LittleTimidEncounterController 订阅伙伴事实并校验来源实例与 run_id，再传递给 RootBridgeController。RootBridgeController 通过 bind_companion_authority 绑定唯一伙伴实例，不再接受任意来源伪造固定贡献。固定完成后伙伴事实可独立持续；玩家松开 TETHER 只清除玩家侧张力，风压仍可关闭桥体通行。

当前角色已使用 CharacterBody3D、CapsuleShape3D 与 move_and_slide()，并通过物理帧测试验证观察坡台→低矮根枝→固定端侧台的作者路径连续接地；这不是 NavMesh 寻路，也不代表动画、路线证据或 Android 真机体验完成。自动化范围和剩余缺口见 [小怂行为状态机与伙伴贡献来源审查](LITTLE-TIMID-COMPANION-BEHAVIOR-AUDIT-2026-12-05.md)。


## 18. 小怂物理移动首版（2026-12-05）

小怂已从 Node3D 直接修改 global_position 的 waypoint 占位移动升级为 CharacterBody3D：
- 根节点为 CharacterBody3D，CapsuleShape3D 胶囊碰撞体中心相对身体原点上移 0.5m；视觉胶囊独立放在 VisualRoot。
- 使用 CharacterBody3D.velocity、重力、is_on_floor() 与 move_and_slide()；行为状态机只决定移动目标，物理系统决定实际位移和碰撞结果。
- waypoint 使用遭遇父节点局部坐标；运行时转换为全局坐标，避免遭遇实例化到不同父节点时路径坐标错误。
- 观察坡台、低矮根枝与固定端侧台几何已调整为连续接触的灰盒路径；根枝平台仍是窄平台，尺寸/手感未做玩家验收。
- 固定端最后接近点位于锚点碰撞体外，但仍在 anchor_arrival_radius 内，避免 NPC 被锚点 StaticBody 阻挡而永远无法进入 ANCHORING。
- 固定事实要求 NPC 真实处于地面接触、进入有效距离，并完成 settle duration；不能只靠路径索引或动画触发。

自动化：小怂遭遇运行时 37/37；小怂行为状态机 27/27；完整 Godot 4.7.2 Stable CI Run 47465091123 completed / success，**994 assertions passed，0 failed**。该结果证明当前灰盒作者路径的自动化物理移动，不证明 NavMesh、动态避障、正式动画、完整玩家路线或 Android 真机体验。


## 19. DirectedRouteGate 几何原语（2026-12-05）

新增 `DirectedRouteGate`，只负责证明单次有向有限平面穿越，不负责路线顺序或遭遇结算：
- gate 自身局部 Z=0 定义平面，局部 X/Y 定义矩形截面；世界坐标相邻样本先转换到 gate 局部空间。
- 支持 NEGATIVE_TO_POSITIVE 与 POSITIVE_TO_NEGATIVE 两种作者方向。
- 通过前后点的有符号平面距离计算线段交点，验证交点落在 half_extents 内；不会用 Area overlap 替代真实穿越。
- 必须属于已 begin_run 的非空 run_id；拒绝旧 run、结束 run 的迟到样本和重复/倒退 physics_tick。
- 同 run 重复 begin_run 幂等，不会重开已消费 tick；新 run 才清空 gate 自身 tick ledger。
- gate 只发出 gate_crossed(gate_id, run_id, physics_tick, world_intersection)，不直接写路线进度、经历或存档。

自动化：DirectedRouteGate 22/22；完整 Godot 4.7.2 Stable CI Run 47465669813 completed / success，**1016 assertions passed，0 failed**。当前尚未把该原语放入小怂遭遇场景，也没有接入 MotorSnapshot 采样、路线候选互斥、有序 gate 序列或重生基线清除；这些仍是下一阶段工作。


## 20. 遭遇路线顺序权威（2026-12-05）

新增 `EncounterRouteSequence` 作为纯路线序列权威：它不采样玩家位置、不判断地面接触、不写关卡完成或存档，只消费遭遇权威提交的 gate ID。它负责：

- 用每条路线唯一的首 gate 锁定路线候选；起点 gate 冲突的配置拒绝加载。
- 按作者定义的顺序消费后续 gate；跳过 gate、乱序 gate、另一条路线的 gate 混入均拒绝。
- 允许 direct 与 observation 路线共享后段 `bridge_commit → east_exit`，但只有当前锁定路线的序列能推进。
- run_id 隔离、同 run begin 幂等、结束 run 清空临时路线状态；完成后拒绝重复结算。
- 路线选择/完成信号只报告序列事实，不直接确认伙伴贡献、挑战经历或存档。

自动化覆盖两条路线、共享桥段、跳门、混合路线、旧 run、重复完成、配置冲突和新 run 隔离。该模块是路线接线的中间层；仍未连接 DirectedRouteGate 的真实物理采样，也未验证必要落脚 gate 的 grounded/floor collider/stable ticks。下一阶段由 EncounterController 将 Motor 物理快照、gate 几何事件与该序列权威接通，并在 Motor reset/out-of-bounds 时废弃当前 run。


## 21. 路线顺序权威 CI 验证（2026-12-05）

- Godot 4.7.2 Stable Workflow Run `47467231757`：completed / success。
- `EncounterRouteSequence`：32/32；`DirectedRouteGate`：22/22。
- 本次完整回归：**1040 assertions passed，0 failed**。
- 路线序列模块已通过真实 Godot CI 导入、全局类扫描和脚本执行；README 与本文件状态同步。
- 当前仍未将 Motor 的物理 tick 位置采样接入 EncounterController，场景中也未实例化/摆放各 route gate；没有证明 observation 落脚、桥段稳定通行、重生跨线作废或完整路线在 Android 真机上可玩。
- 下一阶段应先补齐 Motor reset 的明确生命周期事实，再接物理采样与 gate 序列，避免用位置跳变猜测重生/传送。


## 22. Motor 物理快照与路线 gate 接线（2026-12-05）

- EncounterController 订阅 CharacterMotor 的 `snapshot_updated`，只使用 Motor 已完成 `move_and_slide()` 后发布的权威物理快照，并读取同一 tick 的玩家世界位置；不读取输入意图、动画或普通帧位移。
- 首次快照只建立基线；physics_tick 必须严格连续，漏 tick 时丢弃跨段并重建基线；重复/倒退 tick 忽略。
- 路线采样要求前后样本均 grounded、floor_normal 满足当前角色可站立坡度，并达到连续稳定 grounded tick 门槛；空中/锁定/越界快照不形成路线证据。
- 每个物理 tick 只采样当前路线候选首 gate，选路后只采样下一有序 gate。因此即使一次异常大位移穿过多个空间门，也不能在一个 tick 内把整条路线连跳完成。
- 场景现已布置 DirectEntry、ObservationEntry、ObservationStand、RootBranchPass、AnchorSideArrival、BridgeCommit、EastExit 七个有向 gate；两个路线共用后两个桥段 gate。
- Motor reset 通知先于 reset snapshot；run abort/finish 时结束所有 gate run、清除路线序列与位置/grounded基线。重生前后位置不会跨 run 连接。
- 自动化新增实际 Controller→MotorSnapshot→DirectedRouteGate→EncounterRouteSequence 路线采样测试，覆盖直接路线选择、观察入口旋转 gate、重复 tick、漏 tick、反向穿越，以及单 tick 大位移不能连跳多个 gate。
- 重要限制：当前 MotorSnapshot 尚未携带 floor collider identity，因此 grounded + floor_normal + 稳定 tick 只能证明站立姿态，尚不能证明某个 gate 必须由特定 authored 平台承托；需下一步补足地面碰撞体身份并对观察落脚点/桥面/东岸逐一绑定。Gate 空间坐标仍为灰盒初始摆放，尚未通过玩家完整路线实走或 Android 真机验收。


## 23. 真实 Motor 快照路线采样自动化结果（2026-12-05）

- Godot 4.7.2 Stable CI Run `47469378782`：completed / success。
- `Encounter route sampling`：14/14；`Little Timid encounter runtime`：45/45；`Player runtime`：90/90。
- 完整回归 **1063 assertions passed，0 failed**，无 GDScript parse/runtime ERROR。
- 新测试不是单独调用 DirectedRouteGate，而是实例化真实遭遇场景与父场景 Motor/Player 服务，通过 Motor 的 `snapshot_updated` 信号验证 Controller 采样和路线序列的实际接线。
- 已证明：连续 tick 且稳定接地的直接入口能选中 direct route；旋转后的 observation entry gate 能选中 observation route；重复 tick、漏 tick、反向穿越不能伪造路线；单个大位移即使跨过多个 gate，也只推进当前预期 gate，不能一次跳过后续顺序。
- 这仍不是完整路线实走：观察路线后续 gate 已有合成 MotorSnapshot 自动化验证，尚未通过真实玩家物理实走校准；MotorSnapshot 当前没有 floor collider identity；桥段通行、伙伴贡献与路线完成的联合挑战结算尚未接入经历记录；gate 坐标仍待玩家实走校准；Android 真机体验未验收。


## 24. 地面碰撞体身份成为路线证据（2026-12-05）

- `MotorSnapshot.floor_collider_id` 由 CharacterMotor 在 `move_and_slide()` 后从真实 floor slide collision 中提取；只接受与 `get_floor_normal()` 对齐的碰撞法线，并记录 CollisionObject3D 实例 ID。非接地或无法识别地面碰撞体时为 0。
- 路线采样要求前后两个连续 Motor 快照的 floor collider ID 相同，且等于当前 gate 作者绑定的平台碰撞体；仅 grounded / floor_normal 不再足够。
- Gate→平台映射：direct_entry→DirectApproach；observation_entry/observation_stand→ObservationSlope；root_branch_pass→LowRootBranch；anchor_side_arrival→AnchorSidePlatform；bridge_commit→BridgeDeck；east_exit→EastLanding。
- 直接入口与观察入口 gate 坐标已向平台有效承托区域调整，避免在平台边缘/平台外取样。
- 自动化增加错误平台碰撞体拒绝与 Motor 地面碰撞体身份核验。
- 限制：floor collider ID 是当前场景实例生命周期内的身份，不是存档 ID；不得持久化。Gate 仍是灰盒位置，尚需完整玩家实走校准；平台接触与移动边界仍需真机验收。


## 25. 平台承托路线门回归补充（2026-12-05）

- 路线采样测试现在先用 StartSafeGround 的错误 collider ID 穿越 direct_entry，确认不会锁定 direct 路线；随后必须在 DirectApproach 上重新建立稳定基线并穿越才可选路。
- direct_bridge 测试继续验证 BridgeDeck 承托的 bridge_commit，以及 EastLanding 承托的 east_exit；只通过 bridge_commit 不会报告路线完成。
- 观察入口 gate 朝向修正为玩家从观察坡台外侧进入时的有向穿越方向；EastLanding 出口 gate 移入平台内部，要求玩家先落在东岸再完成出口穿越。
- BridgeDeck 灰盒延伸至 EastLanding 起始边界，消除原先桥面与东岸之间的几何断档。仍需真机校准空间尺寸与跳跃手感。


## 26. 路线证据与遭遇挑战结算分离（2026-12-05）

- 路线序列完整只产生 route evidence，不自动等于挑战成功或经历确认。
- EncounterController 的唯一挑战结算门要求同一 run 下 RootBridge 仍处于 PASSAGE_STABLE，且 LittleTimidCompanion 的真实固定事实仍有效；RootBridge run ID、伙伴 run ID 必须与当前遭遇 run 完全一致。
- 通过后发出临时 `challenge_completed(route_id, run_id, contribution_ids)`，其中 route_id 与 `little_timid_fixed_anchor` 分别表达路线和伙伴贡献，保持两个维度可组合。
- 若路线出口完成时桥体已不稳定、伙伴贡献失效或 run 不匹配，则发出 `challenge_completion_rejected` 并 abort 当前 run；不发出挑战完成信号，不写存档、不创建经历条目。
- 这只是运行时挑战事实接口，不是表情簿/持久化实现；ProgressSnapshot schema v1 保持不变。
- 自动化覆盖：有效 tether + 当前 run 伙伴固定事实 + 安全风压共同使桥体稳定后，路线才产生挑战完成；缺少稳定桥体事实时挑战结算被拒绝并清理 run。


## 27. 地面身份与挑战结算联合 CI（2026-12-05）

- Godot 4.7.2 Stable CI Run `47470325351`：completed / success。
- Player runtime：91/91；Encounter route sampling：23/23；Little Timid encounter runtime：45/45。
- 完整回归 **1073 assertions passed，0 failed**；导入、主场景实例化、全部自动化与跨进程存档读写均通过。
- 地面身份测试证明 Motor 从实际 floor slide collision 取得 collider instance ID；路线门拒绝由 StartSafeGround 承托的 direct_entry 假穿越，只接受 DirectApproach 的稳定接触。
- direct_bridge 路线采样证明必须先在 BridgeDeck 上完成 bridge_commit，再在 EastLanding 上完成 east_exit；单纯通过路线门不自动成为挑战成功。
- 挑战完成还要求当前 EncounterRun 内 RootBridge 处于 PASSAGE_STABLE，并且 LittleTimidCompanion 的固定事实仍有效。路线采样测试现在不再直接注入伙伴固定布尔值，而是向 TetherSessionController 发布当前 run 的有效 TETHER 快照，让小怂真实 CharacterBody3D 行为走完作者路径、稳定固定锚点，再由其 `anchor_fact_changed` 信号驱动 RootBridge 稳定，最终才产生 `challenge_completed`；缺少稳定桥体事实时发出拒绝并 abort run。
- route_id 与 contribution_ids 独立传递；本轮不写 ProgressSnapshot、不创建 ExperienceRecorder、不生成表情簿条目。
- 尚未完成：完整观察路线后续 gate 的真实玩家物理实走；桥面动态化；真实小怂行为与玩家牵念同时操作的 Android 真机体验；gate 坐标/尺寸校准。


## 28. 平台切换稳定性与观察路线完整序列（2026-12-05）

- 当前后 Motor 快照的 floor collider identity 变化时，grounded stable tick 计数归零；不能把前一平台的稳定帧继承给新平台。
- 自动化按完整 observation route 顺序验证 ObservationSlope → LowRootBranch → AnchorSidePlatform → BridgeDeck → EastLanding，每个平台 gate 都需要正确 collider identity 和重新累计的稳定接触。
- 观察路线与直接路线最终汇入相同 bridge_commit/east_exit；挑战完成仍要求同一 run 的 RootBridge 稳定和小怂固定贡献有效。
- 这些是合成 MotorSnapshot 的自动化集成测试，不等于真实玩家完整路线实走或 Android 真机物理验收。


## 29. 双路线平台证据完整自动化结果（2026-12-05）

- Godot 4.7.2 Stable CI Run `47470721869`：completed / success。
- Encounter route sampling：28/28；Player runtime：91/91；Little Timid encounter runtime：45/45。
- 完整回归 **1078 assertions passed，0 failed**；工程导入、场景实例化、全量回归和跨进程存档测试均通过。
- 新增 floor collider 切换时稳定 tick 归零；必须在新平台重新积累稳定接触，不能继承旧平台稳定帧。
- 直接路线完整验证 DirectApproach → BridgeDeck → EastLanding。
- 观察路线完整验证 ObservationSlope → LowRootBranch → AnchorSidePlatform → BridgeDeck → EastLanding，并在最后出口联合验证同 run 的 RootBridge 稳定与小怂固定贡献。
- 两条路线的 route_id 与 contribution_ids 独立保留；挑战结算失败时 abort 当前 run，不写存档、不创建经历。
- 以上证明自动化逻辑接线，不代表 Android 真机完整路线已验收；空间尺寸、碰撞边界、触屏操作与跳跃手感仍需真机实走。


## 30. 真实小怂行为参与双路线挑战结算（2026-12-05）

- Godot 4.7.2 Stable CI Run `47471053415`：completed / success；完整回归 **1078 assertions passed，0 failed**。
- Encounter route sampling：28/28。两条路线完成前，不再由测试直接写入 `_anchor_fact_active` 或手动调用 RootBridge 的伙伴事实 setter。
- 测试通过当前 run 的有效 `TetherSnapshot` 信号驱动小怂进入 ALERTED → SIGNALING → APPROACHING_ANCHOR → ANCHORING → FIXED_ANCHOR_ACTIVE；小怂使用真实 CharacterBody3D + move_and_slide() 沿场景作者路径移动并完成固定沉降。
- `anchor_fact_changed` 从小怂实际状态机发出，EncounterController 转交 RootBridge；RootBridge 同时消费有效 tether 和安全风压。只有真实伙伴事实、有效牵念与安全风压共同成立时，直接/观察路线的出口才会发出挑战完成。
- 这证明小怂行为→RootBridge→挑战结算的自动化集成闭环；玩家路线位置样本仍为 MotorSnapshot 合成测试，不等于玩家真实移动完整路线或 Android 真机验收。


## 31. 真实 CharacterMotor 物理位移专项测试（2026-12-05）

- 独立 `encounter_route_physical_test.gd` 移除 PlayerRuntimeLab 的大面积测试地板，只保留小怂遭遇场景作者平台作为实际地面。
- 玩家从 DirectApproach 上真实接地后，Controller 开始 run；通过 CharacterMotor 的 `set_move_direction` 驱动 CharacterBody3D 实际 `move_and_slide()`，由 Motor 自动发布物理快照。
- 真实物理路线已覆盖 DirectApproach 上跨过 direct_entry、在平台边缘主动请求跳跃、跨越间隙并由 BridgeDeck 实际承托落地、在 BridgeDeck 上跨过 bridge_commit、连续转移到 EastLanding，并在其上跨过 east_exit。
- 全程不手工发射 MotorSnapshot、不直接调用 gate.sample_segment。出口确实到达后，测试确认由于本专项未建立有效牵念与小怂贡献，遭遇权威按预期拒绝挑战并关闭 run；这不是通关成功。
- 观察路线完整 gate 序列仍由合成 MotorSnapshot 集成测试覆盖；尚未做玩家真实物理完整观察路线和 Android 真机操作。


## 32. 直接路线完整真实 Motor 物理穿越（2026-12-05）

- Godot 4.7.2 Stable CI Run `47471757372` completed / success。
- `Encounter route physical`：14/14；全量回归 **1092 assertions passed，0 failed**；场景导入、主场景实例化、全部回归及跨进程存档测试均通过。
- 真实 CharacterMotor 物理专项从 DirectApproach 上稳定接地开始，由 Motor 驱动玩家实际位移并通过 direct_entry。
- 玩家在 DirectApproach 上到达桥前起跳，跨越真实几何间隙，Motor 的 floor collider identity 确认玩家落在 BridgeDeck；随后实际跨过 bridge_commit。
- 玩家继续沿静态 BridgeDeck 移动，物理接触切换到 EastLanding；重新满足该平台的稳定接地门槛后，实际穿过 east_exit。
- 本测试未创建有效 TETHER / 小怂固定贡献，因此挑战结算应拒绝并 abort run；测试通过权威 `challenge_completion_rejected` 信号验证拒绝原因是 `bridge_passage_not_stable`。不把“路线几何走完”误报为“挑战成功”。
- 这只证明直接路线在 Godot CI 的物理测试场景中可由 CharacterMotor 完成真实物理跨越；不是 Android 真机操作验收，也不是观察路线的真实物理验收。桥面仍为静态碰撞体，正式动态桥体挑战尚未完成。


## 33. 双路线完整真实 Motor 物理穿越（2026-12-05）

- Godot 4.7.2 Stable CI Run `47472786089` completed / success。
- `Encounter route physical`：26/26；完整回归 **1104 assertions passed，0 failed**；工程导入、主场景实例化、所有自动化和跨进程存档读写均通过。
- 直接路线由真实 CharacterMotor 完成：DirectApproach → direct_entry → 主动跳跃跨越物理间隙 → BridgeDeck 落地 → bridge_commit → EastLanding 接触切换 → east_exit。
- 观察绕行由真实 CharacterMotor 完成：ObservationSlope → observation_entry → observation_stand → LowRootBranch → root_branch_pass → AnchorSidePlatform → anchor_side_arrival → 侧向主动跳跃 → BridgeDeck → bridge_commit → EastLanding → east_exit。
- 两条路线均由 Motor 实际执行 `move_and_slide()`，Controller 只消费 Motor 发布的真实物理 tick 与 floor collider identity；测试不手工发射 MotorSnapshot、不直接调用 gate.sample_segment。
- 本物理专项没有创建有效 TETHER 会话和小怂固定贡献；到达出口后权威结算按预期拒绝 `bridge_passage_not_stable` 并关闭 run。路线几何完成不等于挑战成功。
- 当前通过的是 Godot CI 中作者灰盒几何的物理穿越，不是 Android 真机验收。桥体仍为静态碰撞体；动态桥面、风压挑战的真实交互、有效贡献下的挑战成功和手机触控实测仍待完成。


## 34. 桥段路线门要求当前 run 的稳定通行事实（2026-12-05）

- 发现旧流程允许玩家在没有有效牵念/伙伴固定贡献时，仍然穿过 `bridge_commit` 与 `east_exit`，直到路线末端才统一拒绝挑战。对于实际玩法，这会让“桥段不稳定”只在事后被告知，玩家已经完成了几何穿越，却没有在关键动作发生时得到规则反馈。
- EncounterController 现在对 `bridge_commit` 和 `east_exit` 使用同一 run 的权威门槛：RootBridge 必须仍为 `PASSAGE_STABLE`，run_id 必须匹配，LittleTimidCompanion 的真实固定事实必须仍有效。RootBridge 的稳定状态本身要求有效 TETHER 张力、伙伴固定和安全风压共同成立。
- 不满足门槛时，Controller 不调用 DirectedRouteGate.sample_segment，因此 gate 不会消费当前 physics_tick，也不会推进 EncounterRouteSequence；当前物理穿越不构成路线证据，玩家恢复有效条件后可重新穿越 gate。它不是直接 abort，也不把暂时失稳当成失败经历。
- 满足门槛时仍要求前后 Motor 快照连续、稳定接地、同一作者指定 floor collider、正确方向和有限截面穿越。通过 `bridge_commit` 后还必须在稳定事实仍成立时通过 `east_exit`，最终挑战结算再次校验同 run 的桥体与伙伴事实。
- 自动化更新：Encounter route sampling **30/30**，Encounter route physical **26/26**；Godot 4.7.2 Stable CI Run `47476878222` completed / success，完整回归 **1114 assertions passed，0 failed**，没有失败测试。
- 自动化已验证：直接路线和观察路线在失稳时都不能消费桥段 gate；同一 run 的真实小怂固定行为和有效 TETHER 建立稳定通行后，两条路线都可重新穿越并完成；真实 CharacterMotor 物理专项在没有贡献时可走到东岸，但不会伪造 bridge_commit / east_exit 证据，也不会提前产生挑战失败结算。
- 这只是规则/证据层的门槛，不代表桥面已有动态碰撞、摆动或断裂表现。BridgeDeck 已由独立 RootBridgeMotionController 驱动为 AnimatableBody3D；RootBridgeController 仍不直接写桥体 Transform 或玩家运动，路线门也不能取代真实物理阻挡。运动桥面上的玩家物理稳定性和 Android 真机体验仍待验证。Android 真机体验、触控时序、风压窗口和正式灰盒尺寸仍待验证。


## 35. BridgeDeck 首版物理运动模块接入（2026-12-05）

- 新增 `RootBridgeMotionController`，挂载于 `Mechanisms/BridgeMotion`。它是 `Geometry/BridgeDeck` 的唯一 Transform 写入者；不修改 RootBridge 状态，不写玩家速度，不参与路线结算。
- `BridgeDeck` 从静态居中 StaticBody3D 改为以近端为旋转支点的单体 AnimatableBody3D。碰撞形状与网格沿局部 -Z 偏置，保留原有桥面空间覆盖范围；`sync_to_physics = true`，由物理帧同步移动碰撞体。
- 每个物理帧读取当前 RootBridge run_id、同 run WindCycle 压力和 passage stability。失稳时运动幅度随风压从较小基线增加到最大倾角；通行稳定时压低为低幅残余摆动；run 结束、run 不匹配或依赖失效时平滑回到作者初始姿态。
- 首版采用单轴小幅正弦俯仰，最大倾角灰盒初值收敛为 3°，稳定残余摆幅 0.2°；避免多段刚体链、自由绳索求解或多个脚本争夺 Transform。参数仅为可调灰盒初值，不是最终难度或手感定值。
- EastLanding 向桥下延伸，与 BridgeDeck 保持足够的水平重叠，避免运动桥面末端与东岸形成高度台阶/垂直碰撞墙；路线仍要求玩家实际由 EastLanding collider 承托后才可形成 east_exit 证据。
- 遭遇运行时自动化新增检查：运动模块与作者桥面节点绑定、桥面为 physics-synced AnimatableBody3D、风压确实改变桥面碰撞 Transform、失稳幅度大于稳定残余幅度、阵风恢复失稳后幅度增大、run abort 后运动包络复位。
- Godot 4.7.2 Stable CI Run `47479589350` completed / success；Little Timid encounter runtime **53/53**、Encounter route sampling **30/30**、Encounter route physical **30/30**，全套 **1126 assertions passed，0 failed**。真实 CharacterMotor 物理专项已覆盖 direct_bridge 与 observation_detour 在运动桥面上的跨越、未稳定时不消费 bridge gate，以及到达 EastLanding 时仍不伪造挑战完成。
- 直接路线的真实物理正向闭环已通过 CI：禁用近端藤端后，玩家从 DirectApproach 对准远端藤端建立真实 TETHER；小怂以 CharacterBody3D 走完作者路径并确认固定端；RootBridge 进入稳定状态；玩家主动跳上 AnimatableBody3D BridgeDeck，跨过 `bridge_commit`，转移到 EastLanding，等待稳定接地后穿过 `east_exit`；`challenge_completed` 确认 `little_timid_fixed_anchor` 贡献。
- `east_exit` 已从桥边缘后方移到 EastLanding 更深处（z=-22.5），给真实平台切换和稳定接地门槛留出足够物理距离，避免玩家在刚离开 BridgeDeck 时就越过终点门。
- 观察路线仍通过真实 CharacterMotor 验证了运动桥面跨越和无贡献时不伪造通关；观察路线在真实动态桥面上携带有效 TETHER/伙伴贡献的正向物理成功路径尚未专项实走。长时间站立/移动碰撞稳定性、Android 真机触控与实际手感仍是下一道 Gate。


## 36. RootBridgeMotionController 独立物理运动集成验收（2026-12-05）

- 新增 `tests/world/root_bridge_motion_controller_test.gd`，直接实例化正式小怂遭遇场景，不用测试替身替换 BridgeDeck / RootBridge / WindCycle / BridgeMotion 节点。
- 测试验证场景中的 `Mechanisms/BridgeMotion` 成功解析 `Geometry/BridgeDeck` 的 `AnimatableBody3D`，且 idle / run mismatch 边界下保持作者初始姿态。
- 通过确定性推进 WindCycle 到 GUST 高压阶段，确认同 run RootBridge 接收风压后，运动模块把桥面运动幅度提高到失稳包络，并在物理帧中实际改变 AnimatableBody3D 的 pitch Transform。
- 再将风周期重置到弱风，使用同 run 的有效 TetherSnapshot 与授权小怂实例固定事实使 RootBridge 进入 `PASSAGE_STABLE`；运动幅度下降至 `stable_sway_degrees`。随后再次提高风压，确认通行稳定性撤销且桥面运动幅度重新增加。
- 结束 RootBridge / WindCycle run 后，运动模块将幅度清零并平滑恢复到 `_ready()` 捕获的作者初始旋转。
- 新增独立测试 **17/17**；GitHub Actions Godot 4.7.2 Stable Run `47481242358` completed / success；完整回归 **1135 assertions passed，0 failed**，日志无 GDScript parse/runtime ERROR。
- 本测试证明的是规则事实→运动幅度→AnimatableBody3D 物理载体 Transform→run 结束复位的自动化链路。它没有证明玩家长期站在运动桥面上不会滑移/抖动，也没有验证桥面倾斜时 CharacterBody3D 的跨帧平台速度继承、玩家跳离桥面的运动连续性、观察路线在有效贡献下的完整真实玩家物理成功，以及 Android 真机触控/帧率/手感。这些仍是下一阶段的专项验收门槛。
- 当前 0.5°–3° 失稳倾角、0.2° 稳定残余摆幅与 0.28Hz 频率继续只是灰盒参数，不冻结为最终设计数值。

## 37. 观察路线有效贡献下的真实物理挑战闭环（2026-12-05）

- Godot 4.7.2 Stable CI Run `47485911031`（run #436）：completed / success；观察路线物理专项 **39/39**，完整回归 **1172 assertions passed，0 failed**。
- 玩家从 ObservationSlope 上真实接地开始，使用 LOOK + TETHER 输入意图对准近端藤蔓；小怂收到同 run 的有效连接后，沿作者路径以 CharacterBody3D / move_and_slide() 移动并真实进入 `FIXED_ANCHOR_ACTIVE`。
- 玩家随后按真实 Motor 位移完成 ObservationSlope → LowRootBranch → AnchorSidePlatform，并主动侧跳到运动中的 AnimatableBody3D BridgeDeck。
- 小怂固定事实成立后，玩家结束近端藤蔓会话，并在 BridgeDeck 上重新对准远端藤蔓、建立新的 TETHER session。两个会话使用同一输入 owner，近端会话正确 END，远端会话正确 BEGIN；遭遇 run 与小怂固定贡献不重置。
- 远端 TETHER 张力 + 同 run 小怂固定事实 + 安全风压重新使 RootBridge 达到 `PASSAGE_STABLE`。玩家在运动桥面上通过 `bridge_commit`，转移至 EastLanding，在正确平台稳定接地后穿过 `east_exit`。
- EncounterController 最终发出 `challenge_completed`，确认 `route_id=observation_detour`、当前 observation run_id，以及 `contribution_ids=[little_timid_fixed_anchor]`；不把路线与贡献压成互斥选项。
- 本测试不手工发射 MotorSnapshot、不直接调用 gate.sample_segment、不直接写小怂固定事实、不传送玩家位置。玩家位移由 CharacterMotor 实际物理帧完成。
- 这证明 Godot CI 中观察路线的有效贡献正向闭环，不等于 Android 触屏端到端验收。当前 LOOK/TETHER 使用 InputIntent 测试注入，移动使用 Motor 测试驱动；实际屏幕控件、双指时序、摄像机手感、桥体长时间承载和灰盒尺寸仍需 iQOO 13 真机实走。

## 38. 双路线动态桥面正向挑战与全量回归（2026-12-05）

- Godot 4.7.2 Stable CI Run `47486127469`（run #437）：completed / success。
- `Encounter route physical`：**39/39**；`Moving bridge player carry`：**21/21**；完整回归 **1173 assertions passed，0 failed**，23 个测试套件全部通过。
- direct_bridge 与 observation_detour 均已在动态 BridgeDeck 上完成真实 CharacterMotor 物理位移，并在同 run 的真实 TETHER、小怂固定事实和安全风压共同成立时成功结算。
- 移动桥面承载专项另外验证稳定微摆、GUST 强风、run 复位、离台平台速度继承和 Motor 重置。该专项不替代本路线专项；两者合并才覆盖动态桥面与挑战结算。
- 观察路线的近端→远端 TETHER 会话交接是当前灰盒的有效协作步骤：近端连接使小怂启动并完成固定，玩家随后在桥面切换到远端连接以保持跨桥/东岸距离内的有效张力。实际触屏交互呈现和提示方式尚未冻结。
- 尚未完成：Android 真机双指 LOOK/TETHER 与移动/跳跃的并发体验；桥体长期站立/反复跨越的物理稳定性与性能采样；正式美术/动画/音效；空间尺寸和数值手感校准；经历事实的持久化记录。当前仍不扩展 ProgressSnapshot schema v1，不创建 ExperienceRecorder 或表情簿 UI。

## 39. 真实触摸输入链路自动化验证（2026-12-05）

- TETHER runtime lab 现在不仅验证 Controller/Resolver/Anchor API，也挂载真实 TouchControls 并从 InputAdapter 输入事件入口注入多点触摸。
- 通过 1152×648 横屏测试视口，真实验证 MOVE + LOOK + TETHER 三指并行；额外 TETHER pointer 不能抢占原 owner；共享能力区切换时原 TETHER owner 收到 CANCEL；重新启用后真实松开发出 END。
- 该测试走完整 `TouchControls → InputAdapter → InputRouter → PlayerInputBridge → TetherSessionController` 路径，专项 18/18。
- Godot 4.7.2 Stable CI Run `47487072940`（run #442）completed / success，完整回归 **1184 assertions passed，0 failed**，23 suites 全通过。
- CI headless 环境没有原生 Window size，默认 SubViewport 为 64×64；测试明确设为 1152×648 横屏尺寸，确保 LOOK 触点实际落在控件内。InputAdapter 归一化同时保留 viewport 尺寸 fallback，避免无原生窗口的环境将 LOOK delta 清零。
- 这不是 Android 真机手指输入测试。屏幕安全区、真实触摸采样、系统边缘手势、摄像机灵敏度和三指并发体验仍需在 iQOO 13 上验证；正式能力装备/解锁 UI 驱动仍未接入。

## 40. 三指输入 owner 隔离回归补强（2026-12-05）

- 在共享能力区从 TETHER 切换为 EXPRESSION 时，必须只取消能力区当前 pointer owner；同时仍按住的 MOVE 与 LOOK 不应被区域重注册误取消。
- 测试在切换后继续拖动 MOVE/LOOK，并确认二者仍输出更新，之后正常释放；TETHER session 独立收到 CANCEL 并回到 IDLE。
- TETHER runtime lab **20/20**；TouchControls layout **121/121**。
- Godot 4.7.2 Stable CI Run `47487366930`（run #444）completed / success：**1258 assertions passed，0 failed**，23 suites 全通过。
- 这是自动化输入事件链路和 pointer owner 生命周期验证；Android 真机触控、系统手势和手感仍未验收。

## 41. 可运行的小怂遭遇宿主场景（2026-12-05）

新增 `scenes/little_timid_encounter_playground.tscn` 与 `scripts/world/little_timid_encounter_playground.gd`，将此前分散在测试构造中的父级服务组合变成可直接运行的独立灰盒宿主：

- 宿主拥有 Player / CharacterMotor / PlayerState / CameraController、InputAdapter / InputRouter / PlayerInputBridge、TetherTargetResolver / TetherSessionController 和 TouchControls。
- 宿主实例化完整 `little_timid_root_gorge.tscn`，不在遭遇子场景内部复制第二套 Player、输入路由或 TETHER 服务。
- 宿主在 _ready 中将真实服务注入 EncounterController，随后 begin_run；失败时明确报错，不静默进入半初始化状态。
- 触摸能力区默认切到 TETHER/「牵念」，方便在 Android 设备上直接体验持续按住连接；这只是该灰盒宿主的测试入口，不是最终能力装备/解锁设计。
- 新增 `tests/world/little_timid_encounter_playground_test.gd`：10/10 验证服务组合、run 启动、TETHER context、Near/Far anchor、RootBridge 与 LittleTimid 使用同一 run_id。
- CI workflow 增加独立 playground composition 测试步骤。Godot 4.7.2 Stable Run `47487760928`（run #450）completed / success：**1316 assertions passed，0 failed**，24 suites 全通过。
- 用户可在 Godot Android Editor 打开该场景并使用“运行当前场景”试跑；不修改项目 Main Scene。它是纯灰盒测试入口，尚未做 iQOO 13 真机体验验收。

### 41.1 宿主场景与正式产品场景的边界

该宿主的目的，是让已有 TETHER、NPC、路线、风压、桥面物理在真实父子场景组合下可运行，暴露后续手机体验问题。它不意味着第一章正式流程已经加入小怂，也不意味着能力 UI、章节切换、检查点恢复、经历记录、正式角色美术和教学引导已经完成。正式接入前仍需定义章节入口/退出、遭遇重置、失败恢复和可读的牵念交互提示。

