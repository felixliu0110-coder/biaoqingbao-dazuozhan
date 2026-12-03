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

最近一次自动化验证：Godot 4.7.2 Stable，项目导入/全局类扫描通过；Input Lab 主场景无头实例化 5 帧通过；32 项逻辑断言通过、0 项失败。GitHub Actions：[Godot Input Validation run #6](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47133200031)。导入阶段会提示嵌套的 `prototype/godot-gate0/project.godot` 被根项目忽略，这是预期隔离行为，不是测试失败。

## 运行可视化触控测试场景

1. 在 Godot Project Manager 中打开仓库根目录项目。
2. 按 F5 运行 `scenes/input_lab.tscn`。
3. PC：按住左下摇杆区域并拖动，验证胶囊移动；在右侧空白区域按住拖动，验证相机观察；点击右下“跳跃”和“欢笑”。
4. Android：使用 Godot 4.7.2 Android Editor 打开根项目，运行场景，验证 Move + Look 双指并行，以及第三指点击 Jump。
5. 表达按钮的按住/松开/取消只反馈输入状态，不会创建正式游戏里的欢笑脉冲或改变世界。
6. Interact 默认隐藏；只有上层调用 `TouchControls.set_interact_available(true)` 时才出现，不会常驻占位。

此场景使用胶囊体和基础地面，只用于验证输入适配、HUD 命中区域、相机和移动桥接，不是正式角色/美术场景，也不替代真机 APK 测试。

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
