# 首次遭遇灰盒规格 v0.1

> 状态：已组装；核心路线通过 Godot 4.7.2 headless 合成物理模拟。
> 场景：`scenes/first_encounter_graybox.tscn`
> 本文是当前实现契约，不代表最终关卡美术或 Android 实机验收。

## 1. 体验目标

玩家第一次进入游戏后，HUD 只给出轻提示“阿笑正在看着你，种子似乎也在听。”不直接列出完整解法；玩家通过观察和尝试理解：

1. 阿笑会注意玩家，并对玩家的表达作出反应；
2. 玩家可以用欢笑唤醒共振种子；
3. 种子落到蘑菇顶部后，形成可利用的弹跳机会；
4. 玩家必须自己走近、跳上蘑菇、利用弹跳并在空中调整方向；
5. 稳定抵达高台后才算完成。

核心不是“按按钮启动机关”，而是“表达改变世界，玩家利用世界变化完成挑战”。

## 2. 场景组成

- 玩家：正式 CharacterMotor、PlayerState、CameraController 与 PlayerInputBridge。
- 阿笑：普通交互目标；有自主待机起伏、观察玩家、欢笑反应、交谈和首次相遇记忆。
- 蘑菇：由菌柄与菌盖组成的静态碰撞体，菌盖顶部承接种子与玩家。
- 共振种子：表达目标，使用 Dormant / Launched / Settling / BounceReady / Cooldown / Returning 状态机。
- SeedLandingZone：只确认真实接地、速度/法线和稳定 tick 满足要求的有效落地。
- BounceSurface / ContactGate：只消费玩家进入后的新落地事实；一次接触只接受一个 ContactToken。BounceSurface 还必须确认玩家当前 floor collision 的 collider 就是 MushroomCap，不能仅凭区域、落地事件与法线判定。
- 高台 / CompletionZone：完成传感器略覆盖平台边缘以捕获边缘探测，但玩家中心必须处于顶面有效 footprint 内，当前 floor collision 必须来自 HighPlatform，且真实稳定接地才完成；完成后 HUD 显示“抵达高台！世界回应了你的欢笑。”
- Checkpoint / LevelFlow / SaveRepository：保存已确认里程碑；临时飞行/蓄力状态不写入存档。

## 3. 玩家输入

首关使用全局统一入口，不增加章节专用按钮：

- 左侧虚拟摇杆：移动。
- 右侧自由拖动：观察视角。
- 跳跃：玩家主动跳跃。
- 欢笑：释放当前表达。
- 情境交互：仅在阿笑成为有效普通交互焦点时显示，文案为“交谈”。

没有“种子按钮”“蘑菇按钮”或“弹跳按钮”。种子落地、弹跳面接触均由世界规则响应；玩家仍必须自己完成移动、跳跃和空中转向。

## 4. 阿笑行为边界

阿笑不是自动通关 NPC，也不是世界机关控制器：

- 阿笑注册在 InteractionSystem，不注册为共振种子的表达目标。
- 玩家释放欢笑时，阿笑只改变自己的动作/气泡表现；种子是否被激活仍由 TargetResolver 与 WorldInteraction 决定。
- 第一次交谈记录 `met_a_xiao` 里程碑。
- 新场景再次相遇时，阿笑会给出回访问候，而不是重新播放完全相同的初见台词。
- 玩家在阿笑附近完成三次不同的有效欢笑后，阿笑会形成“不要擅自把笑理解成开心”的持久记忆；之后重载场景仍会以先听后猜的方式回应。
- 第一次听见欢笑时，阿笑会把它理解为“玩家心情不错”；连续重复欢笑时回应逐步改变。
- 当前记忆只覆盖“见过阿笑”这一关系事实；尚未保存具体共同经历、误解反转结果或长程日程。

## 5. 核心路线与权威规则

```text
Checkpoint
  -> 玩家观察并接近场景
  -> 欢笑释放 pulse_token
  -> TargetResolver 解析共振种子
  -> WorldInteraction 幂等结算
  -> ResonanceSeed Launched
  -> 蘑菇顶部有效落地
  -> Seed BounceReady
  -> 玩家走近蘑菇并主动跳上菌盖
  -> ContactGate 观察新的 Motor landed_event_id
  -> BounceSurface 消费唯一 ContactToken
  -> CharacterMotor 接收竖直冲量
  -> 玩家空中转向并抵达高台顶面
  -> CompletionZone 连续确认稳定接地
  -> LevelFlow 写入 PlayerReachedHighPlatform
```

权责约束：

- CharacterMotor 是唯一玩家速度/位置/冲量结算权威。
- 表达系统只产生表达释放事实。
- TargetResolver 只为需要定向目标的表达服务。
- InteractionSystem 负责阿笑普通交谈，与表达效果结算分离。
- LevelFlow 只消费已发生事实，不根据按钮点击或动画事件判定完成。
- 高台侧壁、平台 footprint 外部接触不能完成关卡。

## 6. 失败与恢复

- 玩家跌出世界边界时自动调用 LevelFlow.respawn。
- 重生先通过 InputAdapter CancelAll 清理当前触点、跳跃、蓄力和交互。
- 然后恢复检查点与已确认里程碑，再重建临时对象。
- 若 `seed_landed_valid` 已确认，种子重建为 BounceReady；若未确认，则回到 Dormant。
- 种子飞行中、玩家跳跃中、弹跳冲量等临时状态不作为存档事实。
- SaveRepository 采用临时文件校验与备份轮换；损坏主档回退到最后有效备份，恢复后再次保存不会用损坏主档覆盖有效备份。

## 7. 自动化验证

当前首关场景测试覆盖：

- 场景资源与模块接线；
- 阿笑注册、普通交谈、首次相遇持久标记与回访问候；三次不同近距离欢笑形成持久学习事实；重复 pulse_token 不重复推进；完整场景重载后学习记忆仍然有效；
- 阿笑响应欢笑但不替代世界目标结算；
- 玩家欢笑后种子真实进入 Launched；
- 种子落到蘑菇并进入 BounceReady；
- 重生根据已确认里程碑重建种子；
- 越界自动重生；
- 高台侧壁/footprint 外部探测不完成；弹跳与通关分别拒绝错误的 floor collider；
- 玩家从检查点自行移动到蘑菇、主动跳上蘑菇、触发唯一弹跳冲量、空中转向并抵达高台；
- 只有高台稳定顶面接触才写入完成里程碑；场景重载后完成状态、种子恢复状态与 HUD 完成提示均从存档重建。

Godot 4.7.2 验证记录：
- 最近一次全绿基线：Run `47217765598`，commit `fc8518c093314bb8f327586ccee8fcca538c08fa`，166/166 passed；该结果早于本轮碰撞体身份校验与阿笑记忆实现。
- 本轮碰撞体校验 CI：Run `47236888221`，结果 failure。InputRouter 36/36、Player runtime 60/60 通过；Seed/bounce integration 在“top contact produces a CharacterMotor vertical impulse”处失败。
- 失败原因已定位：集成测试夹具未配置新增的 `valid_floor_body_path`，导致合法地面也被安全拒绝。已在 `tests/world/seed_bounce_integration_test.gd` 将测试地面绑定为权威支撑体。
- 随后的阿笑记忆、去重与完整场景重载测试，以及修正后的弹跳夹具，尚未获得新的 CI 结果。
- 当前首关场景测试包含 52 条断言；**52 是断言数量，不是已通过数量**。

CI 使用 `scripts/ci/run-godot-checked.sh`，除了检查进程退出码，还会把 Godot 自身输出的 `SCRIPT ERROR` / `ERROR` 视为失败，避免引擎在脚本解析失败时返回零退出码造成假绿。

### 阿笑手部可见性修正（2026-12-06）

- 根因：阿笑手掌与手臂虽然有 Mesh 节点，但其 Z 深度位于躯干后方；第三人称正面视角下会被身体遮挡，因此“节点存在”并不代表玩家能看见。
- 已将双臂挂点前移至 `z=-0.30`，手掌相对手臂再前移至 `z=-0.24`，让手掌越过躯干正面轮廓。
- 首关场景测试新增前向深度断言，避免未来只检查 Hand 节点存在却再次漏掉遮挡问题。
- 这是一项几何遮挡修正；仍需 Android 实机画面确认不同镜头角度下的最终可见效果。

## 8. 尚未验收

- PC 人工操作的移动手感、镜头灵敏度、跳跃/弹跳参数。
- 玩家真实触控时左摇杆、右侧视野和三个动作入口的屏幕布局。
- Android 真机多指仲裁、不同分辨率、帧率与发热。
- 正式 Android APK 导出、安装和运行。
- 正式美术、音效、动画，以及阿笑更多表达类型的误解/反转与更复杂共同经历记忆。

在这些项目完成前，只能称为“首关核心路线已通过自动化物理模拟”，不能称为“首关已通过真机可玩验收”。


## 10. 第一章方向地标（2026-12-06）

- 新增 `scenes/encounters/chapter01_wayfinding_marker_graybox.tscn`，在出生区域与东侧遭遇路线交会附近放置一座六部件的低模风向标式地标。
- 地标由底座、中央高脊、两根不对称侧脊、横向指示杆和顶部标记构成，使用与当前胶囊/方块灰盒一致的简单几何，不引入贴图或正式美术资源。
- 地标位于世界坐标 `(7.5, 0, 4.5)`，不占用中央跳跃教学区、出生点或遭遇内部活动空间。
- 地标只承担远距离方向辨识，不带碰撞、不触发玩法、不自动转镜头，也不替玩家选择路线。
- 专项测试 `tests/world/chapter01_wayfinding_landmark_test.gd` 检查组成几何、位置、视觉高度、无碰撞与关键空间避让；已加入 Runtime Validation workflow。
- 当前仍是灰盒导航地标，尚未进行真机视距、镜头遮挡与探索辨识度验收。

## 9. 第一章遭遇之间的实体路线（2026-12-06）

在既有遭遇位置保持不变的前提下，新增村落出口至回声树林南侧入口的灰盒踏石路线：

```text
ForestVillagePrematureResponse / VillageExit.Marker
  -> VillageToEchoPath / Stone01
  -> Stone02
  -> Stone03
  -> Stone04
  -> Stone05
  -> Stone06
  -> EchoForest 南侧观察路线
```

- 新场景：`scenes/encounters/village_to_echo_path_graybox.tscn`。
- 路线实例：`World/VillageToEchoPath`，不创建第二个玩家、相机或输入系统。
- 六块踏石均有独立 StaticBody3D、CollisionShape3D 和 MeshInstance3D；不是只有视觉装饰。
- 起点贴近村落现有出口 Marker，终点贴近回声树林既有南侧观察路线；没有移动村落、回声树林或玩家出生点。
- 专项测试：`tests/world/village_to_echo_path_test.gd`，验证场景集成、六块踏石的碰撞与可见几何、间距连续性、村落出口起点和回声树林终点。
- 这条路线目前属于平地灰盒连接，不代表最终地形、美术、关卡节奏或真机可玩性已验收。


### 出生点至森林村落入口

继续补齐出生点与第一处大型遭遇之间的连接：

```text
Player spawn (-2, 0.95, 4)
  -> SpawnToVillagePath / Stone01..Stone04
  -> ForestVillagePrematureResponse 西侧地面入口
```

- 新场景：`scenes/encounters/spawn_to_village_path_graybox.tscn`。
- 路线实例：`World/SpawnToVillagePath`。
- 四块踏石均有独立碰撞与灰盒可视几何；首块靠近出生点，末块与村落地面西侧边缘衔接。
- 未改变出生点、村落地形、营地入口或中央弹跳教学区。
- 专项测试：`tests/world/spawn_to_village_path_test.gd`，验证路线集成、碰撞、视觉几何、连续间距及村落地面衔接。
- 目前第一章已经有出生点至村落、村落至回声树林、出生点附近至吓人团营地的灰盒方向线索；尚未形成完整的最终关卡地形与全部支线闭环。


### 出生点至小怂峡谷入口

新增另一条从出生区域绕开中央高台东侧、接入小怂峡谷起始安全地面的灰盒路线：

```text
Player spawn
  -> SpawnToGorgePath / Stone01..Stone08
  -> LittleTimidRootGorge / Geometry / StartSafeGround
  -> DirectApproach
```

- 新场景：`scenes/encounters/spawn_to_gorge_path_graybox.tscn`。
- 路线实例：`World/SpawnToGorgePath`。
- 八块踏石都有独立碰撞与可见灰盒几何，路线绕开中央高台，不修改小怂峡谷内部桥梁、藤蔓锚点、伙伴行为或恢复机制。
- 踏石碰撞/可视厚度压低至 0.08m，并嵌近主地面，避免在出生点到蘑菇的首关教学移动线上形成突兀台阶或挡路碰撞。
- 主地面与峡谷起始安全地面在边界处有重叠，避免路线末端落入无地面缝隙。
- 专项测试：`tests/world/spawn_to_gorge_path_test.gd`，验证路线节点、碰撞、视觉、间距、峡谷入口地面衔接及中央高台避让。
- 这仍是探索方向的灰盒连接，不代表最终地形或移动手感已人工验收。

## 11. 同时移动与自由视角回归保护（2026-12-06）

- 新增 `tests/player/concurrent_move_camera_look_test.gd`，从完整首关场景接入 InputRouter、PlayerInputBridge、CharacterMotor 与 CameraController。
- 测试在持续移动输入期间并行提交独立 LOOK 输入，分别确认相机 yaw 确实变化、玩家水平移动仍持续、MOVE 向量未被 LOOK 清空或覆盖。
- 该测试加入 Runtime Validation workflow。它验证输入链路与运行时逻辑，不替代 Android 多指触控真机验收。


## 17. 村落至回声树林的连续地表引导（2026-12-06）

在已有六块路线踏石之间增加连续的低矮灰盒地表带：

- 由七段贴地 BoxMesh 组成，沿村落出口至回声树林南侧入口连续延伸。
- 深土色与踏石区分，但保持低对比，不使用发光线、箭头或任务 UI。
- 仅为视觉 Mesh，不增加碰撞体，不改变玩家物理、路线选择或遭遇触发范围。
- 踏石仍保留作为节奏和落脚参照；连续地表带负责表达“这是同一条自然通路”，减少六块孤立踏石看起来像断开的跳跃平台的误读。

专项测试检查七段地表带均存在且使用灰盒 Mesh。自动化验证不等于 Android 真机上的材质对比、远距离可见性和遮挡验收。


### 出生区域两条引导路线的低轮廓修正（2026-12-06）

- 出生点至森林村落、出生点至小怂峡谷的路线踏石都压低为 0.08m 厚，并将中心高度设为 0.04m，使其底面贴近主地面，不再形成明显凸起台阶。
- 这些踏石继续保留实体碰撞与可见灰盒几何，但定位是低轮廓方向参照，不是要求玩家逐块跳跃的障碍路线。
- 两条路线专项测试新增厚度与中心高度断言，防止后续修改重新形成突起障碍。
- 自动化几何断言不替代 Android 真机触控、镜头视角和实际行走验收。


- 村落至回声树林的六块过渡踏石也统一压低为 0.08m 厚、中心高度 0.04m；与出生点两条路线保持一致。专项测试覆盖每块踏石的碰撞厚度、可见网格厚度和中心高度，确保它们只是低轮廓引导，不会成为突起障碍。


## 12. 第一章区域地面连续性回归

- 回声树林地台由单纯可见网格改为可见网格与真实碰撞共用尺寸的 StaticBody3D 地面，尺寸为 12 × 0.08 × 16 米，顶面与主地面齐平。
- 第一章主场景测试现在检查主出生地面、森林村落、回声树林和吓人团营地的地面碰撞区域是否有足够的水平重叠，并检查四处地面顶面齐平，防止只靠视觉踏石掩盖真实地面断层。
- 增加真实 CharacterBody3D 走行回归：从村落地面向回声树林方向连续移动，逐物理帧确认玩家始终保持地面接触。
- 这些是场景几何与自动物理回归检查；不替代 Android 真机长距离探索、镜头视角和触控体验验收。
