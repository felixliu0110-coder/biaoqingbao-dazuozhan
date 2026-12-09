# 第一章主场景与小怂遭遇整合记录（2026-12-05）

## 本轮目标

把已经独立验证的首关核心路线与小怂断根风道接成一个连续的第一章灰盒体验，同时保持全章只有一套玩家与全局运行时服务。

## 场景组合

- 主场景仍为 `scenes/first_encounter_graybox.tscn`。
- 小怂遭遇作为 `World/Encounters/LittleTimidRootGorge` 子场景实例化，根节点放置于 `(0, 0, -17.5)`；首关主地面与遭遇起始安全地面保持短距离重叠，直接路线平台和遭遇边界则位于主地面之外，避免路线采样受到重叠地面 collider 干扰。
- 遭遇边界由遭遇子场景自己的 `EncounterBounds` 提供；进入边界才创建新的临时 run。
- 小怂、风周期、根桥、藤蔓锚点、路线 gate 和遭遇控制器属于子场景。

## 共享服务

主场景唯一持有：

- Player / CharacterMotor / PlayerState / CameraRig；
- InputAdapter / InputRouter / TouchControls；
- ExpressionSystem / InteractionSystem / TargetResolver / WorldInteraction；
- TetherTargetResolver / TetherSessionController；
- LevelFlow / SaveRepository / ProgressSnapshot；
- 全局 HUD。

小怂遭遇不创建第二个 Player、相机、输入系统、HUD、LevelFlow 或 SaveRepository。主场景通过 `Chapter01EncounterHost` 把现有 Tether 服务、Player 和 CharacterMotor 注入 `LittleTimidEncounterController.bind_runtime()`。

## 牵念模式生命周期

1. 主场景初始保持欢笑模式，牵念 context 关闭。
2. 玩家进入断根风道边界时，遭遇控制器创建唯一 run_id，牵念服务切换到该 run context，HUD 的同一个能力按钮切换为牵念。
3. 玩家离开遭遇边界、运动重置或场景卸载时，遭遇 run 中止；牵念 context 关闭，能力按钮恢复欢笑。
4. 路线挑战成功后，主场景接收 `challenge_completed(route_id, run_id, contribution_ids)`，结束 run 并恢复欢笑模式。
5. 玩家跌入苔垫回落区时，由遭遇子场景的 `MossRecoveryTrigger` 请求现有 `LevelFlow.respawn()`；`motion_reset` 使当前遭遇 run 中止、牵念会话关闭，并回到唯一已配置章节检查点。

## 存档边界

本轮不修改 `ProgressSnapshot` schema v1、`SaveRepository` 或当前存档文件。

- 遭遇 run_id、路线 gate 进度和小怂固定端贡献属于临时 run 状态。
- 挑战成功只在当前主场景会话内标记完成并更新 HUD。
- 不把遭遇完成、路线 ID 或伙伴贡献写入当前首关扁平里程碑。
- 这遵循 `CHAPTER-PROGRESS-NAMESPACE-ADR-2026-12-05.md`：第二章接入前再设计版本化 campaign save 与章节隔离。

## 自动化验收

新增 `tests/world/chapter01_encounter_integration_test.gd`，验证：

- 主场景只有一套 Player、InputAdapter、InputRouter、CameraRig、TouchControls、LevelFlow 和 SaveRepository；
- 两个藤蔓锚点注册到主场景唯一 TetherTargetResolver；
- 遭遇未进入前不启动 run，牵念 context 关闭；
- 进入边界后 Player/Motor/Tether/Bridge/LittleTimid 使用同一 run_id；
- abort 与完成都会结束 run 并恢复欢笑按钮；
- 遭遇 abort/complete 均不改变 schema v1 进度 revision 或里程碑。

CI 与 Android 真机结果必须分别记录；本文件不把待运行 CI 或真机体验写成已通过。

## 尚未验收

- Godot 4.7.2 CI 对整合主场景的导入、实例化与新测试；
- 高台至断根风道的连续路线是否符合预期节奏；
- iQOO 13 上的实际系统 Safe Area 返回值与三指触控手感；
- 动态桥面上的站立、移动、跳跃、跨越稳定性；
- 首章整体首通时长与玩家理解度。

在上述 CI 通过后，再按设备准入门槛安排真机整合体验；不得把自动化场景组合测试等同于设备验收。


## CI 验收结果（2026-12-05）

- Godot 版本：4.7.2 Stable。
- Workflow Run：[`47501840664`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47501840664)。
- 对应代码提交：`702e8bc26c3046f64013085d52c6abc0a6701758`。
- 结果：completed / success。
- 测试套件：25。
- 断言：1361 passed，0 failed。
- 新增章节共享运行时整合测试：37 passed，0 failed。
- 主场景导入、主场景实例化、既有输入/牵念/遭遇/路线/桥体/存档回归均通过。

本次 CI 只证明 Godot headless 自动化与场景组合测试通过；不证明连续路线的实际手感、真实触屏边界、Android Safe Area 返回值或动态桥面真机碰撞稳定性。代码提交之后的文档更新提交不改变本次 CI 所覆盖的运行时代码。


## 苔垫失败恢复补充（2026-12-05）

断根风道的苔垫是安全失败面，不是第三条通关路线。由于它位于桥面下方，玩家落地后不能合理地自行跳回桥面。本轮为它增加独立 `MossRecoveryTrigger`，由主场景的 `Chapter01EncounterHost` 调用现有 `LevelFlow.respawn()`。

这一处理不创建遭遇专属检查点，不修改 ProgressSnapshot schema v1，也不写入遭遇里程碑。遭遇控制器通过已存在的 CharacterMotor `motion_reset` 订阅中止 run；TetherSessionController 由 run context 结束自动清理。整合测试覆盖该恢复链路及存档 revision 不变。


## 苔垫恢复后的完整回归结果（2026-12-05）

- Godot 4.7.2 Stable。
- Workflow Run：[`47502198084`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47502198084)。
- 对应运行时代码提交：`26b53f2875a59601c1399021420f0f3432ecd823`。
- 结果：completed / success。
- 测试套件：25。
- 断言：1367 passed，0 failed。
- 第一章共享运行时整合测试：43 passed，0 failed，新增覆盖苔垫触发、LevelFlow 检查点恢复、遭遇 run 中止、牵念 context 关闭、欢笑按钮恢复，以及存档 revision 不变。

此结果仍是 headless 自动化验收；Android 实机整合路线、触控手感、Safe Area 系统实值和移动桥碰撞稳定性仍未验收。



## 遭遇过程反馈补充（2026-12-05）

本轮补齐玩家在牵念过程中的即时反馈，仍由唯一的 `HUD/Instructions` 展示，不创建第二套 HUD 或新的持久化状态。

- `Chapter01EncounterHost` 监听当前小怂的行为状态：注意到牵念、回应、移动至另一端、固定藤蔓、固定完成、暂时恢复。
- 同一宿主监听 `RootBridgeController` 的桥体状态：牵念建立、小怂固定、风势过强、通道稳定。
- 所有状态反馈都校验活动 run_id；已结束或过期 run 的状态不能覆盖成功、失败和离开遭遇后的提示。
- 场景仍复用既有玩家、相机、输入、能力按钮、HUD、LevelFlow 和 SaveRepository；不改变 ProgressSnapshot schema v1。

自动化新增覆盖宿主依赖绑定、两个状态信号连接、小怂移动提示与强风恢复提示。它验证的是状态到 HUD 的连接和文案分支，不等同于美术表现、真实玩家理解度或 Android 实机手感验收。

### 本轮 CI（反馈接入代码）

- Workflow Run：[`47503282240`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47503282240)（#458）。
- 对应代码提交：`0dcabc5ed3b574cb0810985b4187b8b4ef7b3fc9`。
- Godot 4.7.2 Stable，25 个测试套件，1372 assertions passed，0 failed。
- 第一章共享运行时整合测试：48 passed，0 failed。

CI 仍只代表 headless 自动化结果；风道完整路线的可达性、玩家对风势提示的理解、实际触屏与动态桥面体验，仍需设备体验验收。



## 牵念失败原因提示补充（2026-12-05）

玩家按下牵念但没有选中目标时，原先只有控制器内部的 `session_rejected` 原因，没有面向玩家的恢复指引。本轮由 `Chapter01EncounterHost` 订阅既有信号，并按拒绝原因给出短提示：

- 没有目标：把镜头对准藤蔓锚点；
- 距离或角度不合适：靠近并重新瞄准；
- 视线被遮挡：换位置或角度；
- 锚点忙碌：尝试另一处锚点；
- 目标不支持牵念：寻找可连接的藤蔓。

拒绝提示只在当前遭遇 run 活跃时展示，不会污染场景外的欢笑提示，也不会写入存档。

### 最新自动化验收（含牵念失败提示）

- Workflow Run：[`47503552890`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47503552890)（#460）。
- 对应运行时代码提交：`cb03b8ec95381ec93ea0eaa185abfb3d4dc8a839`。
- Godot 4.7.2 Stable，25 个测试套件，1374 assertions passed，0 failed。
- 第一章共享运行时整合测试：50 passed，0 failed。

本轮所有结果仍属于 headless 自动化验收；iQOO 13 真机体验和 ENG-00J 设备准入签核仍未完成。


## 首关到小怂遭遇的物理连续性验收（2026-12-05）

本轮不再只检查场景节点和地面边界数值，而是在整合主场景中实际驱动 CharacterBody3D / CharacterMotor，逐段确认玩家能站在正确的碰撞地面上：

1. 首关主地面边缘（z = -12.5）：确认主地面实际成为 Motor 的 floor collider，遭遇尚未启动，欢笑能力仍可用。
2. 遭遇 StartSafeGround（z = -18）：确认玩家实际落在遭遇起始安全平台；跨入 EncounterBounds 后，才启动本次 run 并切换牵念。
3. DirectApproach（z = -24）：确认玩家实际从安全平台转移到直接路线平台，且仍属于同一个 encounter run。
4. 离开遭遇回到首关区域：确认临时 run 结束，能力按钮恢复欢笑。

同时增加主地面与 StartSafeGround、StartSafeGround 与 DirectApproach 的世界空间重叠检查，避免平台之间存在不可见的地面断缝。该测试只覆盖直接路线的入口连续性，不代表完整直接路线或观察绕行路线已经在整合主场景完成玩家验收；两条路线的桥面与出口物理测试仍由既有专项测试覆盖。

### 本轮最终 CI（包含连续入口物理验证）

- Workflow Run：[`47504328639`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47504328639)（#462）。
- 对应运行时代码提交：`083304778a079eba08f0eb402d40851ad94ab68e`。
- Godot 4.7.2 Stable，25 个测试套件，1383 assertions passed，0 failed。
- 第一章共享运行时整合测试：59 passed，0 failed。
- 新增物理入口验证：主地面 → StartSafeGround → DirectApproach 的实际 floor collider 顺序、进入遭遇后牵念切换、离开后欢笑恢复均通过。

这仍然是 CI 中的 headless 物理模拟，不等同于 iQOO 13 真机的移动手感、跳跃容错、三指触控、Android Safe Area 或性能验收。


### 物理入口测试范围说明

入口专项把玩家定位到三个采样位置，再让真实 CharacterBody3D / CharacterMotor 运行物理帧，以检查每个位置的实际 floor collider、遭遇边界触发和能力模式切换；它没有通过连续摇杆输入模拟整段步行。因此它证明的是地面碰撞接触与平台重叠关系，不证明玩家从首关一路连续走到遭遇区的操控手感或无缝移动体验。连续移动、转向、跳跃和观察路线入口仍需后续输入驱动测试及设备验收。



## 牵念连接表现层补齐（2026-12-05）

本轮在现有遭遇子场景 `Presentation` 节点挂载 `TetherConnectionPresenter`，只消费主场景唯一 `TetherSessionController` 发布的 `TetherSnapshot`，不新建目标解析器、不修改牵念玩法或角色物理。

- 有效快照驱动玩家端点至藤端锚点的实时连接线；每个新 physics_tick 更新端点与张力粗细。
- 当前有效目标通过世界空间标签明确显示为“近端藤端”或“远端藤端”。
- presenter 按 run_id、physics_tick 和 session_id 过滤跨 run、旧 tick 与已结束 session 的延迟快照；旧 session 即使携带更大的 tick，也不能覆盖新 session。
- END/CANCEL 对应的 inactive snapshot、run abort、挑战完成和场景卸载都会清除连接线与目标标签。
- 连接线使用纯视觉 Mesh，不创建绳索物理、不施加玩家力；桥体状态 HUD 继续复用既有 Chapter01EncounterHost，不重复创建 HUD。

新增 `tests/world/tether_connection_presentation_test.gd`，覆盖有效连接、近端/远端身份、端点更新、旧 tick、旧 run、旧 session 延迟快照、终止快照清理、run 切换清理；章节共享运行时集成测试同时验证 presenter 复用共享 Tether 服务并随 run 生命周期清理。

### CI 验收结果（连接表现层与生命周期）

- Workflow Run：[`47515787862`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47515787862)（#472）。
- 对应运行时代码与测试提交：`e654ef516b82adba80057a32f8d8bb6934f3a792`。
- Godot 4.7.2 Stable，完整 Runtime Validation 工作流成功。
- 全部 35 个 job steps 成功；自动化断言日志汇总 1399 个 PASS、0 个 FAIL。
- 新增牵念连接表现专项：19 passed，0 failed。
- 第一章共享运行时整合测试：64 passed，0 failed。

当前分支 HEAD 后续只有一笔文档提交 `07c6824a4bf8e0ceb22769b5b51b24bdc20e6bd4`；与 CI 代码提交比较确认差异仅为本文件 16 行文档记录，不改变运行时代码或测试行为。

CI 已验证场景导入、呈现组件挂载、快照端点更新、近端/远端身份、旧 tick/run/session 防回滚、终止事件清理、run abort/complete 生命周期及全量既有回归。它不验证 Android GPU 上的实际线条可读性、标签遮挡、不同屏幕比例下的世界空间文字大小或真机帧时间；这些仍需目标设备体验验收。


## 14. 生产场景牵念距离与物理路线测试对齐（2026-12-05）

审查发现一个容易被自动化掩盖的配置偏差：双路线物理测试显式把 `max_tether_distance` 设为 20.0 m，但第一章正式场景与小怂独立试玩场景此前仍使用控制器默认值 7.0 m。直接路线从近端藤端走到桥体提交门时，玩家与初始锚点的距离会超过 7.0 m；生产场景因此可能在玩家尚未完成桥体跨越前自动断开，尽管测试中的同一条路线通过。

修正：
- `scenes/first_encounter_graybox.tscn` 正式章节场景显式设置 `max_tether_distance = 20.0`。
- `scenes/little_timid_encounter_playground.tscn` 使用相同距离，避免独立试玩与正式章节规则不一致。
- `tests/world/chapter01_encounter_integration_test.gd` 增加配置断言，确保正式章节不会退回默认 7.0 m。
- 不扩大所有游戏场景的全局默认距离；20.0 m 只应用于这条已经按 20.0 m 验证的遭遇路线。


- 后续 CI 集成测试实际读取到正式章节控制器仍为 7.0 m（尽管场景文件已写入 20.0 m），因此不能只依赖场景序列化覆盖值。已将 TetherSessionController 的默认最大距离同步调整为 20.0 m，并在控制器单测与第一章共享运行时集成测试中分别锁定默认值和章节有效值。该异常的具体序列化/加载原因尚未确认，不将推测写成根因。

验收边界：
- 该配置对齐修复正在由 Godot CI 验证。
- 20.0 m 是当前灰盒直接路线的工程配置，不是最终绳索美术长度或已通过真机手感验证的结论。
- Android 真机仍需确认连接线视觉长度、跳跃时的张力反馈、远端藤端重定向和主动断开是否自然。
