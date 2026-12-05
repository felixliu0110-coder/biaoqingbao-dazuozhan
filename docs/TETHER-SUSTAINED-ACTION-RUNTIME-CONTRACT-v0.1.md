# 喜爱牵念连结：持续行动运行时契约 v0.1

> 状态：玩家侧持续连接核心与独立运行时验证场景已实现并通过 CI；小怂遭遇已接入独立 run context、藤端锚点，以及 Motor reset/out-of-bounds 时的 run 作废与 Tether 清理；真实路线证据采样、正式关卡接线和 Android 真机验收仍未完成。  
> 日期：2026-12-05

## 1. 决策摘要

喜爱（牵念）不是欢笑脉冲的另一个名称，而是一种**点按建立、再次点按解除的持续连接行动**。2026-12-05 用户真机体验暴露“跳跃与持续按住牵念冲突”，因此本节以下的新交互决策优先于本文早期的按住维持方案。

- 第一次点按能力按钮：尝试建立连接（BEGIN）；成功后进入 ACTIVE。
- 手指抬起（END）：只结束触控 pointer 捕获，不结束世界连接。
- 连接 ACTIVE 期间：玩家可独立移动、转镜头、跳跃和交互；Motor 每个 physics_tick 更新连接几何与张力快照。
- 再次点按能力按钮：主动解除当前连接，发布 inactive/zero-tension 快照。
- 失焦、暂停、系统触控 CANCEL、场景切换、目标失效、超距/遮挡、玩家重生或 run 结束：系统取消（CANCEL）。
- UI 在连接有效时把能力按钮标签切换为“断开”；解除后恢复“牵念”。

连接不是永久无条件状态：仍受目标有效性、距离、遮挡、上下文和遭遇生命周期约束。张力值只描述连接几何，不再作为“手指必须持续按住”或“连接是否存在”的同义词。

玩家可用另一根手指继续移动和观察。连接不接管 MOVE/LOOK，不锁住玩家，也不把玩家拉向锚点。首版“张力”只影响被连接的藤蔓/机关状态，不对玩家施加绳索约束或运动冲量。

这是一种明确、可触屏理解、容易取消且可自动化验证的最小语义。暂不做点按切换式常驻连接、复杂绳索求解、自由抓取 NPC 或多人连接。

## 2. 现有系统审查基线

当前分支代码事实：

- `InputIntent` 已有 BEGIN / UPDATE / END / CANCEL 阶段；Action 目前有 MOVE、LOOK、JUMP、INTERACT、EXPRESSION、CANCEL_ALL。
- `InputAdapter` 通过触控区域捕获单个 pointer，并按 action 维护 owner；MOVE 与 LOOK 可并行。当前支持的动作列表尚无 TETHER。
- `InputRouter` 将 EXPRESSION 路由为 `expression_phase_received`，并追踪离散动作生命周期；队列溢出时目前统一拒绝新事件。
- `PlayerInputBridge` 将表达输入转发给 `ExpressionSystem`；全局取消会调用表达系统的 `cancel_input`。
- `ExpressionSystem` 当前只允许 `laugh`，成功释放时产生唯一 pulse_token。
- `WorldInteraction` 只结算单次 pulse，不管理跨多个物理 tick 的连接会话。
- `CharacterMotor` 是玩家运动唯一写入权威；每个物理 tick 在 `move_and_slide()` 后发出带 physics_tick 的只读快照。它已有重生清理入口 `reset_motion()`。

因此，现有 InputIntent 的阶段模型可借鉴，但 TETHER 必须是独立 Action 和独立会话消费者；不得把喜爱塞入 ExpressionSystem 的 laugh 分支，也不得把每 tick 更新伪装成 pulse。

## 3. 首版输入语义

### 3.1 触屏布局

首版不增加第三个常驻大按钮，避免右侧操作区拥挤。保留当前“能力按钮”所在位置，但由当前装备的能力决定其语义和标签：

- 装备欢笑：该触控区域注册为 `InputIntent.Action.EXPRESSION`，显示“欢笑”，沿用现有脉冲行为。
- 装备喜爱：同一区域注册为新增 `InputIntent.Action.TETHER`，显示“牵念”，按住建立连接、松开结束。
- 能力切换只允许在该能力按钮没有活动 pointer/session 时发生；切换时必须先取消旧能力输入，再注销旧 region、注册新 action，避免旧触点跨能力复用。
- 跳跃、移动、镜头仍可与牵念并行。TETHER 与 MOVE 是不同 action owner；同一 TETHER 同时只允许一个 pointer owner。

这里的“装备”是能力槽语义，不等于已实现能力解锁/成长系统。首版先以测试配置切换能力。

### 3.2 输入事件

TETHER 只需要真实的 BEGIN、END、CANCEL：

- BEGIN：提出连接请求。不能在 BEGIN 时立即认为连接成功。
- UPDATE：不由触控拖动每帧发送。持续更新由 TetherSessionController 在 Motor 新 physics_tick 到达后执行。
- END：玩家主动松开，结束当前会话。
- CANCEL：系统/设备/场景异常终止，结束当前会话并记录原因。

这样即使手指静止不产生 drag 事件，连接仍会稳定更新；同时避免每帧向 InputRouter 队列塞入 UPDATE。

### 3.3 InputIntent / Router 的最小改动面

未来实现需要：

1. 在 `InputIntent.Action` 增加 TETHER，并同步更新 Action 合法范围、`is_discrete_action()`。
2. `InputAdapter._is_supported_action()` 接受 TETHER；复用现有 pointer capture、owner 和 END/CANCEL 生命周期。
3. `InputRouter` 增加 `tether_phase_received(intent)`，路由 BEGIN/END/CANCEL 并追踪活动 owner。
4. `PlayerInputBridge` 注入并转发到独立 `TetherSessionController`；全局取消时必须调用其 `cancel_input(reason)`。
5. `TouchControls` 能在同一能力按钮区域切换注册 action 和显示标签，区域注销必须使活动 pointer 发出 CANCEL。
6. 输入队列必须保证终止事件可靠：END/CANCEL 不得被普通队列满载静默丢弃。若容量耗尽，拒绝新的 BEGIN 优先于丢失已有会话的 END/CANCEL；CANCEL_ALL 继续走即时全局取消路径。

不得为了 TETHER 改写现有欢笑 token 生命周期或改变已验收的 MOVE/LOOK 触点归属规则。

## 4. 运行时模块与唯一写入权

建议模块：

- `TetherSessionController`：唯一连接会话权威；管理 begin/update/end/cancel、session_id、输入 owner、目标句柄、有效性与只读快照。
- `TetherTargetResolver`：只在 BEGIN 时解析一个可连接的环境锚点，返回 generation-guarded handle；不调用目标世界变更方法。
- `TetherTargetHandle`：稳定 target_id + generation + runtime instance identity；目标注销/重注册后旧 handle 失效。
- `TetherableAnchor`（或同等目标脚本）：声明自身可连接、连接点、最大有效距离/连接参数，并消费经过会话权威确认的连接状态。
- `RootBridgeController`：只消费有效连接快照和小怂固定事实，决定桥体规则状态；不处理输入、目标解析或 session 生命周期。

不复用当前 `TargetResolver` / `TargetHandle` 作为 TETHER 句柄：现有 Resolver 的缓存键是 pulse_token，职责是单次表达目标解析；直接复用会混淆脉冲与持续会话的身份和生命周期。可以借鉴它的稳定 ID、generation、二次校验与遮挡排序实现。

不新增通用事件总线或通用抓取框架。首版只支持作者明确标记的藤蔓锚点，不支持 NPC、玩家、任意刚体或动态物体。

## 5. TetherSession 状态机

```text
IDLE
  └─ valid BEGIN + target resolved + run active
       → ACTIVE
ACTIVE
  ├─ each new Motor physics_tick → refresh snapshot
  ├─ valid END → ENDED → IDLE
  └─ cancel / invalid target / out of range / occluded / reset / run abort
       → CANCELLED → IDLE
```

规则：

- 同一时刻最多一个 ACTIVE session。
- 每次有效 BEGIN 创建全新、单调不复用的 `tether_session_id`；不能使用 pulse_token、contact_token 或 experience_id。
- session 绑定当前 `encounter_run_id`（若在遭遇外使用，则绑定明确的 gameplay context ID）；run 失效会取消 session。
- 目标解析只在 BEGIN 时发生一次。之后每 tick 校验 handle generation、目标仍在树内、仍启用、连接点有效。
- BEGIN 必须验证目标兼容、距离、视线、玩家/目标有效性和当前 run 状态；失败返回明确原因，不创建 ACTIVE session。
- 重复 BEGIN：同一输入 owner/sequence 的重放幂等；其他 owner 在已有 ACTIVE session 时收到 `session_busy`。
- END/CANCEL 仅由匹配 owner 终止；非 owner 的终止请求不得结束他人的连接。
- 已结束 session 的迟到 END/CANCEL 幂等成功，不得影响后续新 session。
- 目标注销、generation 变化、场景卸载、玩家重生、run abort、应用暂停/失焦、输入禁用都会取消当前 session。
- 取消后必须先向消费者发布 inactive/zero-tension 快照，再清空内部句柄；不得让桥体保留上一个 tick 的张力。
- 不保存 session 到 ProgressSnapshot；场景重载不恢复活动连接。

## 6. 每物理 tick 的连接几何与张力

TetherSessionController 订阅当前 CharacterMotor 的 `snapshot_updated`。只处理严格递增的新 `physics_tick`，并在该快照对应的 `move_and_slide()` 完成后读取玩家连接点与目标连接点。

每次更新产出不可变快照，概念字段：

```text
TetherSnapshot
  session_id
  run_id
  target_id
  active
  physics_tick
  player_endpoint
  anchor_endpoint
  distance
  normalized_tension
  direction_to_anchor
  validity
```

张力首版采用可解释、可调的距离区间函数，不使用真实绳索求解：

- `distance <= slack_distance`：normalized_tension = 0。
- `slack_distance < distance < max_distance`：在区间内平滑归一化到 0..1。
- `distance >= max_distance`：会话立即失效并取消，不钳制成“仍有效的满张力”。
- 所有输入坐标、距离、参数必须 finite；max_distance 必须大于 slack_distance；连接点缺失/NaN 视为无效目标。

首版不把 tension 转成玩家冲量、速度、移动限制或自动牵引。方向向量和端点用于藤蔓/桥端的规则反馈；是否需要真实桥体受力留待独立物理 Gate。参数不在文档阶段定数值，必须灰盒实测。

### 6.1 遮挡

- BEGIN 时必须有无遮挡视线。
- ACTIVE 期间每个新物理 tick 重新验证玩家连接点到锚点的遮挡。
- 一旦被静态/动态阻挡物遮挡，本 tick 结束连接；首版不做宽限计时，以免出现玩家已看不见连接对象却仍施力的隐性状态。
- 视线检测必须排除玩家自身与目标自身碰撞体，且只检查连接专用 collision mask。

### 6.2 物理时序

- 连接快照必须在 CharacterMotor 的 `snapshot_updated` 后计算；不得在普通 `_process` 中读位置并与物理 tick 混合。
- 同一 physics_tick 最多更新一次。
- 不能让 TetherSessionController 写玩家 CharacterBody3D、Motor 或 PlayerState。
- RootBridgeController 消费最新快照；桥体视觉更新可以延迟到表现帧，但玩法状态只按已确认物理 tick 更新。

## 7. 桥体与藤蔓的消费契约

TetherSessionController 不知道桥体状态机。它只发布连接快照：

- `active=false`：桥体必须清除玩家连接贡献。
- `active=true` 且 `normalized_tension` 有效：桥体可将其作为玩家侧牵引输入。
- session_id 或 run_id 不匹配当前遭遇：拒绝快照。
- physics_tick 旧于当前已消费 tick：拒绝快照。
- 同一 session/tick 重放：幂等，不重复施加逻辑效果。

RootBridgeController 自己组合：
1. 玩家侧有效牵引；
2. 小怂自主固定端事实；
3. 当前风周期阶段。

只有三者达到关卡定义的通行条件时，桥体才进入可通过状态。小怂固定端不能被玩家 TETHER 目标系统直接控制；小怂的自主行为状态机仍是其贡献事实的唯一来源。

首版桥面保持静态碰撞。Tether 先影响确定性的机关状态与视觉反馈，不对桥面施加动态刚体力。若以后加入 AnimatableBody3D，另立物理 Gate，不改变本会话契约。

## 8. 失败、取消与恢复矩阵

| 事件 | 结果 | 必须清理 |
|---|---|---|
| 玩家主动松开 | ENDED | 当前 session、目标句柄、张力归零 |
| 触控 CANCEL / 手指被系统取消 | CANCELLED | 同上 |
| 应用失焦/暂停/输入禁用 | CANCELLED | 同上 |
| 能力槽切换 | 先 CANCEL，再切换 | 旧 owner 与 region |
| 玩家超距或连接被遮挡 | CANCELLED | 同上 |
| 目标离树/注销/禁用/generation 变化 | CANCELLED | 同上 |
| Motor 引用替换或玩家重生 | CANCELLED | tick 基线、端点缓存 |
| EncounterRun abort/completed | CANCELLED | run 关联与连接快照 |
| 场景卸载/服务重绑定 | CANCELLED | 信号连接与旧服务引用 |
| 重复 END/CANCEL | 幂等 | 不影响新 session |

恢复策略：重生后不自动恢复牵念连接；玩家必须重新瞄准/选择锚点并按住能力按钮。不得把重生前 session 与新 run 组合。

## 9. 自动化验收清单

### 输入与触控
- [ ] 欢笑能力仍走原 EXPRESSION → ExpressionSystem → pulse 链路。
- [ ] 牵念能力走 TETHER → TetherSessionController，不触发 pulse_released。
- [ ] 按住期间无 drag 事件也能按 Motor physics_tick 持续更新。
- [ ] 同一能力按钮可在欢笑/牵念模式间切换，活动触点时切换会先 CANCEL。
- [ ] MOVE + LOOK + TETHER 可按设备设计并行；TETHER 只有一个 owner。
- [ ] END/CANCEL 在队列压力下不会被静默丢弃；队列满时优先拒绝新的 BEGIN。
- [ ] 失焦、暂停、触控取消、区域注销、场景卸载都终止 session。

### 目标与会话
- [ ] BEGIN 的无目标、超距、遮挡、目标忙、无效 run 均失败关闭。
- [ ] 同一目标重注册后旧 generation handle 失效。
- [ ] 重复 BEGIN / END / CANCEL 幂等；非 owner 无法终止连接。
- [ ] 同时只存在一个 ACTIVE session；迟到旧事件不能终止新 session。
- [ ] session_id 不与 pulse_token/contact_token/experience_id 混用。

### 几何与桥体
- [ ] 每个 physics_tick 最多更新一次；重复 tick 不重复推进。
- [ ] slack、有效张力区间、max_distance 断开边界正确。
- [ ] 非 finite 坐标/参数、丢失端点、目标失效会取消并归零。
- [ ] ACTIVE 期间遮挡会断开。
- [ ] TETHER 不写玩家 velocity/transform，不产生玩家冲量。
- [ ] 旧 run、旧 session、旧 physics_tick 的快照不能改变当前桥体。
- [ ] 小怂未真实固定时，玩家单独牵引不能伪造伙伴贡献。
- [ ] 重生/卸载后旧 session 不复活，桥体不会残留张力。

## 10. 分阶段实现顺序

1. **输入契约测试**：先给 InputIntent / Adapter / Router / Bridge 增加 TETHER action 和终止事件保证；欢笑回归必须保持不变。
2. **目标解析**：建立仅用于 TETHER 的稳定锚点注册、generation handle、视线与距离解析；先用测试锚点，不接桥体。
3. **会话状态机**：实现 begin/end/cancel、owner、run_id、session_id 和生命周期取消。
4. **Motor tick 几何快照**：只读采样位置、距离、张力；确认不写玩家运动。
5. **藤蔓测试目标**：消费快照，验证连接/断开与幂等，不引入桥体。
6. **桥体状态接入**：RootBridgeController 消费快照与小怂固定事实；桥面仍静态。
7. **真机触控体验**：在 Android 上验证双指移动+按住、按钮遮挡、松开可靠性、误触与取消；之后再调张力区间。

每阶段都需要独立测试；前一阶段未通过，不叠加下一阶段。

## 11. 不做与未决参数

不做：
- 每帧创建 pulse_token；
- 把 TETHER 连接塞进 ExpressionSystem；
- 复用 pulse 缓存作为 session ledger；
- 让 TETHER 目标直接调用玩家 Motor；
- 真实绳索/弹簧/刚体链求解；
- 拉扯小怂或其他有自主行为的角色；
- 让动画或 HUD 成为连接成立的证据；
- 将活动 session 写入存档；
- 为首版预建通用抓取/绳索框架。

待灰盒验证的参数：slack_distance、max_distance、张力曲线、锚点位置、瞄准角度、视线碰撞层、触控按钮尺寸与布局、遮挡断开时机。这些不能凭空冻结。

## 12. 当前结论

首版喜爱能力采用**按住维持、松开结束、系统异常取消**的持续连接模型。它有独立 TETHER 输入 action、独立 TetherSessionController、独立锚点句柄和每 Motor 物理 tick 的只读快照。它不属于欢笑脉冲系统，不写玩家运动，不直接控制小怂，也不直接写存档。

### 12.1 实现进度（2026-12-05）

**阶段 A–D：输入、目标解析、会话状态机和 Motor tick 快照均已实现，并通过 Godot 4.7.2 Stable CI。**

- **输入管线：** InputIntent 独立 TETHER Action；InputAdapter 捕获 pointer BEGIN/END/CANCEL；InputRouter 独立发出 tether_phase_received；离散队列软容量满时拒绝新普通事件但保留终止事件；PlayerInputBridge 有可选控制器转发与全局取消；TouchControls 可通过 set_tether_mode 在同一按钮切换欢笑/牵念，切换先取消旧 pointer。
- **目标解析：** 新增 TetherTargetHandle / TetherTargetResolver；锚点注册要求 supports_tether；稳定 ID + generation + runtime instance identity 防止旧引用复活；BEGIN 只解析一次，按兼容、距离、角度、无遮挡、非 busy 选择目标；提供每 tick 视线与 handle 有效性复验。
- **会话状态机：** 新增 TetherSessionController；单活动 session、owner 校验、session_id、context_id、BEGIN/END/CANCEL、重复 BEGIN 幂等、非 owner 终止拒绝、全局取消、运行时重绑定与场景卸载取消。
- **物理快照：** 只订阅 CharacterMotor.snapshot_updated；严格递增 physics_tick 去重；读取玩家/锚点端点，验证 finite、距离、视线和目标状态；按 slack/max_distance 生成 0..1 normalized_tension；距离越界、Motor motion_locked、falling_out_of_bounds、context 变化均发布 inactive/zero-tension 快照。没有写玩家 velocity/transform。
- **锚点组件：** 新增 TetherableAnchor，可绑定 resolver、稳定 ID、可选独立连接点，支持 enabled/busy；禁用/离树注销旧 generation，重新启用注册新 generation。控制器每 tick 复验 supports_tether 与 busy 状态。
- **端到端验证：** `scenes/player_runtime_lab.tscn` 已接入 TetherTargetResolver、TetherSessionController、TetherableAnchor，并通过 InputRouter → PlayerInputBridge → Controller → Resolver → Anchor 的 BEGIN/END 集成测试。该场景是专用运行时验证场景，不是第一章正式关卡接入。
- **自动化：** InputRouter 55/55；TetherTargetResolver 14/14；TetherSessionController 15/15；TetherableAnchor 5/5；Tether runtime lab 7/7。完整 CI Run `47462614817` completed / success；未发现脚本/运行时 ERROR。小怂遭遇运行时 30/30，全套回归合计 **960 assertions passed，0 failed**。新增 RootBridgeController / WindCycleController 的状态联动与同 tick 连接释放覆盖。

**尚未完成：**
- 未在正式游戏场景中实例化并配置 TetherSessionController；PlayerInputBridge 的导出路径仍需由实际玩家场景配置。
- TetherableAnchor 已在独立小怂断根风道 blockout 场景中布置 NearVineTarget / FarVineTarget 两枚静态藤端锚点，并由遭遇控制器注入父场景 resolver 注册；当前仅是环境端点，不代表藤蔓受力/桥体已实现。
- 尚未接入能力装备/解锁系统；TouchControls 的模式切换 API 已有，但没有正式游戏 UI/装备状态驱动。
- 已新增 LittleTimidEncounterController 管理本遭遇临时 run_id；RootBridgeController 消费当前 run 的 TetherSnapshot、伙伴固定事实与风压阶段，WindCycleController 提供四阶段局部风压循环。尚未完成 DirectedRouteGate 和小怂行为状态机。
- 尚未进行 Android 真机双指牵念测试、真实遮挡物测试或桥体灰盒体验验证。

下一步：实现小怂自身行为状态机，让伙伴固定事实来自真实行为完成和固定端生效，而不是测试/外部手动调用；随后再接 DirectedRouteGate。桥面仍保持静态碰撞，风周期参数也仍是灰盒待调值。


## Motor reset 与遭遇 run 边界补充（2026-12-05）

- CharacterMotor 的 `reset_motion()` 现在在同步重置速度、输入、位置和快照后发出 `motion_reset(snapshot)`；该通知不是输入/动画事件，而是 Motor 权威运动生命周期事实。
- LittleTimidEncounterController 在注入 Motor 时订阅 `motion_reset` 与 `out_of_bounds`；任一发生且遭遇 run 活跃时，立即 abort 当前 run，关闭 Tether context、撤销小怂固定贡献并重置 RootBridge/WindCycle。
- Motor reset 后不能沿用原 run_id；玩家若重新进入遭遇，必须显式 begin_run 创建新 run。
- 遭遇离场和 Motor 服务重新绑定时会断开旧 Motor 信号，避免陈旧服务继续废弃新 run。
- 自动化增加 Motor.reset_motion → encounter abort → tether cancel → companion contribution revoke → fresh run 重启闭环。
- 这一步只建立生命周期失效边界；物理位置采样、DirectedRouteGate 场景实例与路线顺序接线仍未完成。


## 12.2 Motor 重置生命周期接入与验证（2026-12-05）

- CharacterMotor 新增 `motion_reset(snapshot)`：`reset_motion()` 完成位置/速度/缓存输入清理并发布重置快照后，同步发出该信号。
- LittleTimidEncounterController 在绑定父场景 Motor 时订阅 `motion_reset` 和 `out_of_bounds`；当前 run 遇到任一事实即 abort，关闭 Tether context、撤销小怂固定贡献、重置 RootBridge/WindCycle。
- Motor 重新绑定或遭遇场景离树时断开旧 Motor 信号；避免旧服务回调污染新 run。
- 自动化新增重生中止闭环：当前 run → Motor.reset_motion → run 清空 → Tether inactive → 伙伴贡献撤销 → 新 run 使用新 ID 重启。
- Godot 4.7.2 Stable CI Run `47468180353` completed / success；小怂遭遇运行时 43/43，完整回归 **1046 assertions passed，0 failed**。
- 当前没有把玩家位置采样或 DirectedRouteGate 摆放接入 EncounterController；这次只证明重生/越界能使临时遭遇上下文失效，不能据此声称路线证据链已完成。


### 12.3 重置通知的采样顺序约束（2026-12-05）

`reset_motion()` 必须先发出 `motion_reset(snapshot)`，再发出 `snapshot_updated(snapshot)`。原因：未来 EncounterController 会在 `snapshot_updated` 回调中读取玩家位置并向 DirectedRouteGate 提交相邻物理 tick 线段；若先发布新位置快照、后通知 reset，消费者可能把重生前最后位置与检查点位置连接成一次虚假的 gate 穿越。因此 reset 生命周期通知先废弃 run/采样基线，随后才允许普通快照消费者观察重置后状态。自动化对信号顺序作明确断言。

## 12.4 真实触屏控件到 TETHER 会话的并发输入验证（2026-12-05）

此前第 12 节中的 Tether runtime lab 7/7 是 InputRouter / PlayerInputBridge / TetherSessionController 的语义集成测试；本节更新为真实 TouchControls → InputAdapter → InputRouter → PlayerInputBridge → TetherSessionController 的触屏事件链验证，不再把旧断言数当作当前状态。

- 测试直接实例化 `scenes/player_runtime_lab.tscn`，并创建真实 `TouchControls` 控件，切换共享能力区域到“牵念”模式。
- 注入三个独立触点：MOVE、LOOK、TETHER 同时持有。测试断言 MOVE 与 LOOK 持续收到非零更新，TETHER 进入 ACTIVE。
- 第四个触点同时按在 TETHER 区域时被 action owner 仲裁拒绝，不能抢占第三个触点的所有权。
- 按住 TETHER 时切换共享能力按钮到“欢笑”，原 TETHER owner 收到 CANCEL，会话回到 IDLE；控件恢复欢笑标签。
- 再切回牵念后用新触点 BEGIN，松开同一触点发送 END，session 正常关闭；BEGIN/END pointer identity 一致。
- 测试显式设置 1152×648 横屏测试窗口，避免 headless 默认 64×64 视口把 LOOK 区域缩成不具代表性的布局；这不是对手机分辨率或安全区的最终适配结论。
- Godot 4.7.2 Stable CI Run `47487072940`（run #442）completed / success：Tether runtime lab **18/18**；完整回归 **1184 assertions passed，0 failed**，23 suites 全部通过。
- 本测试使用真实 Godot 触屏事件对象和真实 UI/输入链，但事件由自动化测试注入；没有在 Android 设备上执行真实手指操作。因此只证明控件映射、并发 owner 仲裁、模式切换取消和释放语义，不代表 Android 多指触控、屏幕比例/刘海安全区、实际相机灵敏度或用户手感已验收。

## 13. TouchControls → TETHER 真实输入链路验收（2026-12-05）

前文第 9–12 节中的“尚未接入正式游戏 UI/装备状态驱动”和“尚未进行 Android 真机双指牵念测试”是当时的阶段记录。此处补充后续自动化验证结果，不将其误读为真机验收：

- `tests/world/tether_runtime_lab_test.gd` 现加载真实 `scenes/player_runtime_lab.tscn`，并挂载真实 `scripts/input/touch_controls.gd` 控件；测试通过 `InputEventScreenTouch` / `InputEventScreenDrag` 事件进入 InputAdapter，而非直接调用 TetherSessionController 的 begin/end 方法。
- 输入路径为 `TouchControls → InputAdapter → InputRouter → PlayerInputBridge → TetherSessionController`，TetherTargetResolver 与 TetherableAnchor 使用真实 runtime lab 节点。
- 横屏视口设为 1152×648，验证三个独立触点并行：
  - pointer 1 持续 MOVE；
  - pointer 2 持续 LOOK；
  - pointer 3 BEGIN TETHER 并成为唯一 owner；
  - pointer 4 同时按下 TETHER 区域时被拒绝，不能抢占 owner。
- 运行期间 MOVE/LOOK/TETHER 三个 action 同时保持有效；将共享能力区从 TETHER 切换回 EXPRESSION 时，pointer 3 收到 CANCEL，TetherSessionController 回到 IDLE；再次切换为 TETHER 后，pointer 5 真实按下/松开产生 BEGIN/END，session 正确关闭。
- 专项由原 7 项扩展为 **18/18 assertions passed**。
- Godot 4.7.2 Stable CI Run `47487072940`（run #442）completed / success；完整回归 **1184 assertions passed，0 failed**，23 个 suites 全部通过。双路线 Encounter route physical 39/39、移动桥承载 21/21 同时回归通过。
- 期间发现 headless CI 的 DisplayServer window size 为 (0,0)，默认 SubViewport 为 64×64；原测试 LOOK 触点实际落在控件区域外。修正测试视口为 1152×648 后，LOOK 真实触摸拖动被正确采集。没有放宽 LOOK 断言，也没有绕过 Adapter/Router。

**验收边界：** 以上证明触摸事件对象在 Godot 自动化环境中经过真实控件与输入管线，并证明三指 action owner 仲裁、TETHER BEGIN/END/CANCEL 生命周期；不证明 Android 设备实际多指采样、系统手势冲突、设备分辨率适配、屏幕安全区、摄像机灵敏度和操作手感。正式 UI 的能力装备/解锁驱动仍未接入；当前测试通过 `set_tether_mode()` 显式切换模式。Android 真机验证仍是下一道门槛。

## 12.5 横屏触控布局的多宽高比边界验证（2026-12-05）

- 扩展 `tests/input/touch_controls_layout_test.gd`，不只覆盖常见手机横屏，还覆盖 4:3 横屏、紧凑窗口、19.5:9 手机横屏和 32:9 超宽屏。
- 当前覆盖尺寸：915×412、844×390、640×360、1280×720、800×600、1024×600、2340×1080、2560×1080。
- 每种尺寸验证 MOVE 命中区域在屏幕内且不侵入右侧 LOOK 区；摇杆可视半径不侵入 LOOK；LOOK/JUMP/能力/交互命中区域在屏幕内；MOVE 与 LOOK 不重叠；跳跃/能力/交互按钮彼此不重叠；按钮命中边长至少 64 logical pixels。
- Godot 4.7.2 Stable CI Run `47487315794`（run #443）completed / success：TouchControls layout **121/121**；完整回归 **1256 assertions passed，0 failed**，23 suites 全部通过。
- 该验证只覆盖逻辑视口尺寸与控件矩形，不模拟刘海、圆角、系统手势区、Android DisplayServer safe area、屏幕旋转过程中的真实输入取消或厂商触控采样差异；这些仍需在 iQOO 13 真机验证。

### 13.1 MOVE/LOOK 与共享 TETHER 能力区的捕获隔离回归（2026-12-05）

- 在 TETHER 按住期间将共享能力区切换回 EXPRESSION，原 TETHER pointer 必须收到 CANCEL，session 回到 IDLE。
- 同一时刻仍按住的 MOVE 与 LOOK pointer 不应因能力区 unregister/register 而丢失捕获。
- 测试在切换后继续拖动 MOVE 与 LOOK 两个 pointer，并分别断言收到新的 MOVE/LOOK 更新；之后才释放这两个 pointer。
- TETHER runtime lab 由 18 项扩展为 **20/20 assertions passed**。
- Godot 4.7.2 Stable CI Run `47487366930`（run #444）completed / success：完整回归 **1258 assertions passed，0 failed**，23 suites 全部通过；TouchControls layout 121/121。
- 该结果验证输入 owner 生命周期隔离，不证明真实设备的触控采样率、触摸坐标映射或系统手势行为。

## 12.6 TouchControls 的 Android Safe Area 适配（2026-12-05）

- TouchControls 现在与顶部 SafeAreaHudLabel 一样读取 Android `DisplayServer.get_display_safe_area()`。
- 将物理屏幕 safe rect 的两个角点先通过 Viewport screen transform 转换到 viewport 坐标，再通过 TouchControls 的 canvas transform 转换到控件本地坐标；避免把物理屏幕像素直接当成 CanvasLayer 逻辑坐标。
- MOVE、LOOK、跳跃、能力和交互区域都相对 safe rect 布局，并保留原先的按钮间距、动态摇杆和 MOVE/LOOK 分区规则。
- `_layout_regions(safe_rect_override)` 提供确定性布局测试入口；生产运行时不传 override，由 Android DisplayServer 读取系统 safe area。非 Android 平台默认使用完整 viewport。
- 布局测试对 8 种横屏尺寸分别执行正常视口和模拟 cutout inset（左右各 36、上下各 18 logical pixels）两种布局，验证五个命中区域均落在 safe rect 内，跳跃/能力按钮不重叠。
- Godot 4.7.2 Stable CI Run `47487588249`（run #446）completed / success：TouchControls layout **169/169**；完整回归 **1306 assertions passed，0 failed**，23 suites 全部通过。
- CI 仅模拟 safe rect 几何，不会在 Linux 上执行 Android DisplayServer 分支，也不能证明厂商系统返回的物理 safe rect 与 viewport transform 在 iQOO 13 上完全一致。仍需真机检查刘海/圆角、横屏导航手势区、旋转和恢复后输入取消。

## 12.7 视口变化时活动触点的强制取消（2026-12-05）

- InputAdapter 监听当前 Viewport 的 `size_changed`；当尺寸真实变化且 `cancel_on_viewport_resize=true` 时，调用全局 `cancel_all(VIEWPORT_RESIZED)`。
- Tether runtime lab 现使用真实 TouchControls 与 InputAdapter：TETHER 活动期间改变测试 Window 尺寸，等待 Viewport resize，验证 Controller 回到 IDLE、原 pointer 收到且只收到对应 CANCEL，取消原因精确为 `VIEWPORT_RESIZED`。
- 这避免屏幕旋转/窗口尺寸变化后继续沿用旧触点坐标与旧区域所有权。TouchControls 随 Control resize 重新布局，新的触点必须重新 BEGIN。
- Godot 4.7.2 Stable CI Run `47487826213`（run #451）completed / success：Tether runtime lab **24/24**；TouchControls layout **169/169**；完整回归 **1320 assertions passed，0 failed**，24 个测试套件全部通过（包含 Little Timid encounter playground composition）。
- 这是 Window/Viewport resize 自动化，不等同于 Android 实际旋转、系统手势抢占、应用暂停/恢复、DisplayServer safe area 动态变化的真机验收。

## 12.8 应用切入后台时取消持续牵念（2026-12-05）

- TETHER 按住期间触发 InputAdapter 的 `NOTIFICATION_APPLICATION_PAUSED`，验证旧 pointer 收到唯一 CANCEL、取消原因是 `APP_PAUSED`，TetherSessionController 从 ACTIVE 回到 IDLE。
- 该路径不依赖系统额外发送普通触摸 release；避免应用切后台后遗留持续连接。
- 与 viewport resize 取消测试共同覆盖两类移动设备常见输入生命周期中断：坐标系变化与应用暂停。
- Godot 4.7.2 Stable CI Run `47488025824`（run #452）completed / success：Tether runtime lab **28/28**、TouchControls layout **169/169**；完整回归 **1324 assertions passed，0 failed**，24 个测试套件全部通过。
- 测试直接触发 Godot Node application-pause notification，不是 Android OS 真正切后台/恢复的设备级验证；还需真机确认系统通知时序、音频/焦点恢复以及旧 pointer 不会复活。



---

## 13. 交互语义修订：点按切换式持续连接（2026-12-05）

**本节为当前有效决策，覆盖本文早期所有“按住维持、松开结束”的描述。** 修订原因是实际 Android 玩家体验：跳跃与持续按住牵念在同一触屏操作中发生冲突，玩家一按跳跃就松开连接，桥梁状态随之失效。该设计把技术上的 pointer 生命周期错误地等同于世界中的连接生命周期。

### 13.1 新输入语义

| 玩家动作 | Input 事件 | 世界连接结果 |
|---|---|---|
| 首次点按牵念 | BEGIN | 解析当前瞄准藤端，成功则建立 ACTIVE session |
| 手指抬起 | END | 释放 pointer owner，ACTIVE session 保持 |
| 连接期间移动/转镜头/跳跃 | MOVE/LOOK/JUMP | 不改变 TETHER session |
| 再次点按牵念 | 新 BEGIN | 解除当前 ACTIVE session，发布 inactive snapshot |
| 系统取消/应用暂停/场景卸载/run abort | CANCEL 或全局取消 | 立即解除连接并清理表现 |

触控区域仍只允许一个瞬时 pointer owner；连接建立后不占用手指，也不要求玩家用第二根手指长期压住按钮。

### 13.2 会话规则

- ACTIVE session 不再绑定持续按压的 pointer 生命周期；pointer owner 只用于识别建立连接时的系统 CANCEL。
- 收到匹配 BEGIN 后建立连接；收到匹配 END 只清空 pointer owner，不结束 session。
- ACTIVE 状态下收到新的 BEGIN，视为玩家主动断开；不得重新解析目标，也不得产生 session_busy。
- 同一 pointer 重复 BEGIN 幂等；非 owner END/CANCEL 不得结束连接。
- 系统全局取消仍然无条件解除连接，确保切后台、旋转/resize、模态 UI、输入禁用时不遗留活动连接。
- 距离、遮挡、目标 generation、目标注销、玩家重生和 encounter context 仍是权威失效条件。

### 13.3 连接与张力的语义拆分

- snapshot.active 表示玩家与藤端之间的连接是否存在。
- normalized_tension 表示当前端点距离相对于 slack/max 距离的几何张力，用于连接线粗细、藤蔓受力表现等。
- 桥梁和小怂协作规则消费有效、允许的 ACTIVE connection，不再要求 normalized_tension ≥ 0.15 才承认玩家连接贡献。
- 这样玩家跳跃改变端点距离时，只会改变张力表现；只要未超距、未遮挡、目标有效，连接不会因张力短暂降低而被误判为松手。
- 若未来玩法确实需要“拉紧”作为独立动作，应另设可读的拉紧/松弛状态与玩家反馈，不得偷偷把它混进连接是否 ACTIVE 的判断。

### 13.4 玩家反馈

- 连接成功：按钮标签变为“断开”，连接线持续可见。
- 连接断开：按钮恢复“牵念”，连接线与目标标签清理。
- 桥稳定：明确提示“可以通过”，并告知跳跃不会解除连接。
- 风压过强：说明当前风险与可观察的安全窗口，不再要求玩家“保持按住等待”。
- 系统自动取消：给出明确原因（超距、遮挡、目标失效、离开遭遇等），避免玩家把失效误认为按钮操作问题。

### 13.5 自动化验收新增要求

- [ ] TETHER BEGIN 建立连接后，正常 END 只释放 pointer，不结束 session。
- [ ] 玩家跳跃输入不会改变 TETHER session 状态。
- [ ] 第二次点按 BEGIN 主动断开连接并发布 inactive snapshot。
- [ ] UI 按钮随 session_state_changed 在“牵念/断开”之间切换。
- [ ] 跳跃期间若距离仍在 max_tether_distance 内、无遮挡且目标有效，连接持续 ACTIVE。
- [ ] 张力低于旧 0.15 阈值但连接仍 ACTIVE 时，桥梁和小怂仍识别有效玩家连接。
- [ ] 系统取消、应用暂停、resize、run abort、重生仍会清理 session 和表现。

### 13.6 当前实现边界

本轮已将 TetherSessionController 改为点按切换式 session；TouchControls 会在 ACTIVE 时显示“断开”；章节 HUD 与小怂试玩入口已更新为点按提示；RootBridgeController 与 LittleTimidEncounterController 改为消费有效 ACTIVE connection，而非旧的 0.15 张力门槛。

自动化结果以本次代码提交触发的 Runtime Validation CI 为准。Android 真机还需验证：连接后松开手指、按跳跃、跨越桥台间隔、连接线随动、主动二次点按断开、超距/遮挡自动断开。未通过真机体验前，不得宣称该操作问题已在设备上解决。
