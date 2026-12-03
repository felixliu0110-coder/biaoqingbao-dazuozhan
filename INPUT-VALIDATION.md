# 表情包大作战 — 输入系统验证

此仓库根目录的 `project.godot` 是**输入系统逻辑验证工程**，不是正式 3D 游戏工程，也不是 `prototype/godot-gate0` 的替代品。

## 运行输入路由逻辑测试

使用 Godot 4.7.2 Stable：

1. 在 Godot Project Manager 中导入仓库根目录。
2. 首次导入完成后，打开项目。
3. 在终端运行：

```powershell
& "D:\Projects\biaoqingbao-dazuozhan\engines\Godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\Projects\biaoqingbao-dazuozhan\project\biaoqingbao-dazuozhan-reconstructed-prototype-4.1-r-phase7-k" --script "res://tests/input/input_router_test.gd"
```

如果本机 Godot 控制台程序名称或项目路径不同，请替换为实际路径。

测试脚本会输出每项 PASS/FAIL，并以退出码 0/1 结束。第一次运行若提示全局 class 未注册，先在 Godot Editor 中打开根项目并等待导入扫描完成，再运行命令。

最近一次自动化验证：Godot 4.7.2 Stable，32 项断言通过、0 项失败。GitHub Actions：[Godot Input Validation run #2](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47132467969)。导入阶段会提示嵌套的 `prototype/godot-gate0/project.godot` 被根项目忽略，这是预期隔离行为，不是测试失败。

## 当前测试范围

- CANCEL 必须携带合法取消原因；非触屏来源使用统一 pointer_id 哨兵值
- 活动表达收到全局取消时，CANCEL 不被队列清理吞掉
- 活动跳跃收到全局取消时，CANCEL 不被队列清理吞掉
- 缺少终止事件时，Router 清除内部活动追踪并通过 cancel_all_requested 通知消费者
- 尚未开始处理的 BEGIN/CANCEL 不产生世界效果
- 已完成的 END 不会被改写为 CANCEL
- 全局取消会丢弃尚未执行的 Interact
- Move 在全局取消后归零
- Look 累积量在全局取消后清空
- 拖动跨越其他输入区域时，触点 owner 不改变
- 不同触点可以并行持有 Move 与 Look
- 同一 Action 的第二个触点不能抢占已有 owner
- 输入区域被销毁/注销时，活动 owner 收到 OWNER_REMOVED 取消

## 项目边界

- `scripts/input/` 是当前输入系统脚本源文件。
- `tests/input/` 是无图形界面的逻辑测试。
- `prototype/godot-gate0/` 继续保留为独立、已做过设备 smoke test 的旧 Gate 0 工程，不在本轮修改。
- 本测试通过不代表 Android 触屏、HUD 命中区域或正式游戏场景已经通过。
