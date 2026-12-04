# 输入管线场景生命周期审查（2026-12-04）

## 审查范围

本轮继续沿输入链路向设备侧追踪：

`InputAdapter → InputRouter → PlayerInputBridge → PlayerState / CharacterMotor`

## 发现与修复

### 1. InputRouter 离场后仍订阅 InputAdapter

原实现只在 `_ready()` 连接 `InputAdapter.intent_emitted`，没有在 `_exit_tree()` 断开。节点离场但实例仍存活时，仍会收到设备事件；重新入场时 `_ready()` 不会默认重跑，也就无法可靠恢复订阅。

修复文件：`scripts/input/input_router.gd`

- 提取 `_bind_adapter()`，连接前检查 `is_connected()`。
- 新增 `_exit_tree()`：先让 Adapter 取消所有捕获指针并发出 CancelAll，再断开信号。
- 重新进入场景树时，通过已完成 Ready 标记与 deferred 绑定重新解析 Adapter 并恢复连接。
- 避免对同一次离场重复发出 Router CancelAll。

### 2. InputAdapter 离场后仍订阅 Viewport.size_changed

原实现只在 `_ready()` 连接 Viewport 尺寸变化信号。Adapter 离场后仍可能收到 Viewport 回调；重新进入时 `_ready()` 不会再次执行，尺寸变化取消机制也不会恢复。

修复文件：`scripts/input/input_adapter.gd`

- 保存当前 Viewport 引用。
- 离场时取消所有活动指针，并断开 `size_changed`。
- 重新进入时延迟重新绑定当前 Viewport，刷新当前尺寸基线，并防止重复连接。

## 自动化回归

文件：`tests/player/player_runtime_test.gd`

新增真实节点树生命周期测试：

- InputRouter 离场时断开 Adapter 信号。
- 离场期间 Adapter 发出的输入不被 Router 接收。
- Router 重新入场后恢复订阅，并把新输入送达玩家。
- InputAdapter 离场时断开 Viewport 尺寸信号。
- InputAdapter 重新入场后恢复 Viewport 尺寸信号。

此前同一轮还验证 PlayerInputBridge 离场清理待处理输入、断开 Router 信号，并在重新入场后恢复路由。

## 验证

- Godot：4.7.2 Stable。
- GitHub Actions Run：[`47294460233`](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47294460233)。
- 状态：completed / success。
- Player runtime：89 passed，0 failed。
- 全部自动化：**839 assertions passed，0 failed**。
- InputRouter：41/41；触控布局：49/49；种子弹跳：483/483；首关场景：84/84；完成区：18/18；进度仓库：30/30；LevelFlow 保存事务：25/25；其余跨进程存档步骤通过。
- 日志未发现 ObjectDB / 实例资源泄漏或 Godot ERROR。非阻塞提示仍为 Gate 0 子工程被忽略及 GitHub Actions checkout Node.js 20 弃用提醒。

## 范围边界

- 没有修改摇杆、移动、跳跃、镜头、表达脉冲或种子弹跳参数。
- 没有改变输入事件的全局序列单调性规则。
- 本轮测试覆盖 Adapter、Router、Bridge 单独离场与重新入场；未来完整场景销毁/重建仍需以新场景实例为边界，不应跨场景复用旧输入对象引用。
- 变更仅提交至 `reconstructed/prototype-4.1-r-phase7-k`，不修改 `main`。
