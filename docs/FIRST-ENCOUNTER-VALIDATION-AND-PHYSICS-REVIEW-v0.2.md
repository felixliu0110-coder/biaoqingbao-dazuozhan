# 首关自动化验证与物理边界审查续记 v0.2

> 日期：2026-12-04
> 分支：`reconstructed/prototype-4.1-r-phase7-k`
> 验证提交：`adf9941a57a3d6a9b906e7ea3c45ab0a0ef8083b`
> 本文是对旧审查记录的续记；旧文档中“等待 CI”的状态以本文记录为准。

## 1. 最新自动化验证

GitHub Actions Run `47238490644` 已完成：
- workflow 状态：`completed`
- conclusion：`success`
- head SHA：`adf9941a57a3d6a9b906e7ea3c45ab0a0ef8083b`
- job：`Parse and test player runtime`，成功
- 分支远端 HEAD 与本次验证 SHA 一致。

因此，碰撞体身份保护、修复后的弹跳测试 fixture、阿笑表达记忆相关代码在这次 Godot 4.7.2 CI 中已通过。不能再把 Run `47236888221` 的旧失败描述成当前未验证状态。

本次记录不推导未经确认的断言总数，也不把 CI 模拟等同于人工或真机验收。

## 2. 用户设备版本更正

用户已明确确认：当前 iQOO 13 手机安装并使用的是 **Godot 4.7.2 Stable**，不是旧记录中的 4.8 RC1。

后续手机测试准备以 Godot 4.7.2 Stable 为版本基准。此前关于手机仍是 4.8 RC1、4.7.2 覆盖安装受阻的旧记录不再适用于当前设备状态。

## 3. 静态代码复核

复核文件：
- `scripts/world/bounce_surface.gd`
- `scripts/world/contact_gate.gd`
- `scripts/world/completion_zone.gd`
- `scripts/player/character_motor.gd`
- `scripts/world/resonance_seed.gd`
- `scripts/world/level_flow.gd`
- `scripts/world/checkpoint.gd`
- `tests/world/seed_bounce_integration_test.gd`
- `tests/world/first_encounter_scene_test.gd`

确认的机制：
1. BounceSurface 验证新 landed_event_id、Motor grounded、有效 floor collider 身份、接触法线、玩家位于表面上方、向上速度阈值及种子 BounceReady 状态。
2. ContactGate 为一次连续区域接触生成 ContactToken，并在离开后清除该次接触记录。
3. CharacterMotor 是玩家外部冲量唯一结算入口，冲量按 token 去重。
4. CompletionZone 要求 HighPlatform 身份、顶面 footprint、接地、法线、中心高度、速度阈值和连续稳定 tick。
5. LevelFlow 只根据已确认里程碑恢复种子和完成状态；重生先清理输入，再重置 Motor 和重建临时对象。

## 4. 下一轮测试缺口

当前测试已覆盖核心路线、错误/正确 collider identity、侧壁/footprint 外部不完成、越界恢复、种子返回与 token 去重。但以下物理反例尚未被独立、明确地覆盖，不能因主路线 CI 通过而视为完成：

### P1：弹跳接触边界
- 从 ContactGate 侧面进入后，没有新落地事件，不得弹跳。
- 在 Gate 范围内落到非 MushroomCap 的水平支撑体，不得弹跳。
- 沿 MushroomCap 边缘滑落，侧面接触不得弹跳。
- 离开 Gate 再次进入，必须创建新的接触生命周期；旧 token 不得重放。

### P1：高台稳定判定
- 在 footprint 内的错误支撑体上站立，不得完成。
- 顶面接地但仍高速滑动，稳定 tick 必须清零。
- 接地不足 required_stable_ticks 后离开，不得完成。
- 仅平台边缘擦碰、玩家中心越出 footprint，不得完成。

### P1：恢复与连续重生
- 连续两次越界，均恢复到同一权威检查点。
- 重生时有活动移动/跳跃/表达输入，必须清理，不得残留。
- 已确认与未确认的种子里程碑分别恢复到 BounceReady / Dormant。
- 重生后的首次接地不能伪造新的 landed_event_id，不能触发旧接触 token。

## 5. 验收状态边界

- Godot 4.7.2 CI：本续记所列 SHA 的自动化 workflow 已通过。
- PC 人工操作：未验收。
- Android Editor 内完整首关操作：未验收。
- Android 独立 APK：本续记不声称已对当前首关构建完成验收。
- 触控手感、镜头灵敏度、真实帧率、发热与长时间稳定性：待用户真机反馈。

## 6. 执行原则

下一轮优先为上述物理边界补独立自动化测试，不调运动/跳跃/弹跳参数。新增代码必须继续通过 Godot 4.7.2 CI。准备好可供手机操作的版本后，再通知用户执行真机验收；不得要求用户重复已经完成的基础设备检查。
