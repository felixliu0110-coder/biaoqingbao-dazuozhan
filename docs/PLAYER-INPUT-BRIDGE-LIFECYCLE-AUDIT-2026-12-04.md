# PlayerInputBridge 场景生命周期审查（2026-12-04）

## 问题发现

`PlayerInputBridge` 原先只在 `_ready()` 中连接 `InputRouter` 的六类信号，没有对应的 `_exit_tree()` 断开逻辑。

风险：
- Bridge 节点仅从场景树移除、但实例仍存活时，Router 仍可能向它发送输入。
- 节点重新加入场景树时，`_ready()` 不会默认再次执行，因此不能依靠原有初始化代码重新连接。
- 若离场时 Router 尚有待处理 MOVE / LOOK / 离散动作，旧输入可能越过 Bridge 的离场边界，在后续重新连接后被消费。

## 修复

文件：`scripts/player/player_input_bridge.gd`

1. 将 Router 六类信号接线集中到 `_connect_router_signals()`，每条连接先检查 `is_connected()`。
2. 新增 `_disconnect_router_signals()`，在 `_exit_tree()` 对称断开所有 Router 信号。
3. Bridge 离场时优先调用 `InputRouter.reset_router(INPUT_DISABLED)`，清空待处理输入、取消离散动作，并通过仍然连接的 CancelAll 路径清理玩家、相机、交互和表达输入；随后断开信号。
4. 使用 `_has_completed_ready` 识别已经初始化过的节点实例。后续重新进入场景树时，延迟重新解析 NodePath、重新绑定 PlayerState / Motor 与 Camera，并恢复 Router 信号订阅。
5. 保留首次 `_ready()` 初始化路径；`PlayerState.bind_runtime()` 本身具备旧 Motor 解绑和重复连接保护。

## 回归测试

文件：`tests/player/player_runtime_test.gd`

通过真实节点树操作验证：

- Bridge 离场时 Router 信号断开；
- 离场后 Router 发出的 MOVE 不再改变 Motor；
- Bridge 重新进入后恢复 Router 信号订阅；
- 后续 MOVE 能重新到达 Motor；
- 等待实际物理 tick 后确认输入被消费，不以同步调用代替异步路由验证。

## 验证

- Godot：4.7.2 Stable。
- GitHub Actions Run：[`47293646761`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47293646761)。
- 状态：completed / success。
- Player runtime：83 passed，0 failed。
- 全部自动化：**833 assertions passed，0 failed**。
- 其余 InputRouter、触控布局、种子弹跳、首关场景、完成区、进度仓库、LevelFlow 保存事务与跨进程读写步骤全部通过。
- 日志未发现 ObjectDB / 实例资源泄漏或 Godot ERROR。保留的非阻塞提示为 Gate 0 子工程被忽略，以及 GitHub Actions checkout Node.js 20 弃用提醒。

## 范围边界

- 没有修改移动、跳跃、相机、表达脉冲或种子弹跳参数。
- 未改变 InputRouter 的全局序列单调性契约。
- 本轮验证 Bridge 自身离场/重新入场；完整关卡切换时各系统实例的创建/销毁仍需遵循场景所有权边界。
- 变更仅进入 `reconstructed/prototype-4.1-r-phase7-k`，不修改 `main`。
