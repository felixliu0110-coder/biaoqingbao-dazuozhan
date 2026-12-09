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


## 7. 进一步核对：测试时序与边界

### 7.1 ContactGate 的判定时序

`ContactGate` 在 `body_entered` 时记录当前 `landed_event_id` 作为 baseline；只有之后 Motor 产生更大的落地事件 ID，才允许 BounceSurface 继续检查。这是防止“玩家已经站在蘑菇上、只是 Gate 延迟检测到重叠”时直接触发弹跳的关键条件。

因此侧面进入测试不能只断言 `contact_accepted` 没有发出，还应分别验证：
- 进入 Gate 时玩家处于空中且没有新落地；
- Gate 内落地到错误 collider；
- 玩家退出 Gate 后重新进入，新的接触 token 与旧 token 不同；
- 相同旧 token 被再次提交时，Motor 和 Seed 均不产生第二次结算。

测试必须使用真实物理步进和真实 slide collision，不允许直接伪造 MotorSnapshot.grounded 或手工写入 CharacterBody3D.velocity 来代替接触验证。

### 7.2 CompletionZone 的稳定窗口

`CompletionZone` 每个 physics tick 都重新验证接地、slide collision 的 collider 身份、顶面 footprint、法线、中心高度和速度。任何一个条件失败都会把 `_stable_ticks` 清零。

高速滑动测试应先让玩家在合法高台顶面接地，再持续施加水平运动，使切向速度超过 `maximum_horizontal_speed`；断言在速度超限期间不发出完成事实。随后停止移动，只有连续达到 `required_stable_ticks` 才能完成。

“短暂站上高台后离开”测试必须在达到稳定 tick 阈值之前让玩家离开 CompletionZone，确认计数被清零；重新进入后重新累计，不能沿用上一次的 tick。

### 7.3 重生的事件边沿

`CharacterMotor.reset_motion()` 会清空移动/跳跃/待结算冲量，设置 `_previous_grounded = false`，并通过 `_suppress_next_landed_event` 抑制重生后的第一个伪落地事件。下一轮测试应监听 `landed` 信号与 `landed_event_id`，而非只检查玩家最终位置。

连续重生用例应：
1. 在检查点确认玩家已稳定接地；
2. 通过越界触发第一次恢复；
3. 再次将玩家送出界触发第二次恢复；
4. 检查两次都恢复到同一检查点；
5. 检查恢复瞬间没有残留移动、跳跃和外部冲量；
6. 检查旧 ContactToken 无法再次触发 BounceReady 种子的消费。

### 7.4 不得混淆的 CI 记录

- Run `47238490644`：成功，验证 SHA 为 `adf9941a57a3d6a9b906e7ea3c45ab0a0ef8083b`。
- 后续文档提交 `8b1b5b7d44f9b99154fbe643647bcf25ee6e4e90` 只新增审查文档，不包含运行时代码，因此没有对应的新 CI 是预期行为。
- Run `47238317936` 当时仍处于 in_progress，head SHA 为 `157ce90aecc03975e6eab8859333c5353dae19ca`，不是当前分支 HEAD；不得将其结果归到当前文档提交或当前代码基线。

## 8. 下一次代码提交准入

只有当测试夹具能真实构造对应物理状态、并明确断言“未触发”和“触发”两侧行为时，才提交物理边界测试。若本地 Godot 4.7.2 无法运行，不得把静态编写的测试标记为通过；应先提交可审阅的测试变更，再等待对应 SHA 的 CI 结果。运动、跳跃、弹跳参数继续保持冻结，直到用户真机反馈。


## 9. 物理边界测试实现进展（2026-12-04）

### 9.1 新增的正式判定保护

静态复核发现 `SeedLandingZone.is_valid_landing_contact()` 原先只检查 Area 重叠、接地、法线和速度，没有检查实际支撑碰撞体身份。这样落在落地区域内其他水平物体上的种子也可能被确认有效。

已修复：
- 新增 `valid_floor_body_path` 与指定支撑体缓存。
- 种子落地必须在 slide collision 中找到指定支撑体，且碰撞法线与实际 floor normal 一致。
- 正式首关将指定支撑体绑定到 `World/MushroomCap`。
- 自动化 fixture 将合法支撑体绑定到测试 Floor。

这不是参数调优，而是补齐“种子必须落在蘑菇菌盖上”的物理身份约束。

### 9.2 已写入工作分支的自动化测试

- `tests/world/seed_bounce_integration_test.gd`
  - 新增错误水平支撑体落地反例。
  - 新增 Gate 侧面进入但没有新 landed event 的反例。
  - 验证真实跳跃并再次落地后才产生弹跳。
  - 验证离开并重新进入 Gate 会生成新 ContactToken。
  - 验证旧 ContactToken 无法消费后续恢复的 BounceReady 种子。
- `tests/player/player_runtime_test.gd`
  - 重生前放入待结算跳跃和外部冲量。
  - 验证 reset 清理移动、跳跃、待结算冲量及 token 所有权。
  - 等待真实物理接地，验证 landed_event_id 不增加且不发出伪 landed 信号。
- `tests/world/first_encounter_scene_test.gd`
  - 验证未确认种子落地里程碑恢复为 Dormant。
  - 验证已确认种子落地里程碑恢复为 BounceReady。
  - 验证 LevelFlow 重生清理残留输入。
  - 验证连续两次越界都回到同一权威检查点，且不伪造落地事件。

### 9.3 当前验证边界

本轮变更已通过 GitHub Contents API 写入并逐文件回读核对，但截至本次记录：
- 当前容器没有可执行的 Godot 4.7.2，因此没有本地引擎运行结果。
- 当前 GitHub Actions 最新成功结果仍是旧代码 SHA `adf9941a57a3d6a9b906e7ea3c45ab0a0ef8083b`。
- 本轮新增测试与支撑体身份修复尚未获得对应 SHA 的 CI 结果；不能标记为通过。
- 已尝试使用临时 Pull Request 触发现有 pull_request workflow，但没有产生新的 Actions run；临时 PR 已关闭，未合并。
- 运动、跳跃、相机和弹跳参数仍保持冻结。

下一步必须先解决新代码对应的 Godot 4.7.2 CI 执行，再根据真实失败修复测试夹具或运行时代码。不能用旧 SHA 的成功结果替代本轮验证。


## 10. 重生后延迟接地事件抑制修复（2026-12-04）

### 10.1 发现的问题

静态复核发现，`CharacterMotor._physics_process()` 原先在每个物理 tick 无条件执行 `_suppress_next_landed_event = false`。检查点出生点高于地面时，重生后的第一个物理 tick 仍处于空中，抑制标记便提前清除；随后真实接地会增加 `landed_event_id` 并发出 `landed` 信号。

这与“重生恢复不应制造新的落地边沿”的契约冲突，可能让依赖新落地事实的接触逻辑把重生后的接地误认为玩家主动完成了一次落地。

### 10.2 修复与回归测试

- `scripts/player/character_motor.gd`：抑制标记现在会跨越所有重生后的空中物理帧，直到第一次真实接地才清除；该次接地不增加事件 ID、不发出 landed 信号。后续离地再落地仍按正常边沿计数。
- `tests/player/player_runtime_test.gd`：重生测试改为从离地面更高的位置开始，等待 30 个物理帧后再断言真实接地没有增加事件 ID、没有发出 landed 信号，避免旧的“首帧立即接地”fixture 漏掉延迟接地缺陷。
- 首关场景测试原有的检查点高度与 20 帧等待也覆盖了该延迟接地路径。

### 10.3 验证状态

本次运行时代码和回归测试已写入工作分支并完成逐文件回读核对；尚未获得这两个新提交 SHA 对应的 Godot 4.7.2 CI 结果。没有本地 Godot 运行环境，因此不得标记为测试通过。旧 Run `47238490644` 仍只证明其原始 SHA `adf9941a57a3d6a9b906e7ea3c45ab0a0ef8083b` 通过，不覆盖本次修复。


## 11. 高台完成区独立物理边界测试（2026-12-04）

### 11.1 新增测试夹具

新增 `tests/world/completion_zone_physics_test.gd`，构造独立的真实物理场景：
- 正式 HighPlatform 支撑体；
- 位于完成区水平 footprint 内、但身份错误且高度不同的 WrongFloor；
- 真实 CharacterBody3D + CharacterMotor；
- 真实 CompletionZone Area3D 与碰撞体。

新增验证：
1. 玩家中心位于有效 footprint 内，但实际站在 WrongFloor 上，不得完成。
2. 玩家站在正确 HighPlatform 上高速水平移动时，稳定窗口持续清零；停止移动后重新累计并完成。
3. 玩家仍可站在平台物理表面，但中心越出配置 footprint 时不得完成。
4. 稳定窗口尚未满足就离开 Area，重新进入后不得沿用此前累计 tick；完整稳定窗口后才完成。
5. 每次有效稳定完成只发出一次完成事实。

### 11.2 CI 接入

`.github/workflows/godot-input-validation.yml` 已增加独立步骤，使用现有 `run-godot-checked.sh` 在 Godot 4.7.2 Stable 下运行该测试。

### 11.3 当前验证边界

测试脚本、workflow 与本审查文档已写入工作分支并完成回读核对。当前环境没有 Godot 4.7.2 可执行程序，且 GitHub Actions 没有为本轮 SHA 自动产生新运行记录；因此所有新增高台物理测试仍标记为待 CI，不声称通过。测试 fixture 的实际物理几何与时序必须以首次 Godot 4.7.2 CI 日志为准，若失败再根据日志修正。

## 12. 重生测试断言校准与双重损坏存档覆盖（2026-12-04）

### 12.1 重生 fixture 断言不一致

复核旧失败 Run `47240913047` 的日志与当前分支测试文件后，发现测试断言没有随 fixture 一起更新：
- 当前重生测试将 Motor 放置到 `Vector3(2.0, 1.2, 0.0)`，用于验证从离地位置经过多个物理帧后真实接地。
- 位置断言却仍然检查 `Vector3(2.0, 0.6, 0.0)`，与 reset_motion 的直接 Transform 语义冲突。

已将位置断言改为检查真实传入的 `Vector3(2.0, 1.2, 0.0)`。随后仍须由 Godot 4.7.2 CI 验证 30 帧后真实接地、无伪 landed 事件、无残留输入三个断言。

旧 Run `47240913047` 在当时的 4 帧重生 fixture 上报告两项失败：
- `reset body settles on the physical floor`
- `cleared movement, jump and impulse inputs do not leak into the respawned body`

该日志对应旧 SHA `75c81a3381ec12e12fd9425fbe641e368ee32668`，不能直接归因于当前 30 帧 fixture，也不能用作当前 SHA 的验证结果。

### 12.2 双重损坏存档回退测试

`tests/world/progress_repository_test.gd` 新增：
- 主存档与备份同时损坏时，`load_snapshot()` 必须返回 null，不得编造进度。
- 同时发出明确的 `primary_and_backup_invalid` 加载失败原因。
- 清理主档、临时档、备份和损坏归档文件。

这补齐了“备份可恢复”之外的最后安全边界：当所有持久化副本均不可用时，调用方必须回到安全默认进度。

### 12.3 本轮写入与验证状态

本轮连续提交：
- `3fc4de2a0c83ad78f8a009fdf21fb52e06deb46a`：校准重生位置断言。
- `aafef2f862a8b2c4f08b86be1515b83ed2304096`：增加主档与备份双重损坏测试。

随后发现并修正了新增损坏备份 fixture 的 JSON 字符串转义：`6de5adfd3aa25f896e6fbf547550a0d5a3872ddc`。本节审查文档提交为 `4a1f41c0e2777234a01da83578b3f3b45e50a2cf`，转义修复后当前分支 HEAD 为 `6de5adfd3aa25f896e6fbf547550a0d5a3872ddc`。截至本次核对，相关代码提交均未返回对应的 push workflow run。当前没有本地 Godot 4.7.2 可执行环境，因此上述新增测试仍待 CI 实际运行；不标记为通过。

## 13. 种子令牌终身幂等修复（2026-12-04）

### 13.1 发现的问题

`ResonanceSeed` 原先以 128 项 FIFO 缓存保存表达 pulse 结果和已消费 ContactToken。超过容量后，旧令牌会被驱逐；若旧请求再次到达，可能被当作新请求处理。这违反 pulse_token / contact_token 在对象生命周期内幂等的契约。

### 13.2 修复与回归覆盖

- `scripts/world/resonance_seed.gd`：移除有界 FIFO 驱逐，表达结果与已消费接触令牌在种子实例生命周期内持续保留。
- `tests/world/seed_bounce_integration_test.gd`：在超过旧容量（140 个额外令牌）后，重放旧的已接受表达令牌，要求返回原结果但不得再次启动种子；再创建 140 个新接触周期后，旧 ContactToken 仍不得消费新一轮 BounceReady。
- 该机制以实例生命周期为边界；场景卸载后对象销毁，记录随实例一起释放。当前首关的令牌规模有限，优先保证幂等语义，不做静默淘汰。

### 13.3 当前验证状态

代码提交：
- `f199c8e8d066695bdfba8da76917fa14e68ad9f1`：种子令牌去重不再驱逐。
- `88780d46f74641013d40900cbb6e888348cfc156`：增加超过旧缓存容量的回归测试。

以上 SHA 尚未获得对应的 GitHub Actions push run；新增测试待 Godot 4.7.2 实际执行。

## 14. 存档输入边界收紧（2026-12-04）

### 14.1 已补齐的解析约束

`ProgressSnapshot.from_dictionary()` 现在严格拒绝：
- 非整数或不匹配当前版本的 schema_version；
- 空 checkpoint_id、非整数/负 revision；
- 缺失、非数值、非有限的 Transform 向量分量；
- 行列式接近零的奇异 checkpoint basis；
- 非字符串、空字符串或不在已知白名单中的 milestone。

`ProgressSnapshot.confirm_milestone()` 与 `LevelFlow` 共用同一份已知里程碑白名单，避免运行时确认和存档恢复规则分叉。

### 14.2 新增回归测试

`tests/world/progress_repository_test.gd` 增加未知里程碑、奇异 Transform basis、非整数 schema version 的拒绝测试。恢复后再次保存的用例改用真实已知里程碑，确保仍实际覆盖备份轮换逻辑。

### 14.3 当前验证状态

代码提交：
- `e5d2f223039a3f59733e8da98236ddfddbd776d5`：严格校验存档结构、里程碑与 Transform。
- `9fbbfd316845516114fd25e722d154399a34ccff`：增加存档非法输入测试。
- `59bae679a8672c2cfdb18d0923aba7c29cd26678`：LevelFlow 改为复用快照白名单。

当前工作分支 HEAD：`59bae679a8672c2cfdb18d0923aba7c29cd26678`。截至记录时，相关精确 SHA 均没有返回对应 push workflow run；当前环境没有 Godot 4.7.2 可执行程序。因此以上测试均标记为待 CI，不声称通过。
### 14.4 文档同步

本节内容随后由提交 `b3dcedb93aeaae17c93dffea512c13c69df4c18e` 写入审查文档。该提交是文档变更，不触发运行时代码验证。当前分支 HEAD 因此更新为 `b3dcedb93aeaae17c93dffea512c13c69df4c18e`；此精确 SHA 同样没有对应的 push workflow run。
## 15. 内存快照校验与检查点权威恢复（2026-12-04）

### 15.1 内存快照统一校验

`ProgressSnapshot.is_valid()` 成为运行时快照准入检查。`SaveRepository.save_snapshot()` 不再只检查 schema_version，而是在写临时档前拒绝无效 Transform、未知里程碑、空 checkpoint_id、负 revision 或错误版本的快照。`LevelFlow.restore_from_snapshot()` 同样只接受完整有效的快照。

### 15.2 检查点不能由存档任意指定

当前首关只有一个已注册的场景检查点。恢复时，存档中的 checkpoint_id 和 Transform 必须与该检查点的场景权威值一致；未知 ID 或被修改的 Transform 会被修正为场景检查点，并将修正后的快照重新保存。该规则明确限定于当前单检查点切片；将来引入多个检查点时，应改为按 checkpoint_id 查询场景注册表，而不是放宽为信任存档坐标。

### 15.3 新增测试

- 存档仓库拒绝含奇异 basis 的内存快照。
- 首关场景测试覆盖未知 checkpoint_id 与同 ID 但被篡改的 Transform，两者均不得把玩家移动到伪造位置，并检查快照被校正。

### 15.4 本轮提交与验证状态

- `554a0a7b427b5c2bb0668e503cffc028d792f761`：增加统一内存快照有效性检查。
- `8577dfe9f8e3b5a29811773e01eb80c37d4bc993`：存档写入前拒绝无效快照。
- `20d487ec50f653d27b0b058a8fed5f897fc9f821`：首关恢复只信任场景中已注册的检查点。
- `59c2065fdc77c390d4911257c3c63aecb7e257ff`：补充内存快照拒绝测试。
- `89f79ecc2782c03ca0f3e99107d62472d007ec60`：补充未知与篡改检查点恢复测试。

当前工作分支 HEAD：`89f79ecc2782c03ca0f3e99107d62472d007ec60`。相关精确 SHA 尚无对应 GitHub Actions push run；当前没有 Godot 4.7.2 执行环境，所有新测试均待 CI 验证。
### 15.5 文档同步

本节审查记录由提交 `b5a48fa48542b7905f449f3dd8afb60af95f875f` 写入。文档更新后，当前工作分支 HEAD 为 `b5a48fa48542b7905f449f3dd8afb60af95f875f`。该 SHA 没有对应的 push workflow run；此前成功的旧 SHA 不覆盖本轮代码。


## 16. 弹跳冲量同步提交与通关存档状态（2026-12-04）

### 16.1 弹跳冲量提交边界

复核发现旧流程由 BounceSurface 先调用 CharacterMotor.request_external_impulse() 排队，再调用 ResonanceSeed.consume_bounce()。Motor 在重生或运动锁定时会清空待处理冲量，因此可能出现种子已进入 Cooldown、玩家却没有得到弹跳的半完成状态。

本轮修复：
- 新增 CharacterMotor.try_apply_external_impulse()：校验 token、运动锁、向量有限性和水平/垂直上限后，在 Motor 内同步更新玩家 velocity，并立即登记 token。
- BounceSurface 改为调用同步提交 API；只有 Motor 已实际接受冲量后，才消费种子。
- 同步提交路径不发出可重入的成功信号；Motor 快照会同步更新，常规快照信号仍由物理 tick 发出。
- Motor 消费 token 不再 FIFO 淘汰，避免旧 token 在同一 Motor 实例生命周期内因缓存压力重新生效。
- 原 request_external_impulse() 保留给需要延迟处理的普通请求；弹跳事务不得使用该排队接口。

新增测试：
- Motor 锁定时拒绝同步冲量，玩家速度不变。
- 同步冲量成功后，调用返回前 Motor velocity 已更新。
- 同 token 重放不能再次增加速度；重生后也不能复用已提交 token。
- 弹跳 Motor 拒绝路径要求种子仍为 BounceReady、玩家速度不变，并允许后续重试。

### 16.2 修正此前失败的错误支撑体测试夹具

精确 SHA 89f79ecc2782c03ca0f3e99107d62472d007ec60 的 GitHub Actions Run 47243002909 实际失败两条断言：
- WrongFloor 探针没有形成有效的 Gate 区域接触；
- 因此没有触发预期的错误支撑体拒绝路径。

根因是测试 Gate 的垂直范围刚好止于错误平台顶面，玩家站立时胶囊体没有进入 Area。已将独立测试 Gate 的垂直覆盖范围扩大，使站在错误支撑体上的玩家也真实进入 Gate；不改变正式首关的碰撞尺寸或游戏参数。

### 16.3 通关事实与持久化结果分离

旧 LevelFlow.confirm_milestone() 忽略 SaveRepository.save_snapshot() 的返回值，仍发出 level_completed，HUD 无法区分“本局已完成”和“完成进度已落盘”。

本轮修复：
- 增加 _progress_dirty，保存失败后保留待保存状态。
- 增加 retry_save_progress()，可在后续时机显式重试。
- level_completed 明确定义为“本局完成”事件，只发出一次，不再暗示磁盘保存成功。
- 增加 level_completion_saved，仅在完成里程碑确实保存成功后发出。
- 增加 progress_save_failed，上层可以显示保存失败。
- 已从有效存档加载完成里程碑时，视为已持久化。
- HUD 文案区分“本局已完成，进度暂未保存”和“进度已保存”。

新增 tests/world/level_flow_save_test.gd，覆盖保存失败、dirty 状态保留、重试成功、保存事件只发一次、重复完成事实幂等；已接入 Godot 4.7.2 workflow。

### 16.4 本轮提交与验证状态

代码/测试/workflow 提交：
- e339f86a8916598c6ff76dc5c6b2f9fcba279c25：增加 Motor 同步冲量提交 API。
- 1ddcbeae2acefdb0f96f261ae9db5695449a2b44：避免同步提交过程中的重入回调。
- ee3ee08883fb4b5f393748456db4437f3fd50b3c：BounceSurface 使用同步冲量提交。
- 9b29ed2b5cae4159a7e3a4612eed6c44724dbe58、b482102e13e2edf3399c31bf1d79de9b0a5deac1：Motor 同步提交回归测试。
- f28e9700534269fb3e4e278a0bcc0eee8a2c8184：弹跳 Motor 拒绝路径测试，并扩大独立 Gate fixture。
- be4219c92ee645c3449fabdea3f8208879b6d308：LevelFlow dirty/save 状态与重试。
- 1ab41e34972473aec7ef0d865f0f79925046a451：HUD 区分本局完成与持久化完成。
- 0418bb8fedb7a3eb0965e07f2c43366e72d7e127：新增 LevelFlow 保存事务测试。
- 73a609e0f10be4452acea134c28049ba0e245452：将保存事务测试接入 CI。

截至文档写入前，最新代码/测试 SHA b482102e13e2edf3399c31bf1d79de9b0a5deac1 已触发 GitHub Actions Run 47244429305，状态为 in_progress。此前 Run 47243002909 对应旧 SHA 89f79... 的两条 Gate 测试失败已定位并修正，但不能把修正后的结果提前标记为通过。当前仍无本地 Godot 4.7.2 执行环境；所有新代码以精确 SHA 的 CI 结果为准。

### 16.5 WrongFloor 物理夹具的第二轮校准

Godot 4.7.2 Run 47244927961（SHA a03516468b368926c848cd9915410acf65e08afb）中，种子原本的稳定落地、BounceReady 与 Motor 拒绝路径均通过；错误支撑体用例仍有一条失败。日志确认玩家已产生真实 post-jump landing，但没有命中预期 wrong_floor_collider 拒绝分支。

继续核对后发现测试角色在跳起后持续保持向右移动，可能越过目标平台后才落地。现将测试移动限制为到达平台水平范围后立即停止，并新增 slide collision 身份断言，明确要求该次落地确实来自 WrongFloor。错误平台与种子飞行轨迹保持 Z 轴隔离，避免测试夹具反过来干扰种子的正式落地路径。

修正提交：
- a03516468b368926c848cd9915410acf65e08afb：隔离错误支撑体与种子飞行轨迹。
- f00e8fb6c6123835a7a761b9c0d7d313ef7dcfa8：限制玩家跳跃探针位移，并断言实际 slide collider 身份。

最新精确代码 SHA f00e8fb6c6123835a7a761b9c0d7d313ef7dcfa8 对应 GitHub Actions Run 47245053570，当前状态 in_progress。此前 SHA a035... 的结果为 463 passed / 1 failed；不能将其标记为全通过。LevelFlow 保存事务测试因前序 seed 脚本失败而尚未在该轮 workflow 中执行，仍需等整条工作流完成。

### 16.6 两个独立接触用例的隔离

Run 47245053570（SHA f00e8fb6c6123835a7a761b9c0d7d313ef7dcfa8）验证了 WrongFloor 的真实落地和 wrong_floor_collider 拒绝分支，但随后 side-entry 用例失败。原因是前一个测试结束时玩家仍处于扩大后的 Gate 区域内，两个接触生命周期没有物理隔离。

已增加真实离开步骤：玩家先从 WrongFloor 区域向左移动，直到完全离开 Gate，再开始独立的侧面进入用例；并检查 ContactGate 已移除该玩家的活动接触记录。没有手工清除 Gate 状态。

修正提交：e0206acde957f8e2d7bd28ebf7cd0a3bd5f7d7df。对应 GitHub Actions Run 47245233687 当前 in_progress。该轮尚无最终结论；WrongFloor 与 side-entry 两项必须同时通过，才算这组接触边界测试完成。

### 16.7 JSON 整数元数据解析修复

Run 47245587637 的诊断日志确认 SaveRepository 临时文件内容有效，revision 也与内存快照一致，但 JSON.parse_string() 将 JSON 数字 2 解析为数值类型 2.0。ProgressSnapshot.from_dictionary() 原先只接受 TYPE_INT，因此把所有真实 JSON round-trip 都判为无效，导致 SaveRepository.save_snapshot() 在 temporary_verify_failed 处拒绝写入。

修复：
- schema_version 与 revision 改为接受整数类型，或数值上严格等于整数的有限浮点数。
- 仍拒绝 1.5 等非整数 schema_version、负 revision、非数值和非有限值。
- progress_repository_test 新增 schema_version=1.0、revision=整数浮点值的 round-trip 准入测试。
- 移除临时 SAVE_VERIFY_DEBUG 日志。

Run 47245836728（SHA 7df10336e612cad9b5604ccc77e71c3c45e655e8）已验证保存与完整场景重载恢复问题消失；当轮唯一失败是测试在检查检查点位置之前多等待了三个物理帧，玩家已开始下落导致位置断言不再是即时值。已将等待移到即时位置断言之后，并在 HUD 断言前显式刷新一次 InteractionSystem 焦点。

修复提交：
- 19b4b57455587b21580c1a57fbe76a2a21111304：允许整数值 JSON 数字。
- 7ff1f5e685057a4bb3423fd4109b56a8a059b887：补充整数值浮点 JSON 测试。
- 13895e5cbb1d16e48722be3ccbfcc18e11662bf1：移除临时诊断日志。
- 3cb85036d3a6ebdce16eb6efb118d135509dde75：校准检查点即时断言与 HUD 焦点刷新时序。

最新精确测试 SHA 3cb85036d3a6ebdce16eb6efb118d135509dde75 对应 Run 47245968492，目前 in_progress。该轮结果出来前，不能将首关完整 workflow 或新增 LevelFlow 保存事务测试标记为通过。

### 16.8 高台测试夹具垂直阈值校准

Run 47245968492（SHA 3cb85036d3a6ebdce16eb6efb118d135509dde75）中，前序输入、Motor、种子弹跳与首关完整场景均通过；独立 CompletionZone 物理测试暴露夹具高度不匹配：平台顶面 y=0.4、玩家站立中心约 y=1.0，而测试区中心 y=0.8，导致玩家中心相对测试区仅高 0.2，低于 minimum_player_center_height=0.25。正式场景的区域与平台高度关系不同。

已将独立测试区中心从 y=0.8 校准为 y=0.7，不修改正式关卡参数。Run 47246173947（SHA 2e3d1a1e317bc834c890121761fd51856192786d）结果：CompletionZone 物理测试 18/18 通过，ProgressRepository 测试 21/21 通过；但 CI wrapper 因预期损坏 JSON 的解析日志仍包含 ERROR 而失败。

### 16.9 损坏存档解析不再污染 CI 错误日志

SaveRepository._read_snapshot() 原先使用 JSON.parse_string()。当测试验证主档/备份损坏回退时，Godot 会将预期的 JSON 解析失败打印为 ERROR；run-godot-checked.sh 会将任何 ERROR 视为失败，因此即使 ProgressRepository 的 21 条断言全通过，workflow 仍被判失败。

现改为实例化 JSON 并调用 JSON.parse(text)，依据返回 Error 码判断非法 JSON，失败时返回 null，不产生引擎错误日志；损坏主档/备份仍走既有安全回退路径。

修复提交：3c30cfa7449d7c1a8f26fa60acb41e9d00fb0251。对应 Run 47246402223 当前 in_progress。该轮还需确认 ProgressRepository、LevelFlow save transaction 两组测试均能通过，并确认整条 Godot 4.7.2 workflow 成功。

### 16.10 LevelFlow 保存事务测试资源清理

Run 47246402223（SHA 3c30cfa7449d7c1a8f26fa60acb41e9d00fb0251）中，所有功能断言均通过：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 466/466、FirstEncounter 70/70、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 15/15。workflow 最终仍失败，是因为独立 LevelFlow 保存事务测试在退出时留下两个 fake repository Node 与 LevelFlow/ProgressSnapshot 对象，Godot 报告 ObjectDB/resource 泄漏。

已在测试结束前解除 LevelFlow 对仓库和快照的引用，显式释放 LevelFlow 与两个 fake repository，并等待一帧完成清理。此修改只影响测试夹具，不改变运行时逻辑。

修复提交：01f7b56c4d8811e79b154f365de42f5bead3860e。精确 SHA 对应 Run 47246543535 已 completed / success。Godot 4.7.2 完整 workflow 最终结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 466/466、FirstEncounter 70/70、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 15/15，合计 696 条断言全部通过；退出时不再报告测试资源泄漏或解析错误。此次成功结果只证明 SHA 01f7b56... 及其祖先代码，不自动覆盖后续任何代码改动。

### 16.11 弹跳拒绝后的同 token 重试与成功后重放

在完整 workflow Run 47246543535（SHA 01f7b56c4d8811e79b154f365de42f5bead3860e）成功、696 条断言全部通过后，继续补强 BounceSurface 事务测试：
- Motor 锁定时同一 contact token 被拒绝，种子保持 BounceReady、玩家不获得部分冲量。
- 解锁 Motor 后，使用完全相同的 contact token 再试，必须成功提交冲量并让种子进入 Cooldown。
- 随后恢复种子到 BounceReady，再次重放这个已成功提交的 token，必须被拒绝，不能再次弹跳。

新增测试提交：0e4923428636ec625e27843174443f1a79a2aa94。对应 Run 47246730556 已 completed / success。新增 retry/replay 用例通过，SeedBounce 测试从 466 条增加到 472 条断言。

### 16.12 当前通过基线

最新完整 Godot 4.7.2 Stable workflow：Run 47246730556，head SHA 0e4923428636ec625e27843174443f1a79a2aa94，结论 success。各组结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 472/472、FirstEncounter 70/70、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 15/15，合计 702 条断言全部通过。workflow 没有 SCRIPT ERROR / ERROR，也没有资源泄漏退出错误。

该 SHA 是当前已验证运行时代码与测试基线。后续只要再修改代码或测试，必须重新核对新 SHA 的 Actions 结果；不得把本次成功结果延伸到未来提交。手机上的真实操作、触控手感、帧率/温度和独立 APK 验收仍未完成，参数继续冻结，待 iQOO 13 实测。

### 17.1 弹跳跨对象事务改为两阶段 reservation

复审 BounceSurface 后发现此前实现虽然先调用 `seed.can_consume_bounce()`，但随后先让 CharacterMotor 写入速度并登记 Motor token，再调用 `seed.consume_bounce()`。这两个步骤之间没有 await，但它仍把跨对象不变量建立在“第二步必然成功”的隐含假设上；一旦种子状态在未来扩展中被同步回调改变，就会出现玩家已弹起、种子未消费的部分提交。

现改为显式两阶段：
1. ResonanceSeed.reserve_bounce_contact(token)：检查 BounceReady/令牌未消费并独占 reservation，不改变 FSM。
2. CharacterMotor.try_apply_external_impulse(...)：校验通过后同步写入玩家速度并登记该 Motor token。
3. ResonanceSeed.commit_bounce_reservation(token)：提交 reservation、登记 contact token、进入 Cooldown 并发出消费事实。
4. Motor 拒绝时调用 release_bounce_reservation(token)，种子回到可重试状态，同 token 可重试。

Reservation 是同步临界区：Motor 成功路径不发出可重入业务信号，步骤间没有 await；在此条件下，成功取得的 reservation 不会被其他接触抢占。force_reset 会清空未提交 reservation，但保留已消费令牌，避免重生后重放旧接触。

新增断言覆盖 reservation 独占、重复 reserve 拒绝、竞争路径 consume 拒绝、显式 release、Motor 拒绝后的 reservation 回滚、相同 token 重试成功、成功 token 在种子恢复后仍不能重放。

代码提交：
- 33c25c9824d4fdd4a9ea271f8052e5a4c95ca71e：Seed reservation / commit / release API。
- 319d0da9b216447370abb129548651d122e4ac27：BounceSurface 使用两阶段结算。
- 35f6fa7801235c69fbed53d5f3431e93f75578b4：增加 reservation 回滚与独占测试。

Run 47247199950（head SHA 35f6fa7801235c69fbed53d5f3431e93f75578b4）已 completed / success。SeedBounce 从 472 增至 478 条断言；全部测试组通过：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 478/478、FirstEncounter 70/70、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 15/15，合计 708 条断言。无 SCRIPT ERROR / ERROR 或资源泄漏。

### 17.2 重生时主动表达的手势取消

连续重生复核确认：Motor reset 会立即清空移动、跳跃、待处理冲量与速度；LevelFlow 在恢复检查点前先调用 InputAdapter.cancel_all；InputRouter 的 CANCEL_ALL 即使没有具体触点终止事件，也会通过 cancel_all_requested 通知 PlayerInputBridge；Bridge 再调用 ExpressionSystem.cancel_input。这样不会把仍按住的表达误判为有效 END，也不会生成 PulseToken。

新增 FirstEncounter 测试：在真实 LevelFlow.respawn() 前人为保持一个有效表达 BEGIN，确认重生后 active expression 清空、恰好发出一次 expression_cancelled，且没有 pulse_released。测试提交 b5857a6c4f9bc6535b85cd18944295f1cfb4645d，对应 Run 47247394138 已 completed / success。FirstEncounter 测试从 70 增至 73 条断言，证明重生不会把按住的表达错误释放成脉冲。

### 17.3 当前两阶段弹跳与重生输入取消验证基线

精确 head SHA b5857a6c4f9bc6535b85cd18944295f1cfb4645d 对应 GitHub Actions Run 47247394138 completed / success。Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 478/478、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 15/15，合计 711 条断言全部通过。未发现 SCRIPT ERROR / ERROR 或资源泄漏。日志中唯一 WARNING 是仓库内另一个独立 prototype/godot-gate0/project.godot 被 Godot 忽略；当前根项目测试仍完整通过。

当前已验证代码包括两阶段种子 reservation、Motor 同步冲量提交、失败释放后同 token 重试、成功 token 永久防重放，以及 LevelFlow 重生时取消未释放的表达输入。该结果仍是自动化测试，不代表 Android 真机验收。

### 17.4 Android 应用恢复后的脏进度重试测试

补充 LevelFlow 保存事务覆盖：第一次保存失败后保留 dirty snapshot；切换到可写仓库后模拟 `NOTIFICATION_APPLICATION_FOCUS_IN`，等待 deferred retry 执行，验证 dirty 状态清除且此前确认的里程碑仍完整保留。这覆盖 Android 从后台恢复前台时自动重试的代码路径，不等同于真机暂停/恢复验收。

测试提交 2df7d3517e85a5f87fd62e7061a7082b0cfca74a，对应 Run 47247585621 completed / success。LevelFlowSaveTransaction 从 15 增至 19 条断言，应用恢复通知触发的自动重试通过。

### 17.5 当前存档恢复自动重试验证基线

精确 head SHA 2df7d3517e85a5f87fd62e7061a7082b0cfca74a 对应 Run 47247585621 completed / success。Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 478/478、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 21/21、LevelFlowSaveTransaction 19/19，合计 715 条断言全部通过。新增应用恢复通知自动重试用例通过；未发现 SCRIPT ERROR / ERROR 或资源泄漏。唯一 WARNING 仍为仓库内独立 prototype/godot-gate0 项目被忽略，不影响根项目测试。

最新审查文档随后更新提交，不改变上述已验证代码。当前 Android 暂停/恢复真实生命周期仍待 iQOO 13 实机验证。


### 17.6 重生时 ContactGate 接触生命周期失效

复审发现：LevelFlow 重生会重置 CharacterMotor 和种子，但此前没有显式失效 ContactGate 的活动接触记录。当前首关检查点在蘑菇接触区外，正常流程通常会由 body_exited 清理记录；但若未来检查点落在接触区内，或重生发生在 Area 接触仍有效时，旧 ContactToken 可能跨越重生生命周期。

现增加 ContactGate.invalidate_body_contact(body)：
- 立即删除该玩家的活动接触记录。
- 若玩家此刻仍在 Area 的 overlapping bodies 中，登记 suppress-until-exit。
- 在真实 body_exited 到来时同时清除 suppression；只有后续真实 body_entered 才能产生新 token。
- LevelFlow.restore_from_snapshot 在 Motor.reset_motion 前调用该接口；首关场景显式绑定 ContactGate 路径。

SeedBounce 集成测试覆盖活动 token 失效、仍重叠期间禁止重新建 token、物理离开解除 suppression、重新进入产生不同 token，以及新 token 仍可正常触发弹跳。Run 47249405768 中 SeedBounce 483/483 通过。

### 17.7 存档备份缺失主档恢复边界

补充 ProgressRepository 用例：删除主档但保留有效 .bak，load_snapshot 必须直接恢复备份；主档与备份都损坏时返回无快照并发出 primary_and_backup_invalid，不虚构进度。当前保存实现还遵守：有效主档才可轮换覆盖旧备份；损坏主档归档为 .corrupt，不得覆盖可能有效的 .bak。

Run 47249405768 中 ProgressRepository 22/22 通过，覆盖有效主档/备份轮换、主档损坏恢复、主档缺失恢复、双档损坏安全回退。

### 17.8 Android application-resumed 自动重试

查阅 Godot 4.7 Node 通知文档后确认：NOTIFICATION_APPLICATION_RESUMED（2014）是 Android/iOS 应用恢复通知；NOTIFICATION_APPLICATION_FOCUS_IN（2016）是桌面和移动平台的焦点恢复通知，两者语义不同。LevelFlow 现在对这两种通知都在 progress_dirty 时 defer 调用 retry_save_progress。两种通知都到达时，第二次调用因 dirty 已清除而成为幂等 no-op。

LevelFlowSaveTransaction 新增 Android application-resumed 测试，验证保存失败后收到该通知能自动重试、清除 dirty，并保留新确认的 seed_landed_valid 里程碑。Run 47249405768 中 LevelFlowSaveTransaction 22/22 通过。

### 17.9 最新完整自动化验证基线

精确 head SHA：3e38ab616cf3df45bedfc21a0ee596d61ba8fd19。GitHub Actions Run 47249405768 已 completed / success，Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 483/483、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 22/22、LevelFlowSaveTransaction 22/22，合计 724 条断言全部通过。无 SCRIPT ERROR / ERROR 或资源泄漏；唯一 WARNING 仍是仓库内独立 prototype/godot-gate0 项目被 Godot 忽略，不影响根项目测试。

本基线已覆盖 ContactGate 重生失效、有效备份恢复、Android focus/resumed 双通知重试。仍未完成 iQOO 13 真机触控、暂停/恢复、帧率/温度和独立 APK 验收；运动/跳跃/相机/弹跳参数继续冻结。


### 17.10 临时写入失败时保留最后有效主档

继续审查 SaveRepository.save_snapshot 的写盘失败路径：新快照必须先写入 .tmp 并重新解析校验，完成前不能移动或覆盖现有主档。新增故障注入测试：将 .tmp 路径临时阻塞为目录，使临时文件无法打开；确认 save_snapshot 返回失败、随后 load_snapshot 仍读取原主档 revision 和原里程碑，清理阻塞路径后后续正常保存仍可继续。

Run 47249598558，精确 head SHA b7f114e92d0014de2c1213cb9c81768934f309a5：ProgressRepository 从 22 增至 26 条断言，全部通过。该测试证明临时文件打开失败不会损坏最后有效主档；底层文件系统在 rename 阶段发生不可恢复故障的真实设备场景仍需单独做故障注入或设备验证。

### 17.11 最新完整自动化验证基线

精确 head SHA：b7f114e92d0014de2c1213cb9c81768934f309a5。GitHub Actions Run 47249598558 已 completed / success。Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 483/483、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 26/26、LevelFlowSaveTransaction 22/22，合计 728 条断言全部通过。无 SCRIPT ERROR / ERROR 或资源泄漏；唯一 WARNING 仍为仓库内独立 prototype/godot-gate0 项目被 Godot 忽略，不影响根项目测试。

当前自动化基线包含：ContactGate 重生失效与真实离开/重新进入、种子弹跳 reservation 事务、重生取消表达输入、主档缺失/损坏备份恢复、临时写入失败保护、Android application focus/resumed 双通知重试、完整首关场景与存档重载。iQOO 13 真机触控、暂停/恢复、帧率/温度和独立 APK 验收仍未完成；运动/跳跃/相机/弹跳参数继续冻结。


### 17.12 Android application-paused 最后一次同步重试

Godot 4.7 的 Node 通知文档确认 `NOTIFICATION_APPLICATION_PAUSED`（2015）是 Android/iOS 应用暂停通知，与 `APPLICATION_RESUMED`（2014）不同。若一次里程碑保存失败，应用随后被系统回收，进程可能没有机会再次收到 resumed；因此 LevelFlow 在收到 application-paused 且 progress_dirty 时，同步执行一次 retry_save_progress。该路径只在此前保存失败、dirty 仍为 true 时运行；成功后 resumed/focus-in 的后续重试均是幂等 no-op。同步写入只涉及当前小型版本化 JSON 快照，仍需真机检查暂停耗时和系统行为。

LevelFlowSaveTransaction 新增暂停通知测试，验证失败后的脏进度在 application-paused 时同步保存成功，dirty 清除且 met_a_xiao 里程碑保留。Run 47249755194 中 LevelFlowSaveTransaction 25/25 通过。

### 17.13 最新完整自动化验证基线

精确 head SHA：f4342959e60d1e2d13c72f26f1972139c46f9118。GitHub Actions Run 47249755194 已 completed / success。Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 483/483、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 26/26、LevelFlowSaveTransaction 25/25，合计 731 条断言全部通过。无 SCRIPT ERROR / ERROR 或资源泄漏；唯一 WARNING 仍为仓库内独立 prototype/godot-gate0 项目被 Godot 忽略，不影响根项目测试。

当前自动化基线已覆盖 Android application-paused 同步最后重试、application-resumed/focus-in 延迟重试，以及存档临时写入失败时保留最后有效主档。真实 Android 暂停耗时、进程被系统回收、恢复后触控状态、帧率/温度和独立 APK 仍未实机验收；运动/跳跃/相机/弹跳参数继续冻结。

### 17.14 备份轮换失败时保留有效主档

继续审查 SaveRepository 的文件轮换失败路径。此前已覆盖临时文件无法打开时保留主档，但尚未覆盖主档移动到 `.bak` 的 rename 失败。新增故障注入：将 `.bak` 目标路径临时创建为目录，迫使 `DirAccess.rename_absolute(primary, backup)` 失败；验证新保存被拒绝、原主档仍可读取且 revision/里程碑未变化，再移除阻塞目录并确认后续正常保存仍可继续。

该测试不修改运行时存档算法，不引入文件系统抽象或测试专用注入接口。ProgressRepository 从 26 条增加到 30 条断言。它覆盖的是备份轮换前置 rename 失败；临时文件替换阶段失败后的 rollback rename 仍没有真实文件系统故障注入，当前实现会尝试将 `.bak` 恢复为主档，且 `load_snapshot()` 可在主档缺失时从有效 `.bak` 恢复。该更深层 rename 故障仍列为未完全注入验证项。

精确代码提交：`5937ab06a1157984c16ce5f1e88abdc4b6ee394a`。GitHub Actions Run `47250149865` 已 completed / success，Godot 4.7.2 Stable 全套结果：InputRouter 36/36、PlayerRuntime 70/70、SeedBounce 483/483、FirstEncounter 73/73、CompletionZone 18/18、ProgressRepository 30/30、LevelFlowSaveTransaction 25/25，合计 **735 条断言全部通过**。无 SCRIPT ERROR / ERROR 或资源泄漏；仍有两个非阻断 WARNING：仓库内独立 `prototype/godot-gate0/project.godot` 被 Godot 忽略，以及 GitHub Actions 提示 `actions/checkout@v4` 当前 Node.js 20 运行时弃用、将被强制切换到 Node.js 24。后者是 CI action 维护提示，不是 Godot 测试失败。

本轮还复核了输入生命周期：`InputAdapter` 在 `NOTIFICATION_APPLICATION_PAUSED` 和 `NOTIFICATION_APPLICATION_FOCUS_OUT` 时调用 `cancel_all()`，清空触点与 action owner 并发出全局取消；`InputRouter` 收到后清空待处理离散事件、移动与 look 缓存并通知消费者。`LevelFlow.restore_from_snapshot()` 在重生时也会再次取消输入。当前无需重复增加暂停输入逻辑。真实 Android 暂停/恢复、进程回收、触控恢复、帧率/温度与独立 APK 验收仍待 iQOO 13 实机验证；移动、跳跃、相机与弹跳参数继续冻结。

### 17.15 横屏触控布局几何回归

新增 `tests/input/touch_controls_layout_test.gd`，并纳入 `.github/workflows/godot-input-validation.yml`。测试通过真实 `TouchControls`、`InputAdapter`、`InputRouter` 脚本构建运行时节点，不复制一份独立公式；对 915×412、844×390、640×360、1280×720 四种横屏逻辑视口逐一检查：

- 摇杆、LOOK、跳跃、欢笑和情境交互区域全部位于视口内；
- 左侧移动区域不与右侧跳跃/欢笑按钮矩形重叠；
- 跳跃和欢笑保持独立命中区域；
- 情境交互按钮不与跳跃/欢笑命中区域重叠；
- LOOK 区域保持作者定义的右侧 58% 边界。

新增测试 **33/33 通过**。完整 Godot 4.7.2 Stable CI 精确提交 `f9ccd35bbf45ccc815edac3899145aaed27e5998`，Run `47251041013` completed / success；总计 **768/768 断言通过**：InputRouter 36、TouchControls Layout 33、PlayerRuntime 70、SeedBounce 483、FirstEncounter 73、CompletionZone 18、ProgressRepository 30、LevelFlowSaveTransaction 25。

本测试只证明所列横屏逻辑视口中的矩形布局关系，不证明真实设备触控目标大小、手掌遮挡、系统手势冲突、挖孔/系统栏安全区或帧率表现。竖屏存在摇杆与欢笑按钮矩形重叠风险，当前产品默认横屏，不将竖屏列为首版目标。Android safe-area API 的物理屏幕坐标转换尚未实现，也不应直接把物理屏幕 Rect 当作 CanvasLayer 局部坐标。真实 iQOO 13 实测后，若确认有安全区侵入，再统一调整视觉与命中区域。

本轮只新增布局测试和 CI 步骤，没有修改 `TouchControls` 运行时布局、项目显示设置或任何运动/跳跃/相机/脉冲/弹跳参数。设备验收仍待执行。


### 17.16 摇杆八方向映射回归

在上下方向修复后，进一步扩展 PlayerState 相机相对方向测试，避免只验证纵轴而遗漏横向与斜向：

- UP → 相机水平前向；
- DOWN → 相机水平后向；
- RIGHT / LEFT → 相机水平右向 / 左向；
- 前右、前左、后右、后左四个斜向分别与相机坐标系一致；
- 四个斜向的世界方向向量长度均不超过 1，避免双轴输入获得额外速度。

新增 6 条断言，Player runtime 测试从 73 增至 79。完整 Godot 4.7.2 Stable CI 精确提交 `f16a0938ed4190f651a4db7ab6baca5f498edaf0`，Run `47264520393` completed / success。最新全套结果：InputRouter 41/41、TouchControls Layout 49/49、Player Runtime 79/79、Seed Bounce 483/483、First Encounter 73/73、Completion Zone 18/18、Progress Repository 30/30、LevelFlow Save 25/25，合计 **798/798**。

本次只扩展方向回归测试，不修改运行时代码或移动/跳跃/相机/表达/弹跳参数。自动化通过仍不等于手机方向复测通过；iQOO 13 上的摇杆上下及斜向移动待用户复测。
