# 正式玩家运行时接入前审计记录 v0.1

> 日期：2026-12-03
> 审计基线：6fac7c0ae961502346f240f36b9e2213b1f63b0d
> 范围：当前工作分支中已存在的 GDScript 输入层与 Input Lab；只读审计。
> 结论：输入层已具备可用的首轮验证基础，但正式玩家运行时模块尚未落地。

## 1. 当前仓库事实

当前分支可见 GDScript：
- scripts/input/input_intent.gd
- scripts/input/input_adapter.gd
- scripts/input/input_router.gd
- scripts/input/input_lab_player.gd
- scripts/input/input_lab_root.gd
- scripts/input/touch_controls.gd
- tests/input/input_router_test.gd

当前没有正式 CharacterMotor、PlayerState、CameraController、PlayerInputBridge、InteractionSystem、ExpressionSystem 的 GDScript 文件，也没有正式 GameRoot/Player 游戏场景。prototype/godot-gate0 下的旧 player_controller.gd 属于早期实验，不应直接提升为正式实现。

## 2. InputRouter 接口现状

已存在信号：
- move_intent_changed(direction: Vector2, sequence: int)
- look_delta_ready(delta: Vector2)
- jump_phase_received(intent: InputIntent)
- interact_requested(intent: InputIntent)
- expression_phase_received(intent: InputIntent)
- cancel_all_requested(reason: int)

发现的接入注意点：
1. Look 信号当前没有 sequence 参数，而接口契约建议 Look delta 保留 sequence。正式 CameraController 首版可先消费 delta；若需要诊断/排序，应在正式接入前将 Router 信号升级为 delta + sequence，并同步测试。
2. Move 是相机局部二维意图，不能直接交给 CharacterMotor 当作世界方向。必须由 PlayerState/Bridge 使用 CameraController 的水平 basis 转成世界 Vector3。
3. Jump Router 输出完整 InputIntent 生命周期；正式 PlayerState 必须处理 BEGIN/END/CANCEL，不可只监听一个 bool。
4. Expression Router 输出完整 InputIntent 生命周期；有效 END 才能释放，CANCEL 绝不能释放。
5. reset_router 会先处理队列中已存在的活动动作终止事件，再清理状态并发出 cancel_all_requested。消费者 cancel_input 必须幂等，且不得对同一表达重复生成结果。

## 3. InputLabPlayer 与正式运行时的差异

InputLabPlayer 当前同时承担移动积分、跳跃、重力、相机 yaw/pitch 和角色转向。这是为了验证输入链路的临时简化实现，不符合正式模块权责：
- 其 _physics_process 直接写 CharacterBody3D.velocity 并调用 move_and_slide；正式唯一权威应是 CharacterMotor。
- 它把相机 yaw 存在玩家脚本内；正式相机 yaw/pitch 应由 CameraController 管理。
- 它将 Look yaw 与角色 rotation 通过本地 pivot 组合；正式规则要求单独 Look 不强迫角色转身。
- 它将 Jump BEGIN 存为 bool 并在 physics tick 清除；正式跳跃需保留 sequence、许可、TTL 和取消语义。
- 它的 Expression 仅输出 UI 反馈，没有 token、resolver 或世界结算；不得当作正式表达系统。

结论：保留 InputLabPlayer 作为测试消费者，不迁移其运动/相机实现。

## 4. 下一轮实现顺序

1. 修订 Router Look 信号契约：增加 sequence 或明确记录为何不需要；同步 32 项测试。
2. 新增 MotorSnapshot（可用 RefCounted/Resource，首版建议轻量 RefCounted 数据对象）。
3. 新增 CharacterMotor，负责所有物理写入、运动积分、跳跃、外部冲量、边界事实与 reset_motion。
4. 新增 CameraController，管理 yaw/pitch、look delta、水平 basis 与跟随目标。
5. 新增 PlayerState，消费输入意图和 MotorSnapshot，发出 Motor 请求，不写物理属性。
6. 新增 PlayerInputBridge，负责信号连接和 CancelAll 分发。
7. 建立正式最小玩家物理测试场景，避免只用 headless 解析来推断物理行为。

## 5. 尚未验证

- 正式 CharacterMotor 物理行为：未实现、未验证。
- CameraController 与 PlayerState：未实现、未验证。
- Look sequence 诊断与多设备输入：待修订/验证。
- PC 键鼠操作：用户确认 Input Lab 可测试，但正式运行时尚未测试。
- Android 正式玩家 APK：未导出、未安装、未验证。
- 种子弹跳与 Motor 外部冲量集成：未实现、未验证。