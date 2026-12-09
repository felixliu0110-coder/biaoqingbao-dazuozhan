# 共振试验场独立实现差距审查（2026-12-09）

> 状态：实现审查与阶段验收；第 1–7 节保留实现前基线，第 8 节记录当前交付结果  
> 审查基线：`0ca751841c2255923582c364eb476f9b07d497d8`  
> 依据：`GAMEPLAY-FIRST-PROTOTYPE-CHARTER-v0.1.md`、`RESONANCE-PLAYGROUND-GRAYBOX-SPEC-v0.1.md`

## 1. 结论

审查基线 `0ca7518` 时，独立“共振试验场”尚未实现；本轮已在独立场景中完成首版交付。不能把首关灰盒中的种子路线或侧边踏台当作独立场景的替代验收。

当前项目默认主场景仍是 `scenes/first_encounter_graybox.tscn`；新入口 `scenes/resonance_playground.tscn` 独立存在，不替换默认主场景。`tests/world/resonance_playground_test.gd` 已覆盖新场景结构、出生接地、两条真实物理路线、共享完成区和重玩复位。

## 2. 已具备且应复用的能力

- `CharacterMotor`：玩家速度、跳跃、落地事实、外部冲量和重置的唯一写入者。
- `CameraController`：自由 yaw/pitch 与跟随分离；玩家输入优先，遭遇构图不得接管镜头朝向。
- `InputAdapter` / `InputRouter` / `TouchControls`：统一输入意图、多触点所有权与并行移动/镜头。
- `ExpressionSystem` → `WorldInteraction` → `TargetResolver`：欢笑释放、目标校验、幂等结算。
- `ResonanceSeed` / `SeedLandingZone` / `BounceSurface` / `ContactGate`：种子状态机、稳定落地确认和两阶段弹跳事务。
- `tests/player/concurrent_move_camera_look_test.gd`：验证移动持续期间右侧 LOOK 能旋转自由镜头，且不清空移动意图。
- `tests/world/seed_bounce_integration_test.gd`：验证种子有效落地、弹跳 reservation/commit、拒绝回滚和接触 token 防重放。

## 3. 独立场景实现边界（已落实）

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

## 4. 新增测试覆盖的行为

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

## 6. 执行顺序（首轮已完成）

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
| 独立共振试验场场景 | 已实现：`scenes/resonance_playground.tscn` |
| 独立场景两条路线端到端测试 | 已通过：56/56（含可见/物理地形一致性） |
| 首次玩家体验与重玩意愿 | 未验收 |
| ENG-00J | 未签核；ENG-01 不启动 |

## 8. 实现与自动化验收结果（2026-12-09）

### 已交付

- 独立场景：`scenes/resonance_playground.tscn`，包含起点岛、真实断层、种子、菌盖与支撑茎、目标高台、三段侧边踏台。
- 运行时：复用 `CharacterMotor`、`CameraController`、`InputAdapter`、`InputRouter`、`TouchControls`、`ExpressionSystem`、`WorldInteraction`、`TargetResolver`、种子和弹跳事务组件。
- 临时流程：`scripts/world/resonance_playground_flow.gd`。跌落恢复到出生点；完成时取消触控归属并暂停玩法输入；点击重玩后清除临时状态并恢复输入。没有章节存档依赖。
- 测试：`tests/world/resonance_playground_test.gd`，由 `.github/workflows/godot-input-validation.yml` 自动执行。

### 验收证据

| 检查 | 结果 |
|---|---|
| 独立场景结构、输入与章节依赖边界 | 通过 |
| 出生点真实物理接地 | 通过 |
| 普通路线四段连续跳跃及逐段目标碰撞体确认 | 通过 |
| 普通路线不激活种子，抵达共享完成区 | 通过 |
| 镜头对准种子后通过欢笑输入链路启动 | 通过 |
| 种子在指定菌盖上稳定落地并进入 BounceReady | 通过 |
| 玩家真实跳上菌盖，顶部接触提交一次弹跳冲量 | 通过 |
| 共振路线抵达同一个稳定顶部完成区 | 通过 |
| 完成、重玩、输入取消与复位 | 通过 |
| 独立试验场测试总数 | **54 passed / 0 failed** |
| Godot Runtime Validation | 成功 |
| Android Debug Build | 成功 |

- 实现提交：`ef44eaf2a19b8b316deac20341eefd776c66a1a0`
- Runtime Validation：[运行记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48214746587)
- Android Debug Build：[构建记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48214746651)

### 尚未验收

- Android 真机画面、触控舒适度、首玩可理解性、失败后是否知道如何调整、完成后是否愿意换路线重玩。
- 路线时间差、风险差和表达反馈的主观乐趣；自动化通过不代表玩法已证明好玩。
- ENG-00J 仍未签核，因此 ENG-01 不启动。

**结论：独立共振试验场的首轮可运行灰盒与两条物理路线已交付并通过自动化；玩家体验验收仍待真机进行。**


## 9. 首玩可读性复核（2026-12-09，第二轮）

在检查玩家出生视角与路线地形时发现一个会误导玩家的几何不一致：起点岛碰撞体为 12×1×10，但可见地面网格为 20×1×22。结果是玩家会看到地面延伸覆盖真实断层，视觉上像是可以直接走到目标高台，实际却会坠落。

本轮修正：
- 将起点岛可见网格缩至与碰撞体一致的 12×1×10；不改变碰撞体、路线坐标、玩家运动、相机或输入。
- 在独立场景测试中增加四项首玩可读性断言：可见网格与碰撞占地一致；可见起点边缘与目标高台之间保留可见断层；初始镜头视线已将种子置于欢笑表达的有效瞄准角内；首屏提示同时说明欢笑路线与右侧普通踏台路线。
- 独立场景测试结果：**58 passed / 0 failed**；新增四项首玩可读性断言均通过。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48216891754)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48216891739)。该工作流验证 Android Debug 导出，不代表已生成或交付 APK，也不代表真机画面验收。
- 真机画面、触控舒适度和首次玩家理解仍需实机确认。


## 10. 失败恢复反馈（2026-12-09，第三轮）

复核发现掉落恢复虽然正确重置了玩家与种子，但复用“重新开始”提示，未解释失败原因。本轮将掉落恢复与玩家主动重玩分开：

- 掉落越过恢复高度时，提示“这一步没踩稳，掉下去了。回到起点，再试一条路线吧。”，随后复位玩家、种子、完成状态和交互账本。
- 手动重玩仍使用中性“重新开始”提示，不把玩家主动重玩误标为失败。
- 新增五项运行时断言：掉落恢复前种子确实已被激活；掉落后玩家回到出生点；活动中的种子回到休眠态；状态提示解释掉落原因；主动重玩使用中性提示而非错误标记为失败。
- 最新独立试验场测试结果：**63 passed / 0 failed**。新增测试确认掉落前种子确实处于活动状态，恢复后回到休眠态，且主动重玩不会被错误标记为失败。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48218399274)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48218399194)。该工作流仅验证 Android Debug 导出，不代表真机验收或 APK 交付。
- 完成时 InputAdapter.set_input_enabled(false) 会调用其内部 cancel_all，清除所有触点归属；重玩时重新启用输入。


## 11. 完成反馈与重玩闭环复核（2026-12-09，第四轮）

复核发现此前两条路线的物理完成测试虽然通过，但未充分验证玩家实际收到的完成反馈；测试还曾直接调用完成回调来模拟成功，无法证明真实路线触发的 HUD 与重玩状态正确。本轮移除该模拟方式，改为检查两条物理路线自然触发的完成信号。

- 初始状态：重玩按钮保持隐藏，避免玩家误以为挑战已完成。
- 普通踏台路线真实抵达高台后：验证 HUD 显示“抵达高台 / 你让世界发生了变化”、重玩按钮出现、玩法输入被取消并禁用。
- 欢笑共振路线真实抵达同一高台后：执行相同的完成反馈与输入生命周期检查。
- 两条路线完成后，测试通过重玩按钮的 pressed 信号走已连接的正式处理函数，验证输入恢复、完成状态清除、按钮隐藏以及玩家回到出生点。
- 不再通过直接调用 `_on_player_completed()` 伪造成功。
- 独立共振试验场测试：**71 passed / 0 failed**。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48224576586)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48224576516)。仅为 Android Debug 导出验证，不代表真机视觉或触控体验验收。

**结论：两条真实物理路线均已验证完成提示、重玩按钮显示、输入锁定及重玩复位闭环；真机触控体验仍需实机验收。**


## 12. 两条路线的体验差异审查（2026-12-09，第五轮）

本轮不新增奖励、收集物或章节持久化，只审查两条路线是否提供不同的操作节奏与风险结构，并把关键几何约束固化为自动化回归。

### 路线结构对比

| 维度 | 欢笑共振路线 | 普通踏台路线 |
|---|---|---|
| 核心动词 | 相机瞄准 + 欢笑表达 + 观察种子稳定落地 + 跳上菌盖 + 接触弹跳 | 助跑 + 连续普通跳跃 + 稳定落在下一块踏台 |
| 跳跃节奏 | 起点到菌盖一次普通跳跃，之后一次强接触弹跳跨越 | 起点到踏台 1，再连续跨越踏台 2、踏台 3、目标高台，共四段普通跳跃 |
| 垂直要求 | 菌盖顶约 0.995m；目标平台顶 2.7m；弹跳冲量 13 | 前三段上升 0.7m，最后一段上升 0.6m；使用 CharacterMotor 默认跳跃参数 |
| 水平要求 | 菌盖到目标高台中心约 4.74m，依赖强弹跳后的空中转向 | 踏台间中心距离约 2.2m、2.69m、3.18m；每段都要重新找落点 |
| 主要风险 | 瞄准/表达是否命中、种子是否稳定落在菌盖、玩家能否踩中菌盖并把握弹跳后的方向 | 连续四次起跳与落点控制；后段横向/纵向间距更大，任何一次失误都可能掉落 |
| 玩家获得感 | “我理解了表情如何改变世界，并借助世界机制完成跨越” | “不依赖共振机制，靠基础移动与跳跃技巧也能抵达” |

### 审查判断

- 两条路线有真实差异，不是同一条路径换皮：一条是**机制理解与一次高能跨越**，另一条是**连续平台跳跃与稳定落点**。
- 共振路线不是简单捷径：它少一次连续跳跃链，但增加了表达瞄准、种子状态等待、窄菌盖落点和接触弹跳方向控制。
- 普通路线不是纯粹的“失败备用路”：它允许玩家暂时绕开表达机制，直接用基础移动能力解决空间问题；这对初次接触表达系统的玩家有价值。
- 两条路线在同一个完成区汇合，暂不设置路线专属奖励，避免把探索试验场变成刷奖励分支，也不引入无必要的持久化状态。
- 首屏提示已同时告知欢笑路线和右侧踏台路线，地形材质也将红色菌盖与右侧阶梯区分。是否足够醒目、哪条路线更有趣，仍需真机试玩验证，不能由几何测试代替。

### 本轮新增回归约束

- 校验普通路线前三段上升 0.7m、最后一段上升 0.6m，且共享跳跃参数具备足够的理论高度/水平包络。
- 校验共振路线的接触弹跳强于普通跳跃，理论垂直余量覆盖目标平台高度。
- 校验共振路线用更长的单次 powered crossing，换取更少的连续跳跃次数。
- 保留原有端到端真实物理路线测试；几何断言只作为设计约束，不替代 CharacterBody3D 的实际落地验证。

**当前判断：两条路线在操作动词、节奏和失败风险上已形成有意义的差异；下一轮应优先做视觉可读性/实机手感验收，而不是继续堆叠机制。**


### 几何复核补记

首次 CI 暴露了文档/测试假设过度统一的问题：目标高台顶面为 2.7m，Step03 顶面为 2.1m，因此最后一段实际升高 0.6m，而不是 0.7m。本轮将测试改为从真实碰撞体尺寸计算各平台顶面，并按场景实际设计分别断言前三段 0.7m、最后一段 0.6m。该修正保留真实物理路线测试，不改动任何地形或玩家参数。


### 第五轮自动化结果（补记）

- 独立共振试验场测试：**83 passed / 0 failed**。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48226462116)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48226462098)。
- 本轮没有修改场景几何、玩家跳跃参数、相机控制或输入逻辑；Android Debug Build 仅验证导出链路，没有生成或交付 APK。


## 13. 灰盒路线视觉可读性修整（2026-12-09，第六轮）

### 审查发现

- 共振路线已有高饱和红色蘑菇帽与金色种子，视觉焦点明确。
- 普通路线三块踏台的材质颜色与起点地面接近，连续路径的层次不够明确。
- 目标高台与普通平台的颜色接近，缺少远距离目的地标志。
- 目前没有正式森林美术，也没有可供本轮分析的真机截图；本轮只能做场景资源/结构层面的可读性修整，不能宣称已完成视觉验收。

### 本轮改动

- 在普通路线三块踏台各自右后角增加青绿色细柱与小型灯标，作为连续路径的视觉面包屑。
- 在两条路线共用的目标高台增加独立的暖金色高位标志，帮助玩家从起点辨认汇合目的地。
- 所有标志仅由 MeshInstance3D 构成，不增加 CollisionShape3D、StaticBody3D、Area3D，不改变可行走面积、跳跃距离或物理事件。
- 保留蘑菇红色、种子金色作为共振路线的识别线索；普通路线使用青绿色，目标使用暖金色，形成“机制路线 / 基础路线 / 共同目标”的三层视觉编码。
- 未改变玩家出生点、相机控制、镜头自由旋转、输入映射、移动速度、跳跃参数、物理碰撞与完成判定。

### 自动化约束

- 三块踏台必须各自拥有 Post 与 Beacon 两个可见 MeshInstance3D。
- 目标高台必须拥有独立 Post 与 Beacon。
- 标志节点仅包含视觉网格，不得带入碰撞或玩法节点。
- 原有两条路线端到端真实物理测试继续保留。

### 验收边界

本轮标志的尺寸/色彩属于灰盒可读性辅助，不代表最终美术。是否在 Android 屏幕尺寸、亮度和镜头旋转下清晰可辨，仍需真机视觉体验确认。


### 第六轮 CI 验证结果（补记）

- 本轮新增青绿色踏台灯标与暖金色共同目标标志后，完整 Godot Runtime Validation 成功。
- 独立共振试验场测试：**91 passed / 0 failed**（较第五轮 83 项增加 8 项视觉结构约束）。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48227633261)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48227633431)。
- 相关回归还覆盖第一章地标（31 passed）、首次遭遇场景（144 passed）、第一章遭遇整合（83 passed）、阿笑独立移动（75 passed）等，完整运行中各步骤均成功。
- 本轮只新增视觉网格，不改动任何碰撞、移动、跳跃、相机或输入行为；Android Debug Build 是导出链路验证，不代表真机画面/触控验收，也未生成或交付 APK。


## 14. 出生镜头与右侧路线的初始构图复核（2026-12-09，第七轮）

### 审查发现

- 独立试验场的初始相机 yaw 为 0°，镜头正对世界 -Z 方向；普通踏台路线位于玩家右侧。
- 第一块踏台的灯标相对出生镜头处于视野边缘，首屏虽然写明“右侧踏台”，但视觉提示与镜头构图不够一致。
- 目标高台的暖金标志位于更靠近正前方的位置，因此不能只凭目标标志可见就认为玩家能理解整条普通路线。

### 本轮调整

- 仅将独立试验场 CameraController 的初始 yaw 设为 -15°，让出生镜头轻微朝右侧普通路线偏转。
- 该值只是初始朝向；CameraController 仍保留完整 yaw/pitch 输入处理，没有锁定、自动回正或限制后续旋转。
- 种子仍须位于 WorldInteraction 的欢笑瞄准角内；测试继续验证这一约束。
- 新增断言：第一块踏台灯标与初始相机 forward 的夹角不超过 45°，避免后续地形/出生点调整让“右侧路线”重新落到视野边缘。
- 未改变玩家出生位置、路线几何、碰撞、移动/跳跃参数、输入映射或阿笑相关内容。

### 验收边界

本轮新增的是场景相机朝向与视锥几何约束，不是渲染截图验收。测试不能证明灯标在真实 Android 屏幕上的像素尺寸、亮度、遮挡感知或触控体验；这些仍需真机试玩或玩家提供的截图/录像确认。相机自由旋转仍是正式要求，不因首屏构图而锁定。
