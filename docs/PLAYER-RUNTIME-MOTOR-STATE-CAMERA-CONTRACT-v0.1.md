# 正式玩家运动、状态与相机接入契约 v0.1

> 日期：2026-12-03
> 状态：设计基线；待实现与 Godot 4.7.2 解析/运行验证。
> 分支：reconstructed/prototype-4.1-r-phase7-k
> 上位依据：UNIFIED-PLAYER-CONTROL-AND-INPUT-ARCHITECTURE-v0.1.md、INPUT-ADAPTER-ROUTER-CONTRACT-v0.1.md。
> 重要边界：InputLabPlayer 是输入验证专用临时控制器，不得复制为正式玩家控制器。

## 0. 决策摘要

- InputAdapter：设备输入捕获、触点 owner 与生命周期。
- InputRouter：语义输入分发与离散事件排队。
- PlayerInputBridge：连接 Router 与正式玩家模块，不拥有玩法状态，不写物理状态。
- PlayerState：动作许可、动作阶段、输入请求有效期与取消；不写位置/速度。
- CharacterMotor：玩家位置、速度、接地、运动积分、跳跃与外部冲量的唯一权威写入者。
- CameraController：相机 yaw/pitch、跟随、碰撞与观察输入；不写玩家位置/速度，不因单独转镜头而强迫角色转身。
- InteractionSystem：普通交互目标选择与交互请求；不与表达世界效果结算混用。
- ExpressionSystem：表达输入生命周期、许可、蓄力/释放/取消；仅在有效 END 后创建效果 token。
- TargetResolver / WorldInteraction：只用于需要定向目标的表达效果解析与结算。

禁止任何 HUD、场景、NPC、种子脚本绕过上述边界直接写玩家运动状态。

## 1. 正式节点建议

```text
GameRoot
├── World
├── Player (CharacterBody3D)
│   ├── CharacterMotor
│   ├── PlayerState
│   ├── CameraRig (Node3D top_level=true；仅保留树归属，不继承 Player 旋转/缩放)
│   │   └── CameraController
│   │       └── SpringArm3D / Camera3D
│   └── VisualRoot
├── InputSystem (InputAdapter / InputRouter)
├── PlayerInputBridge
└── HUD
```

节点树仅为推荐组织方式。CharacterMotor 可挂在 Player 本体或持有明确 body 引用，但唯一写入权不变；不得由 PlayerState 与 Motor 各自实现移动积分。

## 2. PlayerInputBridge 契约

职责：订阅 InputRouter 语义信号，将输入分发给正确消费者；处理节点未就绪、释放与场景切换；不保存第二份权威运动状态，不决定落地，不直接调用种子。

建议接口：bind_router、bind_player_state、bind_camera、bind_interaction、bind_expression、cancel_all。

- Move -> PlayerState.submit_move_intent(direction, sequence)。
- Look -> CameraController.add_look_delta(delta, sequence)。
- Jump BEGIN -> PlayerState.request_jump(sequence)；END/CANCEL -> PlayerState.end_or_cancel_jump(sequence, cancelled)。
- Interact BEGIN -> InteractionSystem.request_interaction(sequence)。
- Expression BEGIN/END/CANCEL -> ExpressionSystem 对应生命周期接口。
- CancelAll -> 所有消费者 cancel_input(reason)，Motor 清除移动与缓存跳跃，Camera 清除残余 look delta。

桥接层不得把 Jump END 当作二段跳，也不得把 Expression CANCEL 转成释放。

## 3. PlayerState 契约

PlayerState 是动作许可与意图协调器，不是物理控制器。

输入接口：submit_move_intent(Vector2, sequence)、request_jump(sequence)、end_or_cancel_jump(sequence, cancelled)、consume_motor_snapshot(snapshot)、cancel_input(reason)。

输出请求：motor_move_requested(Vector3)、motor_jump_requested(sequence)、motor_stop_requested()。

规则：
1. PlayerState 根据动作状态与 MotorSnapshot 判断跳跃许可；不能调用 move_and_slide、写 velocity 或 global_position。
2. 地面移动世界方向由 CameraController 提供的水平 basis 计算；方向归一化并限制长度。
3. 无有效 Move 时向 Motor 发送 ZERO；不能依赖旧方向自动停止。
4. 有有效移动方向时角色平滑转向；无移动时保留朝向。单独 Look 不触发角色转身。
5. Jump 是离散请求，保留 sequence 与过期策略；取消/失焦时清除未消费请求。
6. 落地只消费 MotorSnapshot 的 grounded/landed_event，不由动画确认。
7. 重生由 LevelFlow/Checkpoint 发起，Motor.reset_motion 是物理重置唯一入口。

## 4. CharacterMotor 契约

CharacterMotor 是唯一运动权威。

MotorSnapshot 至少包含 grounded、vertical_phase（GROUNDED/RISING/FALLING）、landed_event（本 tick 边沿）、falling_out_of_bounds、velocity_snapshot、floor_normal、motion_locked、physics_tick。

请求接口：set_move_direction(Vector3)、request_jump(sequence)、request_external_impulse(Vector3, source_token)、stop_horizontal_motion()、set_motion_locked(bool)、reset_motion(Transform3D)、get_snapshot()。

只有 CharacterMotor 内部可以写 CharacterBody3D.velocity、global_position、global_transform 或调用 move_and_slide。外部系统只能发请求。

建议每个 physics tick 顺序：
1. 读取有效移动请求。
2. 消费有效跳跃请求（PlayerState 已授权，Motor 仍做最后物理安全检查）。
3. 消费外部冲量；重生/硬锁优先，首版外部冲量优先于普通跳跃。
4. 应用重力与水平运动。
5. 调用 move_and_slide。
6. 从 is_on_floor、velocity、floor_normal 与边界判定生成本 tick MotorSnapshot。
7. 发出 landed/left_ground/motion_updated 等事实信号。

motion_locked 时不得直接 return 而令碰撞事实陈旧；锁定状态仍须有明确物理同步策略。

reset_motion(destination) 必须清空 velocity、移动请求、跳跃/冲量队列与缓存输入；设置 Transform；调用 force_update_transform；清理 previous_grounded/landed_event 边沿缓存；重新计算物理事实，不能沿用旧帧 is_on_floor；发出 reset 完成事实。

外部冲量不得用 Vector3 总长度的单一阈值误伤竖直弹跳；按来源/轴向/配置验证，拒绝 NaN/Inf。

## 5. CameraController 契约

接口：add_look_delta(Vector2, sequence)、get_flat_basis()、get_flat_forward()、get_flat_right()、cancel_input(reason)、set_follow_target(Node3D)。

规则：
1. Look 使用相邻采样增量，不使用累计屏幕坐标。
2. yaw/pitch 由 CameraController 持有，pitch 必须 clamp。
3. 移动方向使用水平投影后的 forward/right，不将 pitch 混入地面移动。
4. 相机旋转不写 Player 位置/速度。
5. 单独转镜头不强迫角色转向；角色仅在有效移动或明确动作规则下转向。
6. CameraRig 必须与 Player 的朝向变换解耦：可保留为 Player 子节点以便生命周期管理，但必须启用 Node3D.top_level；CameraController 通过 follow_target 的全局位置跟随玩家，yaw/pitch 使用独立世界朝向。玩家移动时 CharacterMotor 可以转动 Player，不能连带转动镜头。
6. CameraRig 必须与 Player 的朝向变换解耦：可保留为 Player 子节点以便生命周期管理，但必须启用 Node3D.top_level；CameraController 通过 follow_target 的全局位置跟随玩家，yaw/pitch 使用独立世界朝向。玩家移动时 CharacterMotor 可以转动 Player，不能连带转动镜头。
6. 首版不加入惯性甩镜头；Look END/CANCEL 清除残余 delta。
7. 镜头碰撞与遮挡恢复不得改变玩家物理位置。

## 6. Jump 生命周期

Router 收到 BEGIN 后分配 sequence；PlayerState 检查状态、MotorSnapshot、动作锁和请求 TTL；许可后向 Motor 发一次请求；Motor 在 physics tick 消费一次。END 不自动追加跳跃。CANCEL/CancelAll 清除尚未消费请求。落地只由 Motor 物理检测确认。

## 7. Expression 生命周期

BEGIN 检查当前装备表达与动作许可，必要时开始蓄力；END 仅在仍有效且许可时释放并生成唯一 pulse_token；CANCEL 终止蓄力/表现，不创建 token、不调用 Resolver、不改变世界。Token 幂等并关联输入 sequence。首切片只实现欢笑，其他表达仅保留扩展接口，不创建空壳技能。

## 8. Interaction 与 Expression 分离

InteractionSystem 处理对话、拾取、调查、开启、帮助等普通交互，负责候选、锁定、有效性复核与反馈。ExpressionSystem 处理主动表达及其世界效果；需要定向目标时调用 TargetResolver，再由 WorldInteraction 结算。同一次 Interact 目标失效必须拒绝，不得转移目标。InteractionSystem 不可直接调用种子 activate。

## 9. CancelAll 不变量

- 幂等；取消期间阻止新的 BEGIN。
- Expression 未释放动作以 CANCEL 结束，绝不合成 END。
- Interaction 清除 pending 请求与锁定目标；已进入不可取消流程由自身状态机管理。
- PlayerState 清除 Move、Jump pending 与动作阶段。
- Motor 清除待处理移动/跳跃输入；已发生的外部物理冲量按来源规则处理，不把取消输入误当作撤销物理事实。
- CameraController 清除 look delta。
- 重复 CancelAll 不产生重复释放、token 或异常状态。

## 10. 与 Input Lab 的关系

InputLabPlayer 仅用于验证 InputAdapter/InputRouter/触控 HUD，不是正式玩家控制器，不是 CharacterMotor 替代。它的参数、移动积分、相机转向和信号连接不得未经审计复制。正式接入后，Input Lab 可保留为纯输入测试，或改为实例化正式模块。

## 11. 实现与验证门槛

A. 审计旧脚本与现有节点结构，记录可复用/重写部分。
B. 实现 MotorSnapshot 与 CharacterMotor；执行脚本解析和物理最小场景测试。
C. 实现 CameraController 与 PlayerState；验证 Look 不带动角色转身，Move 使用相机水平 basis。
D. 实现 PlayerInputBridge；覆盖 Move/Look/Jump/CancelAll。
E. 接入 ExpressionSystem BEGIN/END/CANCEL，验证取消绝不释放。
F. 接入种子与 BounceSurface，验证唯一冲量权威、顶部接触和 token 幂等。
G. Android 真机测试并记录性能/触控结果。

每阶段分别报告设计完成、代码提交、Godot 解析、headless 场景/自动化测试、PC 手动运行、Android APK 导出安装与真机测试。未执行项目必须标记未验证；CI 逻辑测试不能替代真机体验结论。