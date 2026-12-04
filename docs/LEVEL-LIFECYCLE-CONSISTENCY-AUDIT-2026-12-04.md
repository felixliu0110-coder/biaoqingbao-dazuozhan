# 关卡生命周期与进度恢复一致性审查（2026-12-04）

## 审查范围

本轮围绕首关运行时的关卡完成状态、进度快照恢复、完成 HUD 与场景重载边界进行只读审查，并针对确认的问题实施小范围修复。

重点文件：

- `scripts/world/level_flow.gd`
- `scripts/ui/level_completion_presenter.gd`
- `scripts/world/progress_snapshot.gd`
- `scripts/characters/a_xiao_companion.gd`
- `scripts/player/character_motor.gd`
- `scripts/world/resonance_seed.gd`
- `scripts/world/contact_gate.gd`
- `tests/world/first_encounter_scene_test.gd`

## 发现的问题

### P1：进度回滚后完成事件不会重新武装

`LevelFlow.confirm_milestone()` 使用 `_completion_announced` 保证同一轮完成只播报一次。但 `restore_from_snapshot()` 原先只恢复快照与场景对象，没有在恢复到未完成快照时清除当前轮次的完成播报标记。

结果：同一个 LevelFlow 实例先完成关卡、再恢复到未完成快照、随后再次完成时，第二次有效完成不会发出 `level_completed`。

**修复：** 恢复后的快照不包含 `player_reached_high_platform` 时，将 `_completion_announced` 复位。恢复到已完成快照不会伪造新的完成事件。

### P2：进度恢复后完成 HUD 可能残留旧提示

`LevelCompletionPresenter` 原先只监听完成、保存成功和保存失败事件，不监听 `progress_restored`。当运行时恢复到未完成快照时，完成区与 LevelFlow 已恢复，但 HUD 仍可能显示上一次完成文案。

**修复：** Presenter 在初始化时保存场景默认提示文案，并监听 `progress_restored`。恢复到已完成快照时继续显示完成提示；恢复到未完成快照时恢复默认提示文案，避免旧完成状态残留。

## 自动化回归

在 `tests/world/first_encounter_scene_test.gd` 增加回归断言：

1. 完成关卡后恢复到不含完成里程碑的快照；
2. 确认 LevelFlow 的完成状态被清除；
3. 确认 HUD 不再残留“抵达高台”完成文案；
4. 再次确认完成里程碑；
5. 确认同一实例重新发出且只发出一次新的完成事件。

## 验证结果

- 引擎：Godot 4.7.2 Stable。
- GitHub Actions Run：[`47287201031`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47287201031)。
- 结果：completed / success。
- 本轮自动化：**825 assertions passed，0 failed**。
- 首关场景测试：80 passed，0 failed（包含本轮新增恢复与重复完成断言）。
- LevelFlow 保存事务：25 passed，0 failed。
- 种子弹跳集成：483 passed，0 failed。
- 跨进程存档写入/读取：6 + 8 passed，0 failed。
- 日志未发现 ObjectDB / 实例资源泄漏或 Godot 错误；存在的提示为仓库内独立 Gate 0 工程被忽略，以及 GitHub Actions 对 `actions/checkout@v4` 所用 Node.js 20 的弃用提示，均非本次测试失败。

## 边界与未改变内容

- 未修改玩家移动、跳跃、相机、表达脉冲、种子弹跳的冻结参数。
- 未修改 Android APK、导出预设或用户手机配置。
- 未重复要求用户进行已通过的真机验收。
- 本轮自动化通过不替代新的 Android 真机性能测量；ENG-00I 仍按既定决定暂停量化采样，ENG-00J 仍未签核，ENG-01 不启动。
- 所有代码与文档变更仅提交到 `reconstructed/prototype-4.1-r-phase7-k`，`main` 保持不变。
