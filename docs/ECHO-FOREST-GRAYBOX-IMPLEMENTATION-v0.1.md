# 回声树林灰盒实施阶段 0.1

> 日期：2026-12-06  
> 状态：真实事件、固定节奏、延迟回声、三处空间观察点、“错误树洞”对照实验，以及可通行的根门机关已接入第一章灰盒。完整章节衔接、怀疑能力反馈和正式美术仍待推进。

## 本阶段目的

先让玩家亲眼看到一条稳定、可重复的因果差异：

**真实枝条立即回应欢笑脉冲；远处枝条稍后重复相同动作，但它不是第二次真实受力。**

这不是通用玩家动作录制系统，也不是 AI 模仿。只实现一条作者设计的回声事件，验证时间错位是否能被玩家观察到。

## 当前实现

- 场景：`scenes/encounters/echo_forest_graybox.tscn`
- 控制器：`scripts/world/echo_forest_encounter.gd`
- 测试：`tests/world/echo_forest_encounter_test.gd`
- 已集成到：`scenes/first_encounter_graybox.tscn`，位于起始区域东南侧；回声树林地台现在具有与可见网格同尺寸的真实碰撞地面，厚度 0.08 米、顶面与主地面齐平，和主地面重叠衔接，不再只是一个没有碰撞的视觉标记；不扩大原有主地面或改变小怂遭遇边界
- 触发条件：玩家位于遭遇 9 米范围内，释放已装备的欢笑脉冲。
- 真实反馈：近处枝条立即摆动。
- 回声反馈：延迟 0.85 秒后，远处枝条与第三组叶片重复相同摆动。
- 无风叶庭：异常叶片以固定节奏持续摆动，不依赖玩家触发；真实叶片只在玩家释放有效欢笑脉冲后立即响应；回声叶片再延迟重复该动作。
- 玩家离开后，已排定的回声仍会完成，不会因为离开触发范围而被取消。
- 新增两个灰盒观察点：第一处要求玩家走到位置并把镜头对准固定节奏叶片，持续观察后才记录；第二处要求玩家在此前已观察固定节奏后，亲自站到回声观察点并把镜头对准回声叶片，见证延迟重放。
- 两个观察点之间新增四块灰盒踏石，形成清楚的步行路线；遭遇地面完整容纳观察台与路线，并由真实碰撞地面承托，避免玩家走出视觉地台后落空。
- 调查记录只在玩家实际到达对应位置、镜头对准对应对象并满足时序条件时产生，不弹出答案、不自动标记目标；观察判断读取现有 CameraController 朝向，不接管镜头、不锁定视角。控制器提供两个线索状态供后续遭遇逻辑与测试使用。
- 新增“错误树洞”灰盒：第一次有效欢笑事件确定它记住的方向；后续玩家即使从相反位置再次释放欢笑，树洞仍在延迟后重复第一次的朝向动作。玩家通过改变站位、重复触发并比较方向，能亲自发现它复述的是旧回应，而不是理解当前事件。
- 新增第三处树洞观察位置。玩家从相反侧触发第二次欢笑后，必须留在观察范围内并将自由镜头对准树洞，在其重复旧方向的动画期间持续观察，才会揭穿错误回应。只触发而不观察不会自动解谜。
- 揭穿后，实体根门摆开并禁用其 StaticBody 碰撞，真正打开前进通道；没有观察到错误回应时，门保持关闭。该门只响应本遭遇的第三条局部线索，不依赖怀疑能力，不提前解锁后续能力。
- 错误树洞不改变物理对象、不生成伤害或失败惩罚；它只提供可重复验证的错误回应。重复触发仍沿用局部遭遇控制器，不引入通用记忆系统。
- 事件来源：复用现有 `ExpressionSystem.pulse_released`，不绕开输入和表达系统。
- 重复触发：新脉冲会替换尚未播放的回声，不叠加无上限动画。
- 区域外与非欢笑表达不会触发这条实验。

## 本阶段刻意不做

- 不录制玩家任意动作；
- 不把回声做成真实物理碰撞或可推动物体；
- 不引入全局事件总线、通用 AI 或黑板；
- 不实现怀疑能力的扫描 UI；
- 不把倒影、叶片、空枝和树洞一次性塞进来；
- 不新增任务清单或强制路线。

## 下一步

1. 将两处观察点连成自然可探索的路线，并用地形遮挡强化不同视角下的因果差异；
2. 让第二处观察点进一步揭示回声枝并未受到第二次真实受力；
3. 在第一章怀疑能力正式解锁后，再接入局部观察反馈，不提前开放能力；
4. 将第三处观察点和根门机关扩展成完整的探索节奏，补足绕行、失败恢复与可读的灰盒地标；
5. 再将这段探索连接到通往吓人团营地的出口，并安排第一章能力解锁顺序。

## 验收边界

自动化测试证明事件连接、触发范围、延迟、观察点停留、镜头朝向检查、线索顺序、观察路线几何、树洞旧方向复述、未观察时门不打开，以及观察成功后实体门碰撞关闭并旋转让路。它不能证明玩家在手机屏幕上能轻易看懂差异。可读性仍需通过真机观察和玩家行为测试。

## Southern entrance and far-side exit gate

The root gate is positioned on the northern/far side of the echo forest (`z = 7.6`) rather than across the southern entrance. This preserves the intended traversal order: enter from the village-side southern approach, investigate the real event and delayed replay, observe the hollow repeating its stale direction, then pass through the opened far-side gate. The gate remains a physical barrier until the observation condition is satisfied.

## Chapter continuity: A-Xiao remembers what the player discovered

- The moment the player watches the hollow repeat its first direction despite a new event, `LevelFlow` records `observed_stale_echo` in the existing durable progress snapshot.
- When the player later returns to A-Xiao and releases a laugh nearby, A-Xiao refers to the discovery: seeing an action is not enough; the player must notice whether the actor understood what is happening now.
- This is a consequence of the player's actual observation, not a new ability, quest marker, dialogue tree, or automatic camera action. The existing laugh interpretation milestone remains separate and unchanged.
- Runtime coverage verifies that the observation unlock condition is recorded. Android visual readability and the later in-world return conversation still require device playtesting.


### 回声树林可选发现：静息时刻的回声种（2026-12-07）

- 新增一处可选灰盒收藏物“静息回声种”，位于回声树林西北侧的双壳荚中；它不是主出口机关，不影响根门解谜和离开路线。
- 玩家必须先分别观察无事件自摆的叶片节奏、以及真实事件稍后被重复的延迟回声，再走到两处观察点之间的综合观察石。
- 玩家需要在假节奏摆动到转折点、短暂停顿时释放欢笑，才能打开双壳荚；在错误位置或叶片摆动期间释放，不会获得收藏物。
- 获得后写入 found_quiet_echo_seed 持久里程碑，场景重载时双壳荚会保持打开。
- 该奖励将观察转化为一次主动应用，而不是自动完成观察任务；无提示箭头、无自动镜头、无新表达能力。
- 自动化测试覆盖错误位置、错误节拍、正确节拍、壳体动画与持久进度；实际节拍可读性和玩家是否能自然推断，仍需人工游玩验收。
- 玩家之后回到阿笑身边释放欢笑，阿笑会根据已保存的收藏事实给出一次专属回应；该回应也写入现有进度快照，避免每次靠近都重复打断主要章节对话。


## 发现反馈（2026-12-07）

- 第一章 HUD 新增独立的轻量发现提示，不覆盖主要遭遇指引。
- 首次获得“静息回声种”时显示短暂的“发现记录”提示，说明玩家等到了它自己的节奏；重复触发会刷新同一提示，不堆叠多个面板。
- 读取旧存档时不重播历史发现提示；只有本次运行中新确认的里程碑会触发。
- 当前只呈现这一项可选收藏，不宣称完整表情簿 UI 已完成。Android 字号、安全区和实际停留时长仍待真机验收。


## 静息回声种的发现与拾取分离（2026-12-07）

- 在综合观察石附近、假节奏叶片停顿时释放欢笑，只会揭开双壳并显露内核，记录 `revealed_quiet_echo_seed`；不会直接把收藏记为已获得。
- 玩家需要实际走近露出的金色内核（1.25 米范围）才会记录 `found_quiet_echo_seed`，并触发发现提示及阿笑后续回应。
- 离开场景再返回时，已揭开的种子会保持打开；若此前只揭开未拾取，玩家仍可回来靠近完成收集。
- 自动化测试覆盖“揭示不等于拾取”、靠近拾取和场景恢复；仍需Android真机验证距离体感与画面可读性。
