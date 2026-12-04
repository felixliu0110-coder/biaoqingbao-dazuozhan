# 核心原型验收基线 v0.1

> 日期：2026-12-03
> 状态：跨文档验收基线与实施门槛；不是实现、构建或玩家测试结果。
> 适用：第一章首个 3D 可玩切片。
> 优先级：本文件统一验收口径；玩法权责以 `ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md` 的 P0 契约为最高依据。

## 1. 本文件解决什么

现有核心原型、物理规格、工程审计分别描述了同一条闭环，但存在状态命名和事实边界漂移。例如旧核心原型使用 `Airborne / Landed / Resetting`，旧物理规格使用 `Resonating / Airborne / Landed`，工程审计已冻结更精确的种子权威状态。

本文件不推翻原有设计，而是给开发、测试和验收提供唯一对照表。若旧文档与本文件及工程 P0 契约冲突，以工程 P0 契约和本文件为准；旧文档后续按需修订，不得继续复制旧状态链。

## 2. 权威状态与术语对照

### 2.1 共振种子：唯一权威状态链

`Dormant → Launched → Settling → BounceReady → Cooldown → Dormant`

异常/失败路径：`Launched / Settling → Returning → Dormant`。

| 权威状态 | 含义 | 可接受行为 | 禁止误读 |
|---|---|---|---|
| Dormant | 种子在窝点等待激活 | 接受一个有效 Activate(token) | 不代表玩家已解锁欢笑 |
| Launched | 已接受一次激活，开始受控运动 | 受限、可复现地飞向设计落区 | 不拆成另一个权威 Airborne 状态 |
| Settling | 已进入落地区，正在确认速度/姿态/接触 | 等待有效落地条件 | 尚不能作为弹跳面 |
| BounceReady | 落地确认完成，顶部碰撞区可用 | 接受一次有效顶部接触 | 不等同于刚触碰落地区 |
| Cooldown | 成功使用后短暂冷却 | 忽略重复接触/激活 | 不接受重复冲量 |
| Returning | 无效落点、超时或离开安全范围，回窝 | 沿安全路径复位 | 不直接跳回 Dormant 而不完成复位 |

`Resonating` 只允许作为 Dormant 接受有效 Activate(token) 后、进入 Launched 前的短暂表现阶段；它不是独立权威状态，不存档，不作为 Level Flow 里程碑。

旧名映射：
- `Airborne`：表现/运动子阶段，归属于 Launched，不新增权威状态。
- `Landed`：旧文档笼统名称；必须区分 Settling（落地确认中）与 BounceReady（已可弹跳）。
- `Resetting`：统一映射为 Returning。
- `Resonating`：仅表现阶段，不进入持久状态机。

### 2.2 玩家运动权威

- Character Motor 唯一写入玩家位置、速度、地面接触和运动结果。
- Player State 只拥有动作许可/阶段，消费 Motor 的只读事实。
- 蘑菇与种子只发出 BounceImpulseRequest；Motor 统一结算。
- 动画、特效、音频、UI 不得产生 Grounded、Landed、激活或完成事实。
- 重生调用 Motor.ResetMotion(checkpoint_transform)，清空速度、冲量、跳跃缓存与残留输入。

### 2.3 欢笑脉冲与交互

一次有效释放创建唯一 pulse_token。Target Resolver 对该 token 只查询一次，最多返回一个目标或明确失败码。World Interaction 是唯一结算入口，按 token 幂等；目标失效/忙碌/不兼容/遮挡/超距均不得改变世界状态。

## 3. 关卡事实与存档里程碑

首切片主线确认事实：
1. `SeedActivated`：World Interaction 已接受种子 Activate(token)。
2. `SeedLandedValid`：种子完成 Settling 并进入 BounceReady。
3. `PlayerReachedHighPlatform`：玩家有效碰撞体进入高台完成区域并满足稳定接触条件。

`PulseAccepted` 可作诊断事件，不是必须持久化的进度里程碑。`SeedBounceUsed` 可作玩法统计/局内事实，但不能替代完成条件。`OptionalMemoryPickupCollected` 是可选事实。

主线完成条件只有 `PlayerReachedHighPlatform`。高台侧壁碰撞、动画播放、按钮按下、种子发射都不能提前推进完成状态。

失败恢复规则：
- 已确认里程碑不因跌落而回滚。
- 临时种子状态不存档；重载时按持久化里程碑重建。
- 玩家与种子同时失败时分别恢复，不互相等待。
- 重生后先恢复持久化里程碑，再重建临时对象。
- 里程碑 ID 幂等写入。

## 4. 核心验收阶段与退出条件

| Gate | 范围 | 最低验收条件 | 失败时处理 |
|---|---|---|---|
| ENG-00 / 单引擎环境准入 | Godot 4.7.2 Stable Android Editor、当前工程导入/运行、Android 构建与真机闭环 | Android-first 路线：当前工程在 iQOO 13 导入/运行；非 Gradle APK 可重复构建、独立安装启动；核心闭环、存档恢复、性能与干净恢复有真实证据 | 不启动正式 ENG-01；先解决当前工程工具链阻断 |
| Gate 1 / Motor & Camera | 移动、转向、跳跃、地面检测、镜头、输入 | PC-01—PC-14 有逐项证据；Motor 唯一写运动；镜头碰撞稳定；触控无持续输入卡死；跌落可恢复 | 不加入表达与种子 |
| Gate 2 / Mushroom | 蘑菇顶部接触、形变、弹跳请求 | PHY-01—PHY-05；顶部触发一次、侧缘无异常横弹、Motor 限幅 | 可暂时降级为形变教学物 |
| Gate 3 / Pulse & Seed | 单目标解析、pulse_token、种子状态机、落地判定 | PHY-06—PHY-10 与 CONTRACT-02—08；未命中不改状态；重复 token 幂等；有效落地才 BounceReady；异常可 Returning | 不加更多表达能力 |
| Gate 4 / Route & Progress | 种子弹跳、高台、检查点、存档恢复 | PHY-11—PHY-16、CONTRACT-09—11；侧壁不算完成；失败后快速可操作；重载进度正确 | 不扩展第一章区域 |
| Gate 5 / Asha & Delight | 阿笑最小行为、反馈、玩家观察 | 阿笑不锁控制、不代替玩家；未看说明的测试者能复述主要因果；记录主动尝试、激活/登高尝试、恢复时间 | 回到反馈/空间/操控修正，不靠加内容补救 |

以上 Gate 1–5 是开发顺序；ENG-00 是正式工程前置门槛。没有实测证据的条目一律标记未测/阻塞，不允许根据设计文档或代码存在推断通过。

## 5. 每个工作包的证据格式

每个 ENG 工作包至少附：
- 工作包 ID、范围与明确不做项；
- 变更文件清单及 commit SHA；
- 引擎、完整版本号、渲染器、构建配置；
- 自动化测试命令与真实执行结果；
- 编辑器运行证据；
- Android 构建产物、安装/启动证据（适用时）；
- 目标设备型号、系统版本、触控/性能/温度记录（适用时）；
- 未测项、已知问题、复现步骤；
- 结论只能是通过、失败、阻塞、未测之一。

“静态解析通过”不等于“运行通过”；“编辑器运行通过”不等于“APK 构建通过”；“APK 安装通过”不等于“玩家体验通过”。

## 6. 当前真实工程状态（截至本文件日期）

### 已有证据
- iQOO 13 上 Godot 4.8 RC1（预览版）独立 Gate 0 最小工程已启动、导入并运行。
- 该最小工程 APK 已导出、独立安装和启动；移动、镜头、双指操作及干净目录恢复已有用户实测记录。
- 当前 GitHub 工作分支的 Godot 4.7.2 Stable 自动化测试已通过；最新代码/CI 提交 `f9ccd35bbf45ccc815edac3899145aaed27e5998` 的 CI 为 768/768（含横屏触控布局 33 条）。
- 当前分支包含首关 3D 技术灰盒集成场景、Input Lab、Player Runtime Lab 与核心系统测试；这些属于技术验证资产，不等于正式美术和完整产品切片。
- 手机端基础场景/脚本编辑已验证；复杂 Reparent 与跨脚本运行时调试存在工作流限制。

### 尚未通过/尚未完成
- 当前根目录工程在 Godot Android Editor 4.7.2 Stable 的导入、运行尚未取得本轮实机证据。
- 当前工程 4.7.2 匹配导出模板、非 Gradle APK、独立安装和重启尚未验收。
- 当前首关灰盒的多指触控和欢笑→种子→蘑菇弹跳→高台完整闭环尚未在 iQOO 13 实测。
- 当前工程暂停/恢复、后台进程回收、帧率/温度和长期稳定性尚未实测。
- 正式产品工程骨架、正式角色模型/动画/场景和完整第一章内容尚未完成。

**当前结论：Godot 4.7.2 Stable 单引擎决策已完成，Android-first 执行路线已确定；当前工程 ENG-00 仍未通过，不能宣称正式可玩切片或手机验收完成。**

## 7. 实施顺序与范围纪律

1. 按 Android-first ENG-00 计划验证当前工程；不要求先完成 Windows 桌面编辑器或 Unity 对照。
2. ENG-00 通过后再整理正式工程骨架（ENG-01），确保干净恢复、导入、构建和启动。
3. 先通过 Gate 1，再依序 Gate 2、Gate 3、Gate 4。
4. 阿笑和体验增强放最后（Gate 5），不遮盖核心操作问题。
5. 核心闭环成立之前，不做四种表达全量实现、技能流派、完整收藏系统、村落 NPC 日程、复杂伙伴 AI、六区内容或联机服务。

## 8. 文档关系与冲突处理

- `ENGINEERING-DESIGN-AUDIT-CORE-LOOP-v0.1.md`：模块权责、P0 状态和事实边界的最高依据。
- `CORE-PLAYABLE-PROTOTYPE-SPEC-v0.1.md`：场景、交付顺序与玩法范围；其旧种子状态名按本文件第 2 节映射。
- `FOREST-PHYSICS-INTERACTION-SPEC-v0.1.md`：灰盒空间、物理体验和 PHY 测试；其旧种子状态名按本文件第 2 节映射。
- `ENGINEERING-IMPLEMENTATION-BACKLOG-v0.1.md`：ENG 工作包拆解；实施前需引用本验收基线。
- `GATE-0-IQOO13-TEST-RECORD-v0.1.md`：真实手机验证证据；以该记录逐项状态为准，不以旧模板或摘要覆盖细节。

本文件不宣称上述文档已全部同步改写；它建立当前唯一验收口径，后续只做小范围引用和旧术语清理，避免大面积复制状态定义。


## 9. 2026-12-04 ENG-00D 真机控制验收记录

用户在 iQOO 13 / Godot Android Editor 4.7.2 Stable 上运行当前工作分支首关灰盒，明确反馈控制操作“没有问题”。结合本轮此前逐项复测，ENG-00D 当前控制范围验收通过：
- 动态摇杆按下显示、松开隐藏；
- 左侧 MOVE 不改变镜头 yaw；右侧 LOOK 独立转动镜头；
- 摇杆上/下、左/右和四个斜向方向正确；
- 跳跃、欢笑等其他控制未出现新问题。

代码/自动化证据：运行时代码/测试 SHA f16a0938ed4190f651a4db7ab6baca5f498edaf0；Godot 4.7.2 Stable CI Run 47264520393，798/798 通过。真机证据来自用户本轮明确反馈，不以 CI 替代。

ENG-00D 通过不代表 ENG-00 全部通过。下一门槛是 ENG-00E 非 Gradle Debug APK 导出，其后依次完成独立安装/重启、APK 核心闭环、存档恢复、干净恢复和性能记录。
