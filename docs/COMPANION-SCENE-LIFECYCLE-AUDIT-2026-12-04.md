# 阿笑角色场景生命周期审查（2026-12-04）

## 问题发现

审查 `AXiaoCompanion` 的场景进入/退出生命周期时发现：

- `_ready()` 注册普通交互目标，并连接 `ExpressionSystem.pulse_released`。
- `_exit_tree()` 原先只注销普通交互目标，没有断开表达信号。
- 若节点仅从场景树移除但未释放，信号仍可能把表达事件送达离场角色。
- 补上断开后，若角色随后重新加入场景树，Godot 默认不会再次调用已经执行过的 `_ready()`（除非显式 `request_ready()`），因此不能只在 `_ready()` 中重新连接。普通交互目标也需要重新注册。

这是真实的可复现生命周期缺陷，不是单纯的防御性清理。

## 修复

文件：`scripts/characters/a_xiao_companion.gd`

1. 新增统一的 `_register_scene_hooks()`，以 `Signal.is_connected()` 防止重复连接。
2. `_ready()` 完成 NodePath 解析后调用统一注册方法，保证首次进入正常注册。
3. 新增 `_enter_tree()`：在节点再次进入场景树时，使用已解析的服务引用重新注册普通交互目标并连接表达信号。
4. `_exit_tree()` 对称注销普通交互目标并断开表达信号。
5. 没有重置阿笑的交互次数、学习进度或已见 PulseToken；角色临时离场不应清空其当前实例的记忆。

## 回归测试

文件：`tests/world/first_encounter_scene_test.gd`

新增真实场景树操作：

- 从场景树移除阿笑；
- 验证表达信号已断开；
- 发出表达事件，确认离场角色不响应；
- 将同一阿笑实例重新加入场景树；
- 验证表达信号重新连接；
- 发出新表达事件，确认只收到一次响应。

## 验证

- Godot：4.7.2 Stable。
- GitHub Actions Run：[`47292701864`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47292701864)。
- 状态：completed / success。
- 首关场景测试：84 passed，0 failed。
- 全部自动化：**829 assertions passed，0 failed**。
- 资源日志未发现 ObjectDB / 实例泄漏或 Godot ERROR。
- 非阻塞提示：仓库中被忽略的独立 Gate 0 工程提示，以及 actions/checkout@v4 的 Node.js 20 弃用提示。

## 范围边界

- 没有改变玩家移动、跳跃、相机、表达脉冲、种子弹跳参数。
- 没有改变阿笑的学习机制、剧情文案或持久化里程碑。
- 本轮只验证同一角色实例的离场/重新入场；未来完整关卡切换仍应以场景实例销毁/重建作为明确边界，并单独验证场景服务引用。
- 变更只进入 `reconstructed/prototype-4.1-r-phase7-k`，不修改 `main`。
