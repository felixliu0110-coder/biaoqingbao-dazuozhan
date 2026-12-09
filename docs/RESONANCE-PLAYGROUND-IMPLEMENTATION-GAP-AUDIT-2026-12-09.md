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


## 15. 初始镜头视锥断言修正（2026-12-09，第八轮）

### 第七轮 CI 失败复盘

- 第七轮将初始 yaw 调整为 -15°，新增第一块踏台灯标 45°视锥断言。
- Runtime Validation 中独立共振试验场测试为 **91 passed / 1 failed**；唯一失败是第一块踏台灯标未进入 45°视锥。种子仍处于欢笑瞄准角内，真实两条路线及重玩流程均通过。
- Android Debug Build 成功，但不能抵消 Runtime Validation 失败；第七轮不作为通过验收。

### 修正方向

- 根据出生点、CameraController 跟随位置和第一块灯标的真实坐标复核，灯标位于玩家右前方较大水平偏角；-15°仍不足以满足 45°视锥。
- 将独立场景初始 yaw 从 -15°进一步调整为 -35°，同时保留种子瞄准角自动断言。
- 该改动只影响出生时初始朝向。CameraController 的玩家 LOOK 输入、yaw/pitch 范围及自由旋转逻辑均不变；不添加自动转向或镜头锁定。
- 如果两项视锥约束不能同时通过，应继续调整纯视觉标志位置/测试定义，而不是放宽种子瞄准规则或锁定相机。

### 验收状态

- 本节记录修正方案；CI 结果待本次提交运行后补记。
- 几何视锥测试不等于渲染遮挡/像素可见性验收；Android 真机画面与触控体验仍待实机确认。


## 16. 出生镜头 yaw 方向复核（2026-12-09，第九轮）

- 第八轮提交的 -35° 方向判断经坐标复核发现有误：在 Godot 的 yaw 约定下，负 yaw 会把镜头朝向左侧，远离位于玩家右前方的第一块踏台灯标。
- 将出生镜头 yaw 修正为 +35°。按出生点到种子与第一块灯标的水平向量估算，种子方向约 +20°、第一块灯标方向约 +79°；+35°使两者分别落在约 15°与44°的水平偏角内。
- 种子测试使用完整三维夹角并受 WorldInteraction 的 42°瞄准角限制；灯标测试使用 45°夹角约束。本次以 Runtime Validation 结果为最终判定，不以水平估算代替运行时测试。
- 仅修改独立试验场出生镜头初始 yaw；自由旋转、输入映射、玩家运动与物理路线不变。
- 当前 CI 待运行；本节记录方向修正及其几何依据。
- 视觉遮挡与 Android 真机触控仍未验收。



## 17. 第九轮 CI 结果与视锥问题复盘（2026-12-09）

### 自动化结果

- 第九轮提交：`b63e62c63790e0dc23ab733fe96d5abe99250719`。
- Godot Runtime Validation：**失败**。独立共振试验场测试为 **91 passed / 1 failed**；唯一失败为“第一块替代路线灯标处于初始相机视锥内”断言。
- 同一测试中，种子仍通过欢笑表达瞄准角断言；普通路线与共振路线的真实物理通关、完成反馈、重玩复位均通过。
- Android Debug Build：成功。该结果只证明 Android Debug 导出流程成功，不抵消 Runtime Validation 失败，也不代表真机画面验收。
- Runtime：[失败记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48233806655)。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48233806650)。

### 失败原因修正

第 16 节中的水平角估算不能作为运行时结论。实际测试使用 CameraController 的三维 forward 与节点 global_position 计算夹角；+35° 时种子约束通过，但第一块灯标仍未进入 45°视锥。由此确认不能继续依靠手算水平角推断通过。

### 下一轮处理原则

- 不再盲目调整 yaw，也不放宽种子 42°瞄准规则。
- 重新审查首屏引导：灯标是否必须在出生瞬间进入严格 45°视锥，还是可以通过更合理的纯视觉引导布局，让玩家自然发现右侧路线。
- 若移动灯标，只能改变 MeshInstance3D 视觉节点位置；不得移动踏台、碰撞体或改变跳跃几何/物理事件。
- 保留自由相机旋转，不增加锁定、自动回正或强制镜头引导。
- 修改后必须重新运行完整 Godot Runtime Validation 与 Android Debug Build；两者均成功才可记录为通过。

### 当前状态

第九轮不通过 Runtime 验收。当前开发分支仍停留在上述提交；`main` 未修改。没有生成或交付 APK。Android 真机画面、遮挡、像素可见性和触控体验仍未验收。


## 18. 普通路线入口近景引导（2026-12-09，第十轮，待 CI）

### 设计调整

第九轮证明远处 Step01 灯标不适合作为“出生镜头必须同时看见”的约束：种子瞄准角与远处踏台灯标的方向相隔较大，要求两者同时进入出生视锥会诱导无意义的镜头角度来回试错。

本轮改为两级寻路：
- 出生区域新增一个靠近玩家、位于起点岛上的青绿色纯视觉入口灯标，负责让玩家从首屏知道普通路线从哪一侧开始。
- 原有三块踏台灯标继续负责玩家进入路线后的逐段寻路，不再要求第一块远处灯标在出生瞬间进入 45°视锥。
- 种子仍须在出生视角的欢笑表达 42°有效瞄准角内。
- 新入口灯标只由两个 MeshInstance3D（Post、Beacon）构成；没有碰撞体、触发区或玩法脚本，不改变移动路线、跳跃距离、物理事件和可行走面积。
- CameraController 初始 yaw 保留 +35°，仅为场景出生构图；玩家仍可自由旋转镜头，无自动转向、回正或锁定。

### 自动化约束

- 新入口灯标必须存在于起点区域，且仅包含 Post 与 Beacon 两个视觉网格节点。
- 新入口灯标的 Beacon 必须进入初始相机 45°视锥。
- 种子原有 42°表达瞄准角断言保持不变。
- 三块踏台原有逐段灯标结构与真实物理路线测试保持不变。

### 验收状态

第十轮 CI 结果：Android Debug Build 成功；Godot Runtime Validation 失败，独立试验场为 **93 passed / 1 failed**。唯一失败是入口灯标 Beacon 未进入初始相机 45°视锥；种子 42°瞄准断言通过，两条真实物理路线、完成反馈与重玩闭环均通过。Runtime：[失败记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48235885218)；Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48235885061)。

失败说明入口灯标虽然靠近玩家，但仍位于镜头朝向的反侧；只按世界坐标“右侧”放置，并不能保证它出现在当前出生镜头的视锥内。Android Debug Build 成功不抵消 Runtime 失败。


## 19. 普通路线入口灯标位置校正（2026-12-09，第十一轮，待 CI）

- 第十轮唯一失败为入口 Beacon 的三维夹角超过 45°；种子瞄准角、普通路线、共振路线、完成与重玩均通过。
- 将入口灯标从 `Vector3(-0.8, 0.0, 2.8)` 移至 `Vector3(-3.5, 0.0, 2.8)`，使它位于出生镜头前方偏左、起点岛内，并更接近种子与初始相机共同可见的方向。
- 只调整纯视觉灯标位置；Post/Beacon 仍是两个 MeshInstance3D，不增加碰撞或玩法节点，不移动普通路线踏台，不改物理路线、跳跃参数、相机 yaw 或自由旋转。
- 种子 42°表达瞄准角和入口 Beacon 45°视锥断言均保持原值。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48236650995)。完整工作流 62 个步骤成功，独立共振试验场 **94 passed / 0 failed**。入口 Beacon 进入初始相机 45°视锥，种子原有 42°瞄准约束仍通过；两条真实物理路线、完成反馈与重玩闭环继续通过。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48236651034)，13/13 步骤成功。
- 本轮改动提交：`aa973c14c94327de18abe47d0a1e2ce59d395c31`。只调整纯视觉入口灯标位置，没有改动物理路线、碰撞、玩家移动/跳跃参数或相机自由旋转。
- 自动化视锥与结构测试不代表 Android 真机像素可见性、遮挡或触控体验验收；这些仍需真机试玩确认。


## 20. 入口灯标的屏幕侧向复核（2026-12-09，第十二轮，待 CI）

- 第十一轮的视锥断言已通过，但进一步按 CameraController 的屏幕右向量检查发现：入口灯标虽然可见，却落在屏幕左侧，与首屏文案“右侧踏台”不一致。视锥可见不等于方向提示正确。
- 将入口灯标移动到 `Vector3(-2.0, 0.0, 0.0)`：仍在起点岛碰撞占地内，位于出生点前方，并在初始镜头中处于屏幕右侧。
- 新增独立断言：入口 Beacon 既须处于初始相机 45°视锥内，也须满足其方向向量在 CameraController `get_flat_right()` 上的投影为正；种子 42°表达瞄准角不变。
- 不改相机 yaw/自由旋转、踏台坐标、碰撞体、玩家移动/跳跃参数或任何真实物理路线。灯标仍为纯视觉节点。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48237543056)。完整工作流 62/62 步骤成功；独立共振试验场 **95 passed / 0 failed**。日志明确确认入口 Beacon 同时处于出生相机 45°视锥内、且位于屏幕右侧；种子 42°表达瞄准角、两条真实物理路线、完成反馈与重玩继续通过。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48237543013)，13/13 步骤成功。
- 本轮实现提交：`fe81fb00236044a1e454c41e173092e988ec4a55`。只调整纯视觉入口灯标位置并增加屏幕侧向断言；不改相机自由旋转、物理路线、碰撞、移动/跳跃参数。
- 自动化不代表 Android 真机像素可见性、遮挡或触控体验验收；仍需真机试玩确认。


## 21. 真实触点归属的多点触控集成回归（2026-12-09，第十三轮，待 CI）

### 审查发现

- 现有 `concurrent_move_camera_look_test.gd` 直接向 InputRouter 注入 MOVE / LOOK 意图，证明了路由器和角色控制器能并行处理两类意图，但没有覆盖触点从屏幕区域命中、InputAdapter 捕获、再进入 InputRouter 的完整路径。
- InputAdapter 已有区域优先级与触点所有权机制；MOVE 触点开始后即使移动到其他区域，也应继续归原 MOVE 所有者；LOOK 触点则应独立归属右侧观察区域。
- 仅检查区域几何不能证明双指并行时两条触点链路仍保持各自动作，因此本轮增加场景级集成回归。

### 本轮新增

- 新增 `tests/player/touch_multitouch_integration_test.gd`，实例化真实的 `resonance_playground.tscn`，使用场景实际创建的 TouchControls、InputAdapter、InputRouter、CharacterMotor 与 CameraController。
- 通过 InputAdapter 的触点捕获入口分别创建左侧 MOVE 与右侧 LOOK 触点，再发送两条独立拖动事件；不直接伪造 InputIntent，也不直接调用相机旋转或角色移动接口。
- 验证两根触点分别被捕获为 MOVE / LOOK，拖动期间动作归属不串线；右侧拖动使自由相机旋转，左侧移动仍持续产生角色水平速度；两根触点释放后所有权正常清理。
- 将该集成测试加入 Godot Runtime Validation 工作流。
- 本轮只增加自动化测试与 CI 步骤，不修改运行时代码、场景几何、阿笑模型/动作、相机自由旋转逻辑或玩家移动参数。

### 验收边界

该测试使用 Godot 运行时的触控事件对象模拟两根独立触点，覆盖 InputAdapter 到角色/相机的真实代码链路，但仍不是 Android 真机手指输入测试；屏幕遮挡、系统手势冲突、不同设备触控采样率和实际操作手感仍需真机试玩。

### 第十三轮 CI 验证结果（补记）

- 新增多点触控集成测试：**9 passed / 0 failed**。日志确认左侧 MOVE、右侧 LOOK 分别捕获；相机旋转与角色移动并行生效；两根触点在整个手势期间保持各自动作归属，并正常释放。
- 首次运行失败原因已查明为 headless SceneTree 默认窗口仅 64×64，导致 HUD 区域被压缩重叠；本轮将测试根窗口固定为 1152×648 横屏尺寸。没有因此修改正式触控布局或运行时代码。
- Godot Runtime Validation：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48238706539)，完整工作流 **63/63 步骤成功**，无失败步骤；既有第一章、阿笑独立移动、共振试验场及存档回归均通过。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48238706590)，**13/13 步骤成功**。这是 Android Debug 导出链路验证，不代表真机输入/视觉验收；未向用户生成或交付 APK。
- 本轮最终测试提交：`2d45c68cb4550f519df6f27177971243c789efa8`。仅新增测试、CI 步骤及测试视口修正，没有改动游戏运行时、相机控制、移动参数、场景地形或阿笑。


## 22. 人工试玩验收入口（2026-12-09）

- 新增 `docs/RESONANCE-PLAYGROUND-MANUAL-PLAYTEST-2026-12-09.md`，给出独立场景 F6 启动方式、已核实的鼠标输入映射、首屏可读性、两条路线、失败恢复/重玩和双指并行验收步骤。
- 已核实：InputAdapter 当前处理 ScreenTouch/ScreenDrag 与鼠标左键/鼠标拖动；没有在项目设置中配置 WASD 键盘移动。因此试玩说明明确禁止用 WASD 判断移动是否失效。
- 桌面单鼠标无法验证并行双指；双指步骤明确要求多点触控设备。人工试玩尚未执行，文档只是可复现验收协议，不代表真机通过。
- 不改运行时代码、场景、默认主场景、阿笑模型/动作或导出设置；不生成 APK。



## 23. 横屏布局与安全区静态复核（2026-12-09）

### 已有覆盖（纠正测试边界）

- `tests/input/touch_controls_layout_test.gd` 已覆盖 8 种横屏视口：915×412、844×390、640×360、1280×720、800×600、1024×600、2340×1080、2560×1080。
- 该测试还模拟 viewport-local safe rect，验证 MOVE、LOOK、跳跃、表达和交互命中区域位于安全矩形内，且主要按钮触控尺寸不低于 64 logical pixels。
- 因此，不能笼统地说“触控布局只在 1152×648 测过”。1152×648 是本轮多点触控集成测试的固定视口；布局几何本身已有多宽高比测试。

### 本轮静态审查发现

- `TouchControls._layout_regions()` 在 Android 上读取 `DisplayServer.get_display_safe_area()`，转换到控件局部坐标后布局五类触控区域；其 safe-rect 覆盖有独立的模拟测试。
- HUD 的 `Status` Label 与 `Replay` Button 是 `TouchControls` 的兄弟节点，分别使用场景锚点布局，不会自动继承 TouchControls 的 safe rect。
- Status 当前纵向锚点为 viewport 高度的 4%–18%。在较矮横屏视口且顶部存在系统安全区 inset 时，其顶部可能落入安全区之外；现有触控布局测试不会发现这个问题，因为它没有检查 Status/Replay。
- Replay 顶部锚点为 20%，风险较低，但同样没有针对实际系统安全区做场景级验证。
- InputAdapter 对应用失焦、暂停、触点取消和 viewport resize 均有 cancel-all 路径；本轮未发现需要据此改动运行时输入代码的充分证据。

### 处理决定

- 暂不盲目移动 HUD 锚点或改写安全区坐标变换；在没有目标设备截图/实际 safe-area 数据时，固定百分比修补可能把问题从刘海设备转移到普通屏幕。
- 下一步应补充场景级 HUD safe-area 测试，或在真机上记录 Status/Replay 相对系统安全矩形的位置，再决定是否把 HUD 节点统一纳入安全区布局。
- 本节为静态代码审查记录，不代表 Android 真机遮挡/视觉验收；未修改运行时代码、场景、默认主场景或阿笑内容，也未生成 APK。



## 24. HUD 安全区布局实现与场景级回归（2026-12-09）

### 实现

- 新增 `scripts/ui/hud_safe_area_layout.gd`，独立管理共振试验场 HUD 的 Status 与 Replay 两个节点。
- Android 平台读取 DisplayServer safe area，并通过 viewport screen transform 转换为 viewport-local 矩形；非 Android 平台使用完整 viewport。
- 原有 HUD 相对排版比例保留，但改为相对安全矩形计算锚点；视口尺寸变化时重新应用。
- TouchControls 原有安全区布局与输入命中区域不变；HUD 文字和重玩按钮不再依赖屏幕顶部的固定绝对锚点。
- 新增 `tests/ui/resonance_playground_hud_safe_area_test.gd`，加载真实独立场景，覆盖 8 种横屏尺寸、4 组安全区 inset、无 inset 恢复，以及 Status/Replay 的视口边界。
- 测试加入 Godot Runtime Validation 工作流。

### 验收边界

- 这是场景级布局几何回归，不是 Android 真机渲染截图验收。
- DisplayServer 在真实设备返回的物理安全矩形、不同系统状态栏/刘海行为仍需真机确认。
- 不改玩法、物理、相机、触控区域、默认主场景或阿笑；不生成 APK。


## 25. HUD 安全区回归完成与人工验收边界（2026-12-09）

### 自动化结果

- 修复 Runtime Validation workflow 中 HUD safe-area 测试步骤的 YAML 换行后，最新运行 [Godot Runtime Validation](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48239981488) 已完成，**63/63 步骤成功，0 失败**。
- 新增的共振试验场 HUD safe-area 场景测试通过；原有横屏 TouchControls safe-area / layout 测试也通过。
- 真实场景的多点触控集成回归、玩家运行时物理、共振试验场双路线、完成/重玩、第一章路线与存档恢复等工作流步骤全部成功。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48239933002)。该结果仅证明 Android Debug 导出构建链路成功，不代表真机视觉、触控或系统安全区行为已经验收。

### HUD 安全区实现静态复核

- `HudSafeAreaLayout` 在 Android 平台读取 DisplayServer safe area，并使用 viewport screen transform 的逆变换将其转换为 viewport-local 矩形；视口变化时重新布局 Status 与 Replay。
- 场景级测试覆盖 8 种横屏尺寸、4 组模拟 inset、完整 viewport 恢复，并断言两个 HUD 控件均处于模拟安全矩形和 viewport 边界内。
- 代码路径和自动化测试未发现需要在本轮继续修改的确定性缺陷；但测试通过私有布局入口注入模拟 safe rect，没有在 CI 中真实调用 Android DisplayServer，也没有设备渲染截图。
- 真机仍需确认 DisplayServer 返回的物理安全矩形与 viewport screen transform 在目标设备上的实际坐标关系，特别是刘海、状态栏/导航栏、沉浸式横屏及不同屏幕缩放设置。

### 当前验收结论

- 自动化 Runtime Validation：通过。
- Android Debug Build：通过（仅构建验证）。
- Android 真机安全区、实际触控命中、双指手感、系统边缘手势冲突和视觉可读性：尚未人工验收。
- 人工验收步骤见 `docs/RESONANCE-PLAYGROUND-MANUAL-PLAYTEST-2026-12-09.md`。
- 未生成或交付 APK；未修改默认主场景、`main`、玩法物理、相机自由旋转或阿笑模型/动作。


## 26. Android 共振试验场真机试玩包（2026-12-09）

- Android 构建工作流新增 `actions/upload-artifact@v4`，产物保留 7 天，避免“构建成功但没有可下载 APK”的问题。
- 构建前只在 GitHub Actions 临时工作目录将 `project.godot` 的运行入口从第一章灰盒替换为 `res://scenes/resonance_playground.tscn`，并实际以 headless Godot 启动该场景；该替换不写回仓库、不修改默认主场景。
- Android Debug Build：[成功记录](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48241369382)，所有步骤成功，包括临时试验场入口启动、ARM64 Android 导出、APK ZIP 完整性检查和产物上传。
- 可下载产物：`android-arm64-resonance-playtest-apk`，GitHub Artifact ID `16254024084`，保留至 2026-12-16（以 GitHub 显示时间为准）。
- 包名：`com.felixliu.biaoqingbao.dev`；架构：Android ARM64；版本：`0.1.0-debug`；签名为本次 CI 临时生成的 Debug key。
- APK SHA-256：`8fb0a0c24f0dc8bfa1d7ef32226633bfda65b1754cf0f2a2da1020f22ca9667f`。
- 该包是共振试验场人工试玩构建，不是发布版；不能据此宣称真机 QA 通过。由于每次 CI 使用临时 Debug key，若设备上已有同包名但不同签名的旧版本，Android 可能拒绝覆盖安装，需要先卸载旧测试版（会清除其本地数据）。
- 未改默认主场景、未修改 `main`；此构建仅用于用户授权的手机测试。

## 27. 阿笑角色手部比例修正与用户真机互动反馈（2026-12-09）

### 用户实际试玩反馈

- 用户在 Android 真机上确认：进入共振试验场后出现一个可操控的阿笑玩家角色，可以移动并跳跃。
- 用户确认按下「欢笑」后黄色种子会弹起；再跳到蘑菇帽上会触发角色弹跳。
- 该反馈确认了真机上的「欢笑 → 种子启动 → 玩家跳上蘑菇帽 → 接触弹跳」核心互动链路。
- 本次用户反馈尚未覆盖：普通三块踏台完整路线、抵达最终高台、完成/重玩、双指同时移动与转镜头，以及真实设备所有安全区场景。

### 角色视觉修正

- 真机截图显示第一版阿笑的双手过大、向身体前方伸得过远，视觉上接近地面，与手臂末端连接感不足。
- 调整 scenes/characters/a_xiao_visual.tscn：手掌球半径从 0.28 缩为 0.18；手掌中心移动到手臂下端附近；手指与拇指同步缩小并收拢，避免手掌继续下垂到地面。
- 玩家移动、跳跃、输入、相机、表情系统与蘑菇弹跳物理均未修改。

### 回归与构建

- tests/world/resonance_playground_test.gd 新增几何断言：左右手与各自手臂中心的距离小于 0.2m、手掌高度高于 0.4m、手掌半径为 0.18m。
- Godot Runtime Validation：成功，64/64 步骤成功，0 失败；共振试验场专项测试成功。
- Android Debug Build：成功，ARM64 APK 已上传为 android-arm64-resonance-playtest-apk，Artifact ID 16255113460。
- 交付 APK SHA-256：a3c521aeb0f9d24af3add12f0dd1aa85692e7f9cb6b12ff01a2484b68dedff54。
- 自动化只能验证模型节点和几何位置，不能替代真机视觉验收；本次手掌比例修正仍需用户重新截图确认。

### Git 边界

- 开发分支提交：c6fceb15102ebb48f7676beb21484446d5650de7。
- main 保持 44f360a8e2e211970bf777a814374afc1805c7e2，未修改。
- 默认主场景未修改；Android 构建仅在 CI 临时工作区切换共振试验场入口。

## 28. 阿笑左右手镜像一致性修正（2026-12-09）

- 用户真机截图指出左右手外观不一致；复查发现上一轮仅完成了右手手指缩放，未按左右手镜像关系反转四指排列。
- 修正 RightArm/Hand 下 Finger01–Finger04 的 X 坐标，使其分别与左手对应手指形成镜像；拇指继续保持相反方向旋转。
- 自动化新增逐指镜像断言，覆盖 X 镜像、Y/Z 一致、缩放一致及 Z 旋转反向。
- 首次回归正确暴露了四指排列方向仍未镜像的问题（104 passed / 4 failed）；据此再次修正后，独立共振试验场专项测试通过。
- 最终 Godot Runtime Validation：64/64 步骤成功，0 失败。
- Android ARM64 Debug Build：成功；Artifact ID 16257196786；APK SHA-256：a4f1186adc0f68194fcd50dfad826ba60924bc2e5b533401f51067a9575cc60e。
- 实际手机视觉仍需用户安装后确认；自动化镜像几何断言不等于视觉验收。
- 修正提交：655af678a33ea82eb9742c50c915bbec01306f24。
- `main` 未修改；默认主场景和玩家控制/物理玩法未改动。


## 29. 普通踏台路线末段正向对齐（2026-12-09）

### 用户反馈与修正

- 用户真机试玩指出：第三、第四落脚平台仍呈对角关系，虽然扩大后更容易跳，但落脚衔接并未真正正向对齐。
- 本轮不再只扩大碰撞面，而是调整普通路线后两块踏台的中心位置：Step02 从 (4.0, 1.05, -0.2) 调整为 (2.2, 1.05, -0.2)；Step03 从 (2.2, 1.75, -2.2) 调整为 (0.0, 1.75, -2.2)。
- Step03 与 HighPlatform 的 X 中心偏差现在为 0，最后一段沿 Z 轴正向衔接；Step03 仍保留 2.8×0.7×2.8 的可见网格与碰撞尺寸，HighPlatform 尺寸不变。
- Step01、起点、目标高台、玩家跳跃参数、相机和输入均未修改；普通路线四段上升高度保持 0.7m、0.7m、0.7m、0.6m。

### 自动化证据

- 在原有两轴碰撞重叠断言之外，新增末段 X 中心偏差不超过 0.25m、前向间距不超过 2.5m 的设计约束。
- 独立共振试验场专项测试：**111 passed / 0 failed**；真实 CharacterBody3D 连续四段跳跃均离开源平台、落在目标碰撞体并稳定站立。
- Godot Runtime Validation：成功，64/64 步骤成功，0 失败。
- Android Debug Build 工作流自动完成导出验证；本轮不下载、不交付安装包，也不将构建结果当作真机验收。

### 尚未验收

- 用户尚未对本轮新几何进行真机试玩；摄像机透视下是否看起来真正正向、操作手感是否自然，仍以之后的真实设备反馈为准。
- 自动化验证证明路线在物理上可连续完成，不证明玩家主观上觉得平台排列直观或舒适。

- 场景几何提交：ec0c5adb557a511c7673a2fec2b6ebfabd0d6839。
- 专项测试提交：eda79e0c4d599e5a93ccd84976eedc95cf5aec0b。
- `main` 与默认主场景未修改。


## 30. Android 安装包构建改为显式触发（2026-12-09）

- 用户明确要求当前继续开发但暂不生成安装包。
- 将 `.github/workflows/android-debug-build.yml` 的触发方式从开发分支 push 自动执行改为仅保留 `workflow_dispatch`；需要用户明确提出真机安装/交付需求时，再手动触发 Android ARM64 Debug 导出。
- Godot Runtime Validation 仍按原配置在代码 push 时自动执行，不影响脚本解析、场景物理、交互与回归测试。
- 本次修改不删除既有构建配置、不改变默认主场景、不改 `main`；仅停止后续普通代码提交自动生成 APK/Artifact。
- CI 修改提交：d4662bdb2616285c493c4ad2c8aa9e4841c037c8。



## 31. 种子恢复时清理未完成的弹跳预留（2026-12-09）

### 缺陷与修正

- 复查 `ResonanceSeed.restore_bounce_ready()` 时发现：恢复流程重建 `BounceReady` 并清零飞行/落地计时，但没有清理旧的 `_reserved_contact_tokens`。
- 若恢复恰好发生在弹跳事务“已 reserve、尚未 commit/release”的窗口，旧 reservation 会跨越恢复边界，阻止同一接触令牌在新事务中重新申请；这会造成恢复后接触被误判为重复。
- 在 `restore_bounce_ready()` 开始重建状态时清空未完成的 reservation。已提交的 `_consumed_contact_tokens` 不清除，继续保证旧 ContactToken 永久幂等。
- 新增回归：先建立 BounceReady reservation，再模拟恢复；确认旧 reservation 被作废、相同 token 可重新 reserve，并能正常 release。
- 不修改玩家物理参数、种子轨迹、场景几何、输入和 Android 构建工作流。

### 自动化证据

- Godot Runtime Validation：[Run 48253129956](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/48253129956)，Godot 4.7.2 Stable，completed / success。
- 种子与弹跳集成测试：**488 passed / 0 failed**。
- 共振试验场专项测试：**111 passed / 0 failed**。
- 完整工作流所有步骤成功；包括首关场景、触屏输入、多指移动/镜头、种子弹跳、路线物理、完成区、存档和跨进程恢复回归。
- 本次只运行 Runtime Validation；没有触发 Android Debug Build，没有生成 APK。

### Git 边界

- 运行时代码提交：`03a27ba9565108f722a388e7501ae9d80b396813`。
- 回归测试提交：`60de33e573e1bebab6410d773893a2244f09df9c`（含测试断言顺序修正）。
- `main` 保持 `44f360a8e2e211970bf777a814374afc1805c7e2`，未修改。
- 当前仍未完成真机视觉/手感复验；自动化通过不替代玩家验收。
