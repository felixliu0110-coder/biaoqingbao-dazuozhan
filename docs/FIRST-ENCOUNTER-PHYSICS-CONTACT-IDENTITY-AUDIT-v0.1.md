# 首关物理接触身份审查 v0.1

> 审查基线：`reconstructed/prototype-4.1-r-phase7-k`
> 基线提交：`944e06991dadd85f03086e9646898859ddded72d`
> 审查类型：只读代码审查；本文件不代表已修改运行时代码或新增测试已通过。

## 1. 审查结论

首关具备真实物理接地、法线、速度阈值、稳定 tick 与接触 token 去重。静态审查发现的“未验证支撑碰撞体身份”问题，现已在工作分支实现代码修复：弹跳仅接受 MushroomCap 的有效支撑碰撞，高台完成仅接受 HighPlatform 的有效支撑碰撞。

**修复代码已经提交，但仍等待最新代码的 Godot 4.7.2 CI 验证。** 本轮 CI 曾发现集成测试夹具没有配置有效支撑体，导致合法地面被拒绝；测试夹具已补上该引用，不能把旧失败运行当成修复后的通过结果。

## 2. 发现的问题

### P1：弹跳接触缺少地面碰撞体身份校验 <已在代码中修复，待 CI 验证>

涉及：
- `scripts/world/contact_gate.gd`
- `scripts/world/bounce_surface.gd`
- `scripts/player/character_motor.gd`

当前 `ContactGate` 在玩家进入区域时记录 `landed_event_id` 基线；之后 `BounceSurface.try_contact()` 检查：
- Motor 已 grounded；
- 落地事件 ID 比进入区域时更新；
- 玩家当前仍在地面；
- floor normal 与弹跳面法线接近；
- 玩家中心位于弹跳面上方；
- 玩家向上速度未超过阈值；
- 种子处于 BounceReady 且 token 未消费。

缺口：没有验证这次落地的 floor collider 是否为蘑菇菌盖。

风险场景：未来在 ContactGate 覆盖范围内增加另一个水平碰撞面，玩家从区域内落到该碰撞面，只要高度/法线条件也满足，就可能被误判为踩中蘑菇顶部。

建议修复：
1. 在 `BounceSurface` 增加明确的有效支撑碰撞体引用（例如场景中的 `MushroomCap` StaticBody3D）。
2. 在判定时读取玩家当前 floor collision，并验证其 collider 与指定支撑体一致。
3. 缺少有效支撑体引用时应拒绝弹跳，而不是退化为仅检查法线。
4. 保留现有 landed_event_id、ContactToken、种子状态与 Motor 冲量幂等规则。

### P1：高台完成判定缺少平台碰撞体身份校验 <已在代码中修复，待 CI 验证>

涉及：
- `scripts/world/completion_zone.gd`
- `scenes/first_encounter_graybox.tscn`

当前 `CompletionZone` 检查玩家中心是否处于顶面 footprint、接地、floor normal、中心高度、水平/垂直速度及稳定 tick。

缺口：没有验证当前 floor collider 是否为 `HighPlatform`。

风险场景：未来在 CompletionZone footprint 内增加其他高于阈值的水平支撑面，玩家站在该表面也可能满足当前几何条件，从而错误完成关卡。

建议修复：
1. 为 CompletionZone 配置唯一有效平台碰撞体引用（当前应为 `World/HighPlatform`）。
2. 判定时验证玩家 floor collision 的 collider 与指定平台一致。
3. 继续保留 footprint、中心高度、速度、法线与稳定 tick 检查；碰撞体身份校验是附加条件，不替代这些条件。

## 3. 建议新增的反例测试

### 弹跳
- 玩家在 ContactGate 内从侧面进入后，没有发生新落地事件：不得弹跳。
- 玩家在 ContactGate 内落到非蘑菇菌盖的水平碰撞体：不得弹跳。
- 玩家确实落到 MushroomCap 顶面：只接受一次弹跳。
- 同一 ContactToken 重复提交：不得重复冲量。
- 玩家从蘑菇边缘滑落，侧面接触不能触发弹跳。

### 通关
- 玩家站在 HighPlatform 顶面且满足稳定条件：完成。
- 玩家站在 footprint 内的其他水平支撑体：不得完成。
- 玩家只接触 HighPlatform 侧壁：不得完成。
- 玩家中心在 footprint 外、身体边缘擦到平台：不得完成。
- 玩家落地后持续滑动、速度超过阈值：稳定计数应清零。
- 玩家短暂接地不足稳定 tick 后离开：不得完成。

## 4. 当前实施状态

1. 已实现弹跳与通关的 floor-collider identity guard。
2. 首关场景测试已增加正确表面/错误表面的身份断言。
3. Seed/bounce integration fixture 已绑定自己的权威支撑体，修复了新增 guard 后测试夹具漏配引用的问题。
4. 最近一次 CI Run `47236888221` 在修复 fixture 前失败；修复后的最新代码尚未取得新 CI 结果。
5. 下一轮继续补斜坡、边缘滑落和连续重生反例；不提前调整运动数值，参数必须等 PC 人工操作后再调。

## 5. 验收边界

本次最初审查是静态代码审查。当前工作分支已实施 collider identity guard，但新增运行时代码、阿笑记忆和修复后的 fixture 尚未获得全量 CI 通过证明。

下一次运行时代码变更必须在 Godot 4.7.2 CI 中通过，并在报告中区分：
- 自动化物理模拟；
- PC 人工操作；
- Android 真机操作。
