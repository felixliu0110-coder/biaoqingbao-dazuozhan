# 共振试验场独立实现差距审查（2026-12-09）

> 状态：实现前审查 / 下一阶段执行依据  
> 审查基线：`0ca751841c2255923582c364eb476f9b07d497d8`  
> 依据：`GAMEPLAY-FIRST-PROTOTYPE-CHARTER-v0.1.md`、`RESONANCE-PLAYGROUND-GRAYBOX-SPEC-v0.1.md`

## 1. 结论

当前分支已具备可复用的玩家运动、镜头、多指输入、欢笑表达、种子飞行/落地、弹跳事务和真实物理路线验证能力；但**独立的“共振试验场”尚未实现**。不能把首关灰盒中的种子路线或新增侧边踏台，宣称为独立玩法试验场已交付。

当前主场景仍是 `scenes/first_encounter_graybox.tscn`。现有独立实验入口包括 `scenes/player_runtime_lab.tscn` 和 `scenes/little_timid_encounter_playground.tscn`，没有 `scenes/resonance_playground.tscn`。现有 `tests/world/seed_bounce_integration_test.gd` 验证种子/弹跳组件事务，`tests/world/first_encounter_alternate_route_test.gd` 验证首关替代路线；两者都不能替代新场景的完整玩法集成验收。

## 2. 已具备且应复用的能力

- `CharacterMotor`：玩家速度、跳跃、落地事实、外部冲量和重置的唯一写入者。
- `CameraController`：自由 yaw/pitch 与跟随分离；玩家输入优先，遭遇构图不得接管镜头朝向。
- `InputAdapter` / `InputRouter` / `TouchControls`：统一输入意图、多触点所有权与并行移动/镜头。
- `ExpressionSystem` → `WorldInteraction` → `TargetResolver`：欢笑释放、目标校验、幂等结算。
- `ResonanceSeed` / `SeedLandingZone` / `BounceSurface` / `ContactGate`：种子状态机、稳定落地确认和两阶段弹跳事务。
- `tests/player/concurrent_move_camera_look_test.gd`：验证移动持续期间右侧 LOOK 能旋转自由镜头，且不清空移动意图。
- `tests/world/seed_bounce_integration_test.gd`：验证种子有效落地、弹跳 reservation/commit、拒绝回滚和接触 token 防重放。

## 3. 必须补齐的独立场景边界

新增 `scenes/resonance_playground.tscn`，不要复制整个首关场景，也不要把第一章遭遇、伙伴、存档、表情簿或章节流程带入。

场景最小节点职责：

1. `World/StartPlatform`：起点和失败恢复支撑面。
2. `World/ResonanceSeed` + `World/SeedLandingZone`：固定轨迹的共振种子；玩家以镜头对准并欢笑，不获得未设计的弹道控制。
3. `World/MushroomCap` + `World/BounceSurface` + `ContactGate`：有效顶部接触才提交弹跳冲量。
4. `World/Gap`：主跨越区，区分起点侧与目标侧。
5. `World/HighPlatform` + `CompletionZone`：仅稳定顶部落地才完成。
6. `World/AlternateRoute/Step01..03`：侧边普通跳跃路线；比主路线更长，但允许较宽容的移动端跳跃。
7. `Player` 与 `InputSystem`：从 `player_runtime_lab.tscn` 复用节点职责和统一输入管线；不得另造第二套玩家运动或相机输入逻辑。
8. `PlaygroundFlow`：只负责临时挑战状态、失败回到起点、完成后允许重玩；不接入章节存档系统。

场景可独立运行和由测试直接实例化，但不应取代当前项目默认主场景，亦不应改动第一章正式流程。

## 4. 新增测试必须覆盖的行为

新增 `tests/world/resonance_playground_test.gd`，至少验证：

- PackedScene 可独立加载，所有关键路径绑定有效。
- 场景不包含 AXiao、LittleTimid、Chapter01EncounterHost、LevelFlow/SaveRepository 等章节依赖。
- 玩家出生后通过真实物理接地，不靠测试 teleport 到路线中段。
- 欢笑只能通过真实目标解析命中种子；错目标/遮挡/超距不启动种子。
- 种子只有在指定支撑体上稳定落地后进入 BounceReady。
- 玩家必须真实跳上菌盖；ContactGate 确认顶部接触后才触发一次弹跳。
- 主路线由真实 CharacterMotor 物理完成并稳定落在 HighPlatform。
- 替代路线从场景出生点出发，真实行走、助跑和连续跳跃完成，不激活种子。
- 两条路线最终都由同一个 CompletionZone 完成；侧壁擦碰、飞越或落到错误支撑体均不算完成。
- 完成后可重玩；旧 pulse/contact token 不得造成第二次虚假成功。
- 失败恢复清空移动、跳跃和临时种子状态，且不伪造 landed 事件。
- 移动与镜头同时操作的回归测试仍通过。

## 5. 不允许的实现捷径

- 不把已有首关场景裁剪后改名为“独立试验场”。
- 不在测试中直接设置玩家到 Step/HighPlatform 附近来证明路线可达。
- 不用数学跳跃包络代替真实 CharacterBody3D 路线测试。
- 不用动画、触发区重叠或距离阈值代替有效顶部物理接触。
- 不给玩家新增种子拖拽瞄准、蓄力或轨迹预测 UI。
- 不改 CharacterMotor 的运动唯一写入权，不锁定 CameraController。
- 不把自动化通过描述成玩法好玩或 Android 真机体验通过。

## 6. 执行顺序

1. 从 `player_runtime_lab.tscn` 复制必要的玩家/输入/相机节点结构，创建最小独立场景。
2. 加入种子主路线、目标高台、侧边踏台和最小 PlaygroundFlow。
3. 添加场景结构测试与真实物理两路线测试。
4. 接入 Godot Runtime Validation 工作流。
5. Runtime 全量通过后再看 Android Debug Build；不自动生成或交付 APK。
6. 由玩家真机体验验证首次可理解性、路线差异和重玩意愿。自动化和构建不能代替此验收。

## 7. 当前验收状态

| 项目 | 状态 |
|---|---|
| 玩家运动与镜头基础 | 已有自动化证据 |
| 移动与镜头并行 | 已有自动化证据 |
| 种子/弹跳组件事务 | 已有自动化证据 |
| 首关灰盒主路线与替代路线 | 已有物理自动化证据 |
| 独立共振试验场场景 | 未实现 |
| 独立场景两条路线端到端测试 | 未实现 |
| 首次玩家体验与重玩意愿 | 未验收 |
| ENG-00J | 未签核；ENG-01 不启动 |

**本审查只收敛下一步工程边界，不代表独立试验场已实现。**
