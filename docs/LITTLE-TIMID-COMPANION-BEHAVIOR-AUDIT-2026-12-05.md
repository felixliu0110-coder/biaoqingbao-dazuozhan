# 小怂行为状态机与伙伴贡献来源审查

> 日期：2026-12-05
> 状态：小怂已升级为 CharacterBody3D 物理移动首版；Godot 4.7.2 Stable CI Run 47465669813 completed/success，完整回归 1016 assertions passed，0 failed。当前是带碰撞的作者路径灰盒，不是 NavMesh 寻路或正式 NPC。

## 1. 本轮解决的问题

此前 RootBridgeController 的伙伴固定事实由公开 setter 直接注入，测试可以证明桥体组合规则，却无法证明小怂真的作出了自主行为。该入口已收紧：RootBridgeController 只接受通过 bind_companion_authority() 注册的唯一伙伴实例所报告的事实；遭遇控制器负责校验来源实例与当前 run。

新增 LittleTimidCompanion，状态：
- OBSERVING
- ALERTED
- SIGNALING
- APPROACHING_ANCHOR
- ANCHORING
- FIXED_ANCHOR_ACTIVE
- RECOVERING

## 2. 行为触发与固定事实

- begin_run 创建全新的临时行为上下文，并重置伙伴位置、路径进度、连接状态与固定计时。
- 当前 run 的有效 TETHER 快照才可触发小怂从观察转为警觉；旧 run 快照不被消费。
- 风压超过安全阈值时，小怂不会开始/继续靠近固定端；风窗恢复后才继续行动。
- 小怂按场景作者配置的 waypoint 顺序自主接近固定端。
- 到达固定端附近后进入 ANCHORING；持续满足有效牵念与安全风压达到 settle duration 后，才进入 FIXED_ANCHOR_ACTIVE 并发出伙伴事实。
- 玩家在固定完成前松开连接会让小怂进入 RECOVERING，不能产生固定事实。
- 固定完成后，小怂的固定事实独立持续；玩家松开连接只会清除玩家侧张力，不会伪造伙伴退避。风压仍由 RootBridge 单独决定通行是否稳定。
- run abort/finish/scene unload 撤销伙伴事实；新 run 从 OBSERVING 开始。

## 3. 权威边界

- LittleTimidCompanion：只拥有自己的行为状态、CharacterBody3D 速度与位置，不写玩家运动、桥体、存档。
- LittleTimidEncounterController：将 Tether 快照/风周期输入送给伙伴；只接受当前伙伴实例与当前 run 的伙伴事实，再转交桥体规则。
- RootBridgeController：只接受已绑定伙伴实例发出的事实，并与玩家牵念张力、风压组合；不接受任意调用方伪造伙伴贡献。
- Presentation：仍不能成为行为或固定事实的权威。

## 4. 明确未完成

- 当前使用 CharacterBody3D + CapsuleShape3D + move_and_slide()，按作者配置的 encounter-local waypoint 移动；不是 NavMesh 或动态寻路。已通过自动化物理帧验证观察坡台→低矮根枝→固定端侧台的连续地面通行。
- 尚无小怂骨骼动画、面向/视线、受惊躲藏与环境风提示表现。
- 尚无 DirectedRouteGate、桥面动态碰撞、真实藤蔓受力或正式关卡接线。
- 不扩展 ProgressSnapshot，不写经历或表情簿。
- 未进行 Android 真机行为/触控验收。

## 5. 自动化验收范围

本轮测试覆盖：场景实例化、伙伴服务接线、有效连接触发警觉、按序移动到固定端、固定沉降时间、桥体只接受注册伙伴事实、旧 run 输入拒绝、风周期与桥体状态联动、run abort 撤销贡献、重试重置伙伴状态。

自动化通过只证明状态机与服务因果链，不等于 NPC 物理移动或玩家体验通过。


## 6. CI 验证记录

- Workflow Run：47465091123（Godot 4.7.2 Stable，completed / success）。
- 小怂遭遇运行时：37/37。
- 小怂行为状态机：27/27。
- 完整回归：1016 assertions passed，0 failed。
- 无 GDScript SCRIPT ERROR / load error；唯一 warning 是仓库内嵌套 prototype/godot-gate0 工程被根工程扫描忽略。
- 该 CI 包含 NPC 碰撞移动的自动化物理帧验证与 DirectedRouteGate 几何原语测试，但不包含 Android 真机 NPC 操控、动画、NavMesh 寻路、完整路线状态机或触屏体验验收。
