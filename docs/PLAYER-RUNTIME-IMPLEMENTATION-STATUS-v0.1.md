# 正式玩家运行时实现状态 v0.1

> 更新日期：2026-12-03
> 工作分支：`reconstructed/prototype-4.1-r-phase7-k`
> 验证引擎：Godot 4.7.2 Stable
> 本文只记录已经进入仓库的实现与实际验证，不代表完整游戏切片完成。

## 1. 当前实现范围

已新增正式玩家运行时第一批模块：

| 文件 | 职责 | 状态 |
|---|---|---|
| `scripts/player/motor_snapshot.gd` | Motor 物理事实快照 | 已实现 |
| `scripts/player/character_motor.gd` | 唯一运动/速度/朝向写入权、跳跃、冲量、重置 | 已实现首版 |
| `scripts/player/camera_controller.gd` | 独立 yaw/pitch、跟随、水平观察基向量 | 已实现首版 |
| `scripts/player/player_state.gd` | 动作许可、相机相对移动转世界方向、跳跃生命周期 | 已实现首版 |
| `scripts/player/player_input_bridge.gd` | Router 到玩家模块的语义接线 | 已实现首版 |
| `scripts/player/expression_system.gd` | 表达 BEGIN/END/CANCEL 与 pulse_token | 已实现首版 |
| `scripts/player/interaction_system.gd` | 普通交互候选、视线/方向筛选、显式焦点与请求结算 | 已实现首版 |
| `scripts/characters/a_xiao_companion.gd` | 阿笑自主待机、观察旅者、回应欢笑、交谈与可持久化的表达理解记忆 | 已实现，待 CI 回归 |
| `scripts/ci/run-godot-checked.sh` | 检测 Godot 零退出码下隐藏的脚本/运行时错误 | 已接入 CI |
| `scripts/world/target_handle.gd` / `target_resolve_result.gd` | 短期目标句柄、解析结果与 generation 校验 | 已实现首版 |
| `scripts/world/target_resolver.gd` | 单 token 一次性目标解析、视线遮挡与稳定排序 | 已实现首版 |
| `scripts/world/world_interaction.gd` | PulseToken 幂等与世界效果唯一结算入口 | 已实现首版 |
| `scripts/world/seed_landing_zone.gd` | 种子有效落地区域与稳定接地验证 | 已实现首版 |
| `scripts/world/resonance_seed.gd` | Dormant/Launched/Settling/BounceReady/Cooldown/Returning FSM | 已实现首版 |
| `scripts/world/bounce_surface.gd` / `contact_gate.gd` | 顶部接触事实、ContactToken 去重与 Motor 冲量请求 | 已实现首版 |
| `scripts/world/expression_target_registration.gd` | 场景目标稳定 ID 注册与离树撤销 | 已实现首版 |
| `scripts/world/progress_snapshot.gd` | 版本化检查点与已确认里程碑快照 | 已实现首版 |
| `scripts/world/save_repository.gd` | 临时写入校验、备份轮换、损坏档回退 | 已实现并通过恢复测试 |
| `scripts/world/checkpoint.gd` | 稳定检查点 ID 与权威重生 Transform | 已实现首版 |
| `scripts/world/completion_zone.gd` | 高台顶面稳定接触完成判定 | 已实现首版 |
| `scripts/world/level_flow.gd` | 玩法事实消费、里程碑确认、重生重建 | 已实现首版 |
| `scripts/ui/interaction_hud_presenter.gd` | 普通交互焦点与情境按钮显隐/文案 | 已实现首版 |
| `scripts/ui/level_completion_presenter.gd` | 将权威通关事实转换为可见 HUD 反馈 | 已实现首版 |
| `scenes/player_runtime_lab.tscn` | 正式运行时灰盒节点接线场景 | 已建立 |
| `scenes/first_encounter_graybox.tscn` | 玩家、阿笑、蘑菇、共振种子、弹跳台、高台与统一触控 HUD | 已建立并通过完整路线模拟 |
| `project.godot` | 默认运行入口指向首关灰盒；Input Lab 保留为独立验证场景 | 已切换 |
| `docs/PC-FIRST-ENCOUNTER-PLAYTEST-GUIDE-v0.1.md` | PC 人工验收步骤与反馈重点 | 已编写，待实际操作 |

原 `InputLabPlayer` 继续保留为输入实验消费者，不提升为正式 Motor。

## 2. 已落实的关键约束

### 2.1 运动权威

- CharacterMotor 是唯一写入 CharacterBody3D.velocity、全局朝向和重生 Transform 的模块，并独占 move_and_slide。
- PlayerState 只处理动作许可与世界方向意图，不直接写物理属性。
- 移动方向由 CameraController 的水平 forward/right 计算，俯仰角不会混入地面移动。
- 角色只在有效移动方向下转向；CharacterMotor 在物理 tick 内完成平滑转向。
- CameraController 使用独立世界 yaw，玩家转向不会带动相机视角；单独 Look 不强迫玩家转身。
- motion_locked 仍运行 move_and_slide 并更新快照，不会因直接 return 而留下陈旧接地事实。
- reset_motion 清空速度、移动、跳跃和冲量队列，设置 Transform 并 force_update_transform；首个后续 tick 抑制伪造落地边沿。

### 2.2 跳跃与输入手势身份

InputIntent.sequence 是每条输入事件的单调序号，不是一次按压手势的固定 ID。一次触控的 BEGIN、END、CANCEL 会有不同 sequence。

因此，跳跃/表达生命周期匹配使用稳定 owner key：

`source + device_id + pointer_id`

sequence 仍用于请求去重、诊断和追踪。PlayerState 保存 Jump BEGIN 的原始 sequence；后续 CANCEL 通过 owner key 找回原请求，并取消尚未消费的跳跃请求。已经被 Motor 消费的跳跃不会被伪装成可撤销输入。

### 2.3 外部冲量

- 水平与竖直冲量分别限幅，不用 Vector3 总长度单一阈值误伤竖直弹跳。
- 拒绝 NaN/Inf。
- token 在排队阶段和消费后都去重，避免同一 token 在一个 physics tick 内重复排队。
- 已消费 token 使用有界缓存。
- 外部冲量由 Motor 统一消费，其他系统不能直接改玩家速度。

### 2.4 表达

- 首版只装备 `laugh`。
- BEGIN 建立当前表达手势；只有匹配同一 source/device/pointer 的有效 END 才发出 pulse_released。
- CANCEL、CancelAll、错误 owner、重复 END 都不会生成 pulse_token。
- pulse_token 由表达 ID、原始 BEGIN sequence 与单调 serial 构成。
- 表达系统只负责生成表达释放事实，不直接选择目标或修改世界；TargetResolver / WorldInteraction 已接手目标解析与唯一效果结算。
- InteractionSystem 注册普通交互目标，按范围、相机方向、视线遮挡、显式焦点、角度、优先级、距离与稳定实例 ID 选择目标。
- 一次交互请求会重新验证当前锁定目标；目标失效或拒绝时明确报错，不会把同一次请求静默转交给其他目标。
- TargetResolver 对每个 PulseToken 只解析一次；失败结果也缓存。解析顺序按能力兼容、无遮挡、角度、距离与稳定 ID；TargetHandle 使用 generation 防止旧句柄误指向重建对象。
- WorldInteraction 是唯一表达效果结算入口；先记录 token，再验证句柄与目标可接收状态，只有目标明确接受才发出 accepted_fact。
- ResonanceSeed 已实现 Dormant → Launched → Settling → BounceReady → Cooldown → Dormant；异常路径进入 Returning。有效落地要求落地区域内真实接地、法线与速度阈值持续满足。
- BounceSurface/ContactGate 只接受玩家在接触区域内发生的新落地事实；同一次连续接触只产生一个 ContactToken，Motor 接受外部冲量后种子才进入 Cooldown。MotorSnapshot 增加单调 landed_event_id，避免玩家早已站在弹跳面上时被自动弹起。
- 阿笑只接收表达释放并改变自己的待机/笑声反馈，不参与 TargetResolver 的世界效果结算，不替玩家激活种子或完成跳跃。普通交谈由 InteractionSystem 唯一入口触发。
- 首次与阿笑交谈会写入 `met_a_xiao`；三次不同的近距离欢笑会形成 `a_xiao_learned_not_to_assume` 共同经历里程碑。两项事实都通过现有 ProgressSnapshot 持久化；复杂关系数值、长程日程与自主寻路仍未实现。
- LevelFlow 在重生时先取消 InputAdapter 的所有活动触点，再恢复已确认里程碑、检查点与种子临时状态；玩家跌出世界边界会自动重生。

## 3. 自动化验证

GitHub Actions 验证记录：

- 最近一次全绿基线：Run `47217765598`，commit `fc8518c093314bb8f327586ccee8fcca538c08fa`，166/166 passed；早于本轮碰撞体身份校验和阿笑持久记忆改动。
- 本轮最近一次实际 CI：Run `47236888221`，结果 failure。
- 已通过：InputRouter 36/36、Player runtime 60/60。
- 失败点：Seed/bounce integration 的合法顶部接触未产生 CharacterMotor 冲量。原因是集成测试夹具没有绑定新增的有效支撑碰撞体；已修复夹具绑定，但修复后的代码尚未取得新 CI 结果。
- 阿笑记忆实现、pulse_token 去重、场景重载断言以及当前首关 52 条断言均等待下一次 CI 验证。


玩家运行时测试覆盖：
- 物理接地与 VerticalPhase；
- 水平移动积分；
- 跳跃请求消费、sequence 重放拒绝；
- motion lock 下快照持续更新；
- 独立竖直冲量限幅、水平冲量超限拒绝；
- 冲量 token 排队/消费幂等；
- reset_motion 清理速度、移动、跳跃和 Transform；
- falling_out_of_bounds 事实；
- 正式场景资源加载与模块接线；
- Bridge 将相机相对 MOVE 转成世界方向；
- Motor 独占角色朝向变化；
- Look sequence 路由与相机 yaw 独立；
- 表达 END 生成 token；
- Jump CANCEL 按稳定 pointer owner 匹配原 BEGIN；
- CancelAll 清理移动输入；
- 普通交互显式焦点、目标拒绝、超距/遮挡失效、后续独立目标请求；
- 同一次请求不会因原目标拒绝/失效而转移到另一个候选目标；
- PulseToken 一次性解析、失败缓存、目标 generation 失效；
- 表达释放后由 WorldInteraction 完成唯一结算；
- 种子有效落地、BounceReady、顶部新落地、ContactToken 去重、Motor 冲量、Cooldown 回家与 Returning 恢复；
- 首关灰盒场景资源、玩家/相机/HUD、阿笑注册与交谈、首次笑声误读、首次相遇里程碑、蘑菇落地、表达释放后种子真实进入 Launched；
- LevelFlow 消费种子激活/有效落地事实、重生后从里程碑重建 BounceReady 种子、越界自动重生、顶面有效区域完成判定与侧壁反例；
- 完成后 HUD 显示明确反馈；完整场景卸载/重载后，已完成里程碑、BounceReady 种子和完成提示均从存档恢复；
- 首关核心路线已在合成物理场景中连续模拟：玩家从检查点自行移动到蘑菇、跳上蘑菇、触发唯一弹跳冲量、空中转向并抵达高台；不是通过直接设置玩家终点位置伪造完成。
- 检查点 Transform、里程碑 JSON 往返、二次保存备份轮换、主档损坏后备份恢复，以及从备份恢复后再次保存仍保留最后有效备份；
- InputAdapter 同一 Control 注销后重新注册不会重复连接 tree_exiting 回调。

这些是 Godot headless 自动化与合成物理场景测试，不等于 PC 人工操作、Android 真机或最终 APK 验收。

## 4. 当前明确未完成

- 首关灰盒已接入统一触控 HUD（移动/视野/跳跃/欢笑/情境交互）；尚未完成真实手机屏幕尺寸与多指手感校准。
- InputAdapter 当前主要覆盖触控/鼠标路径；键盘与手柄适配器尚未完成。
- InteractionSystem 已实现首版并通过自动化验证；首关已接入阿笑作为唯一普通交互目标，尚未接入更多 NPC/道具。
- TargetResolver / WorldInteraction 已接入表达释放，并通过单目标解析、遮挡、幂等和目标状态验证。
- ResonanceSeed、SeedLandingZone、BounceSurface、ContactGate 已实现首版并接入首关灰盒；当前仍是基础几何与占位材质，不是正式美术。
- LevelFlow、检查点与 SaveRepository 已接入首关灰盒并通过 headless 自动化；尚未做 Android 设备掉电/系统清理场景下的真实持久化验证。
- 阿笑已接入灰盒：有自主待机/观察、笑声误读、三次有效欢笑后的认知变化、pulse_token 去重、共同经历持久化、交谈与重载后回访；尚未实现多表达误解/反转、复杂日程或自主寻路。
- PC 人工操作尚未由用户执行；已准备 `docs/PC-FIRST-ENCOUNTER-PLAYTEST-GUIDE-v0.1.md`。Android 正式 APK/真机多指验证尚未执行。

## 5. 下一阶段顺序

1. 实现 LevelFlow 与 Checkpoint：只消费已发生事实，完成条件为玩家有效抵达高台，侧壁碰撞不算完成。
2. 接入阿笑的最小反馈行为与普通交互目标，确保 NPC 不替玩家完成弹跳挑战。
3. 用 PC 手动操作校准移动、镜头、跳跃与弹跳参数，验证从表达唤醒种子到抵达高台的完整可玩闭环。
4. 做 Android 真机多指、屏幕适配与性能验证，再导出正式 APK。

## 6. 版本边界

本阶段是正式玩家运行时基础设施，不是可交付游戏版本。当前灰盒场景用于验证节点接线与核心权责，不能替代首个可玩闭环。所有后续模块必须继续遵守 Motor 唯一物理权威、表达与普通交互分离、输入手势 owner 稳定匹配这三条边界。


## 7. 2026-12-04 控制链路与真机问题收敛更新

本节为当前状态补充，优先于本文第 3、4、5 节中早期 CI 数字和“下一阶段顺序”描述。

### 7.1 已实现的触控控制

- 左侧移动采用动态摇杆：静止时隐藏；允许区域内首次按下时以该触点为摇杆中心；底盘在本次手势期间固定，摇杆帽随手指偏移；END/CANCEL 后隐藏并清零。
- MOVE 触点按起始位置获得归属，拖动期间不因跨区域改变为 LOOK；右侧 LOOK 独立归属；允许 MOVE 与 LOOK 多指并行。
- 跳跃、欢笑和情境交互保持独立按钮区域。
- 触控区域几何测试覆盖横屏逻辑视口；不代表真实设备 safe-area、手掌遮挡或触控手感已经验收。

### 7.2 已修复的相机与方向问题

- 玩家身体转向不再通过父子节点变换带动 CameraRig yaw；相机位置跟随与相机观察方向解耦。
- 相机只有收到 LOOK 输入才改变观察角度。
- PlayerState 的相机相对移动映射已修正：输入向量 y=+1（屏幕摇杆向上）映射到相机水平前向；y=-1 映射到相机水平后向。
- 不改变移动速度、加速度、跳跃、镜头灵敏度、表达脉冲或种子弹跳参数。

### 7.3 当前自动化验证

- 精确代码/测试验证提交：`3f07ca96fc52cd5b091ca52029e5479b652ec504`。
- Godot 4.7.2 Stable GitHub Actions Run：`47259910512`，completed / success。
- 全套自动化断言：**798/798**。
- 该 CI 包含项目导入、首关场景实例化、输入回归、横屏触控布局、玩家运行时、种子弹跳、首关集成、完成区物理边界、存档仓库和 LevelFlow 保存事务测试。

后续分支 HEAD `930c08c9529097808184322504d98694438ebafc` 只包含文档整理，不修改运行时代码或测试。

### 7.4 真机验收边界与待办

用户已在 iQOO 13 上确认动态摇杆显示/隐藏、相机隔离等其他控制行为正常；此前反馈摇杆上下方向相反。方向映射已修复并通过上述自动化测试，但**修复后的方向尚待用户在手机复测**。不得将 CI 结果描述为真机通过。

当前真机待验收只聚焦：
1. 摇杆向上是否让角色向相机前方移动，向下是否向后移动；
2. 斜向移动是否与摇杆方向一致；
3. 右侧镜头拖动仍可独立工作。

Android APK 导出/独立安装、safe-area、暂停恢复、帧率/温度和长时间稳定性仍属于 ENG-00 待验证项。
