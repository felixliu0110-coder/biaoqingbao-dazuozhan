# InputAdapter / InputRouter 接口契约 v0.1

> 日期：2026-12-03
> 状态：接口设计基线；InputIntent / InputAdapter / InputRouter 首轮 GDScript 已交付；动态左下摇杆与触控隔离回归已加入；Godot 4.7.2 headless 全量自动化通过 785 项断言；Android 真机复测仍待执行。
> 适用引擎：Godot 4.7.2 Stable，GDScript，Android Mobile Renderer。
> 上位文档：`UNIFIED-PLAYER-CONTROL-AND-INPUT-ARCHITECTURE-v0.1.md`。
> 目标：定义设备输入如何安全、稳定地转换为平台无关语义动作。

## 0. 设计决定

InputAdapter 与 InputRouter 分离：

- InputAdapter 负责设备事件、触点 ID、触点捕获、控件归属、输入生命周期和设备坐标归一化。
- InputRouter 负责将适配后的输入转换为平台无关的语义动作，并分发给 CameraController、PlayerState、InteractionSystem、ExpressionSystem。
- 两者均不得直接修改 CharacterBody3D、CharacterMotor、种子、NPC 或关卡状态。
- 玩法模块不得读取屏幕坐标、触摸 ID、Control 节点或具体按钮节点。

首版采用显式 UI 控件区域，而不是全屏按坐标猜测按钮。视觉控件与输入区域可以分离，但每个触点必须有唯一归属。Move 使用左下动态触发区：按下时在触点附近显示临时摇杆，松开/取消立即隐藏。

## 1. 输入语义枚举

首版只定义以下动作：

| Action | 数据 | 生命周期 | 消费模块 |
|---|---|---|---|
| Move | Vector2，范围 [-1,1] | 持续，含零值释放 | PlayerState / CharacterMotor |
| Look | Vector2 delta，单位为归一化屏幕位移或弧度增量（二选一，首版统一归一化位移） | 每帧增量 | CameraController |
| Jump | pressed / released | 边沿事件 | PlayerState |
| Interact | pressed | 单次请求 | InteractionSystem |
| Expression | pressed / released / cancelled | 边沿/阶段事件 | ExpressionSystem |
| CancelAll | reason | 单次全局事件 | 所有输入消费者 |

暂不定义专用的种子、蘑菇、NPC、章节、弹跳、拾取等 InputAction。它们属于交互目标或世界对象行为，不属于玩家全局输入词汇。

## 2. 数据结构

### 2.1 InputIntent

平台无关输入消息使用统一字段：

```text
InputIntent
- action: InputAction
- phase: InputPhase
- vector2: Vector2
- sequence: int
- source: InputSource
- device_id: int
- pointer_id: int
- timestamp_usec: int
- cancel_reason: CancelReason
```

约束：

- sequence 在当前运行会话内严格递增；每条新语义消息分配新序号。
- vector2 只用于 Move / Look；其他动作必须为 Vector2.ZERO。
- pointer_id 对非触屏来源使用 -1。
- timestamp_usec 仅用于诊断/输入排序，不作为游戏进度或存档时间。
- CancelAll 必须说明原因；普通松手不能伪装为失焦取消。
- 所有 CANCEL 阶段都必须携带合法 CancelReason；普通 END 的 cancel_reason 必须为 NONE。
- Move / Look 的 END 与 CANCEL 必须输出 Vector2.ZERO，防止终止边沿携带残余方向或视角增量。
- CANCEL_ALL 必须由 SYSTEM 来源发出，pointer_id 使用 INVALID_POINTER_ID。
- 结构体可在 Godot 实现阶段使用 RefCounted、Resource 或 Dictionary；实现前统一选择一种，禁止模块各自发明不同字段。

### 2.2 枚举建议

```gdscript
enum InputAction {
    MOVE,
    LOOK,
    JUMP,
    INTERACT,
    EXPRESSION,
    CANCEL_ALL
}

enum InputPhase {
    BEGIN,
    UPDATE,
    END,
    CANCEL
}

enum InputSource {
    TOUCH,
    MOUSE,
    KEYBOARD,
    GAMEPAD
}

enum CancelReason {
    NONE,
    FOCUS_LOST,
    APP_PAUSED,
    VIEWPORT_RESIZED,
    TOUCH_CANCELLED,
    SCENE_CHANGED,
    UI_MODAL_OPENED,
    INPUT_DISABLED
}
```

枚举整数值不是持久化数据，不得写入存档。

## 3. 触点归属与捕获

### 3.1 核心规则

每个触点在 BEGIN 时确定唯一 owner，并保持到 END/CANCEL：

```text
pointer_id -> {
    owner: MOVE | LOOK | JUMP | INTERACT | EXPRESSION | UI_OTHER
    start_position
    last_position
    start_sequence
}
```

- 已捕获触点不能因滑出原控件、跨越其他控件或移动到屏幕另一侧而改变 owner。
- 只有拥有该 pointer_id 的控件可以更新或结束该触点。
- 未知 pointer_id 的拖动/抬起事件忽略并记录诊断，不得猜测归属。
- 同一 pointer_id 重复 BEGIN 时，先取消旧记录再建立新记录，防止残留。
- END 与 CANCEL 都必须释放归属；CANCEL 还必须向消费者发送取消语义。
- 每个控件对同类输入的并发数量需明确限制；首版 Move 最多 1 个、Look 最多 1 个、Jump/Interact/Expression 各最多 1 个有效触点。
- 多个不同 owner 可以并行，例如 Move + Look + Jump。
- 同一 owner 不允许两个触点争夺同一个摇杆或表达按钮。

### 3.2 区域优先级

触点 BEGIN 时的命中优先级：

1. 系统模态 UI（暂停菜单、对话选择、设置等）。
2. 显式动作按钮（Jump / Interact / Expression）。
3. 左侧 Move 区。
4. 右侧 Look 区。
5. 其他 UI 或忽略。

任何已被显式 UI 控件捕获的触点不能同时进入 Look。

### 3.3 左侧虚拟摇杆

- 摇杆区域位于屏幕左下安全区。
- 触点按下时确定摇杆中心：采用动态中心摇杆，触点在屏幕左下区域内任意允许位置按下，摇杆底盘以该触点为中心出现。
- MOVE 触发区限定在屏幕左下：排除左上区域、右侧 LOOK 区和右侧动作按钮；动态底盘须保持在屏幕边缘内。
- 无 MOVE 触点时摇杆完全隐藏；BEGIN 显示、UPDATE 跟随摇杆帽、END/CANCEL 隐藏并清零。
- 摇杆中心在 BEGIN 时固定，拖动期间不跟随手指平移；只有摇杆帽随手指偏移，超过半径时 clamp。
- 输出向量必须 clamp 长度到 1。
- 设定死区；死区内输出 Vector2.ZERO。
- 拖动更新 Move；松开/取消立即输出零向量。
- 摇杆输入只表达二维平面移动意图，不包含垂直轴。
- 摇杆视觉回弹与输入数值分开；动画不能延迟或修改输入事实。

### 3.4 右侧 Look 区

- 右侧剩余的大面积自由区域作为 Look 区，排除 Jump / Expression / Interact 等显式按钮的命中区域。
- Look BEGIN 只建立触点捕获，不立即旋转镜头。
- Look UPDATE 发送相邻采样点的 delta，不发送累计屏幕绝对坐标。
- Look END/CANCEL 发送零增量/结束通知，不能产生惯性甩镜头，除非未来单独设计并测试。
- 触点跨过动作按钮时仍属于 Look，不触发按钮。
- 单指 Look 与 Move 必须并行。
- Look delta 需按 viewport 尺寸归一化，避免不同分辨率相同手指距离产生完全不同旋转量。

## 4. 按钮行为契约

### 4.1 Jump

- 按下产生一次 Jump BEGIN。
- 抬起产生 Jump END。
- PlayerState 决定是否允许跳跃；InputRouter 不判断 grounded。
- 首版是否支持长按跳跃高度差由 CharacterMotor/PlayerState 规格决定；在未决定前，抬起不能自动触发第二次跳跃。
- 快速点击不得因渲染帧漏采样而丢失；需要将边沿事件排队到下一个物理 tick，并有明确过期策略。

### 4.2 Interact

- 只发送一次按下请求，不因长按重复触发。
- 点击开始时 InteractionSystem 提供/锁定候选目标版本或 target handle。
- 执行前必须重新验证目标仍有效、仍可交互且未超出规则范围。
- 目标在按下与结算之间失效时返回拒绝；不得将同一次点击转移到另一个目标。
- 对话/拾取/机关的差异由目标能力接口处理，不改变按钮基本语义。

### 4.3 Expression

- BEGIN 代表开始当前装备表达；END 代表正常释放；CANCEL 代表取消且不产生世界效果。
- 是否蓄力由当前表达配置决定；InputRouter 不规定所有表达必须蓄力。
- 失焦、暂停、场景切换、输入禁用、模态 UI 打开时，未完成表达必须 CANCEL，不得自动 END。
- 只有 ExpressionSystem 判定动作许可后，才创建 pulse token 或其他世界效果 token。
- 切换表达属于表达选择 UI，不得与同一次表达释放共用一个含糊点击。

## 5. InputRouter 分发规则

InputRouter 将输入映射为明确接口：

| 输入 | 目标接口 | 禁止事项 |
|---|---|---|
| Move | PlayerState.submit_move_intent(vector, sequence) | 不直接设置 velocity/global_position |
| Look | CameraController.add_look_delta(delta, sequence) | 不直接旋转 Player 或 Motor |
| Jump BEGIN | PlayerState.request_jump(sequence) | 不检查 is_on_floor 并自行决定成功 |
| Interact BEGIN | InteractionSystem.request_interaction(sequence) | 不直接调用具体 NPC/机关方法 |
| Expression BEGIN/END/CANCEL | ExpressionSystem 对应方法 | 不直接调用 Resolver/Seed |
| CancelAll | 各消费者的 cancel_input(reason) | 不把取消解释成普通松手/释放 |

如果目标节点尚未就绪或已释放，输入必须安全拒绝并产生诊断；不得访问悬空引用。

## 6. 与物理帧的边界

- 输入采样可以发生在渲染帧。
- Move 保存最新有效值，在物理 tick 被消费；抬起后必须在下一个物理 tick 清零。
- Jump/Interact/Expression 是边沿事件，使用有序队列或单次 pending request，不可只存 bool 后被同帧多次覆盖。
- 每条离散动作有 sequence 和 TTL/有效期；过期后丢弃并记录原因。
- MotorSnapshot 只描述已完成物理 tick 的事实。
- 输入事件本身不是事实，不能推进 LevelFlow 或写存档。
- 外部冲量、跳跃和重生的先后顺序由 PlayerState/CharacterMotor 合同决定，InputRouter 不参与物理仲裁。

## 7. 生命周期与取消

以下任一情况必须触发 CancelAll：

- 应用失焦、进入后台或暂停；
- 场景切换或玩家被销毁；
- 暂停菜单/阻塞式模态 UI 打开；
- 输入系统被显式禁用；
- Viewport 尺寸/方向变化导致活动控件坐标映射失效；
- 触点系统报告取消；
- 控件 owner 被移除或失效。

CancelAll 的确定性顺序：

1. 标记输入系统进入 cancelling，阻止新 BEGIN；
2. 向 ExpressionSystem 发送 CANCEL；
3. 向 InteractionSystem 发送取消（若交互支持取消）；
4. 向 PlayerState 发送 Move=ZERO、Jump pending 清理；
5. 向 CameraController 发送 Look=ZERO/结束；
6. 清空所有 pointer owner；
7. 解除 cancelling，只有在系统重新获得焦点且场景允许输入后才恢复。

普通按钮 END 与 CancelAll 必须区分。绝不能在失焦时将 Expression END 发送出去。

## 8. 键鼠与手柄映射

同一语义动作允许多个设备来源：

| 语义动作 | 键鼠默认映射（可调整） | 手柄默认映射（可调整） |
|---|---|---|
| Move | WASD | 左摇杆 |
| Look | 鼠标移动（按住观察键或按项目设置） | 右摇杆 |
| Jump | Space | South / A |
| Interact | E | West / X |
| Expression | 鼠标侧键或可配置键 | Shoulder / Trigger（待体验决定） |

这些映射只是桌面调试默认值，不是最终平台配置。设备来源不同，但 PlayerState、CameraController、InteractionSystem、ExpressionSystem 接收同样的语义动作。

多个设备同时输入 Move 时，首版采用最近开始的有效来源接管，旧来源释放不能清除新来源的值；更简单的首版替代方案是检测到第二来源时拒绝并记录。实现时必须选定一种，不允许随机覆盖。建议首版采用“单一 Move owner，最近 BEGIN 接管，旧 owner END 不清零新 owner”。

## 9. 推荐 Godot 场景结构

```text
GameRoot
├── World
├── Player
│   ├── CharacterMotor
│   ├── CameraPivot
│   │   └── Camera3D
│   └── PlayerState
├── InputSystem (Node)
│   ├── InputAdapter (Node)
│   └── InputRouter (Node)
└── HUD (CanvasLayer)
    └── TouchControls (Control)
        ├── MoveZone (Control)
        ├── LookZone (Control)
        ├── JumpButton (Control)
        ├── InteractButton (Control)
        └── ExpressionButton (Control)
```

说明：
- 这是职责示意，不是要求必须按此节点树原样实现。
- MoveZone、LookZone、按钮的可视外观由 Presenter/Theme 管理。
- 触控命中区域要覆盖可视控件的真实可点击范围，但不能覆盖主要观察区域。
- 桌面调试输入不依赖 HUD 可见与否。

## 10. Godot 4.7.2 实现注意事项

- 触屏输入以 `InputEventScreenTouch` 的 index 作为活动触点标识；实现时需确认 Godot 4.7.2 Android 真机上 index 生命周期与取消行为。
- 触屏拖动使用 `InputEventScreenDrag`；鼠标拖动使用独立来源 ID，不能与 touch index 混淆。
- GUI 输入消费应避免同一事件同时被父子 Control 和全局 _input 重复处理。
- 如果采用 Control._gui_input，明确 mouse_filter 和事件 accept 规则；如果采用 Node._input，必须自行实现命中测试与 UI 遮挡优先级。不得两种路径同时重复派发。
- Viewport stretch、safe area、屏幕旋转和高 DPI 下坐标映射必须真机测试。
- 不要把 InputEvent 的对象引用保存到下一帧；只保存已归一化的字段。
- 运行时断开信号/节点释放时必须清理 pointer map。

## 11. 验收测试

### 11.1 纯逻辑测试

| ID | 输入 | 预期 |
|---|---|---|
| IA-01 | Move BEGIN/UPDATE/END | 正确更新并最终清零 |
| IA-02 | Look BEGIN/UPDATE/END | 只输出增量，结束后无残留 |
| IA-03 | pointer 1 Look，滑过 Jump 区 | 仍为 Look，不触发 Jump |
| IA-04 | pointer 1 Move + pointer 2 Look | 两者并行 |
| IA-05 | Move + Look + Jump 三指 | 三者并行，owner 不串线 |
| IA-06 | 相同 pointer 重复 BEGIN | 旧 owner 取消，新 owner 唯一 |
| IA-07 | 未知 pointer END | 安全忽略，不清理其他 pointer |
| IA-08 | FocusLost 时 Expression 正在 BEGIN | 发送 CANCEL，不发送 END |
| IA-09 | SceneChanged 时摇杆仍按住 | Move 清零、owner 清空 |
| IA-10 | Viewport resize 时 Look 活动 | CancelAll，重新开始捕获 |
| IA-11 | Interact 目标按下后失效 | 拒绝，不转移目标 |
| IA-12 | Jump 快速点按 | 离散请求不丢失、不重复 |
| IA-13 | Move 同时来自触屏与键盘 | 按选定接管规则确定性输出 |
| IA-14 | 模态 UI 打开 | 游戏输入停止，已有输入全部取消 |

### 11.2 引擎/设备测试

- Godot Editor 鼠标拖动和键盘映射；
- Android 单指摇杆；
- Android 单指 Look；
- Android Move + Look 双指并行；
- Android Move + Look + Jump 三指并行；
- 表达按住后应用切后台，恢复时不释放表达；
- 打开暂停菜单时无残留移动；
- 屏幕旋转/Viewport resize 后输入不漂移；
- 触摸边缘手势不误触；
- 低帧率下 Jump/Interact 边沿不丢失。

桌面测试不能替代 Android 真机测试；模拟器测试不能替代目标设备真机测试。

## 12. 实现顺序与未决项

### 12.1 InputAdapter 首轮实现决策

首轮采用集中式 Node._input + 显式 Control 区域注册，不同时使用 Control._gui_input 处理同一批游戏触控事件：

- HUD 创建后，将 MoveZone、LookZone、JumpButton、InteractButton、ExpressionButton 注册到 InputAdapter。
- 暂停/对话等模态 UI 注册为 capture_only 区域，并使用高于游戏控件的 priority。
- InputAdapter 在 BEGIN 时按 priority 命中一个 Control，并将 pointer owner 固定到 END/CANCEL。
- 命中测试通过 Control.get_global_transform_with_canvas() 的逆变换将 Viewport 坐标转换为 Control 本地坐标；区域旋转/倾斜暂不作为首版支持目标。
- 普通游戏动作区域的已捕获事件由 InputAdapter 标记为 handled，避免同一事件再进入 GUI 控件造成重复派发。capture_only 模态区域只阻断玩法路由，不标记 handled，让暂停菜单/对话面板自己的 GUI 控件继续接收事件。游戏 HUD 的触控控件应作为视觉/命中区域，不再额外连接会触发玩法的 gui_input 回调。
- Move 使用注册的 MoveZone 本地坐标计算摇杆向量；Look 使用 InputEventScreenDrag.screen_relative / InputEventMouseMotion.screen_relative，再按窗口尺寸归一化。
- 屏幕触控与鼠标模拟触控按 InputEvent.DEVICE_ID_EMULATION 去重；键盘和手柄不在本版 InputAdapter 内处理，后续由独立设备适配器转换为相同 InputIntent。
- 每种语义动作首版最多一个有效 owner；第二个同类触点会被捕获并阻止穿透，但不抢占现有 owner。
- Interact 只在 BEGIN 发出一次请求，不在 END 重复派发；Jump 与 Expression 保留完整 BEGIN/END/CANCEL 生命周期。
- Viewport 尺寸变化时取消所有活动触点；场景切换、模态 UI、暂停和显式禁用仍由上层调用 CancelAll。

以上是代码实现选择，不代表已经通过 Godot 解析或设备验证。

### 12.2 InputRouter 首轮分发决策

- InputRouter 只接收 InputIntent，不读取设备事件、触点 ID 或屏幕坐标。
- Move 采用 latest-value：同一物理帧收到多个更新时保留最新方向，在下一个 physics tick 发出 move_intent_changed；END/CANCEL 必须将方向归零。
- Look 采用 delta 累加：渲染帧内累加所有 LOOK UPDATE，在下一个 process 帧合并发出，不使用累计绝对坐标。
- Jump、Interact、Expression 是有序离散事件，进入队列并在下一个 physics tick 按 sequence 顺序分发，避免快速点击被 bool 覆盖。
- Interact 仅接受 BEGIN；Jump 与 Expression 保留 BEGIN/END/CANCEL。
- CANCEL_ALL 先处理已被消费者接收的 Jump/Expression 活动手势：优先分发队列中对应的 END/CANCEL。随后清除没有终止边沿的内部活动追踪，由 cancel_all_requested(reason) 作为这些消费者的权威全局取消通道；不得伪造新的 InputIntent sequence。最后丢弃尚未开始执行的 BEGIN、Interact 请求及其他待处理事件，清空 Look 累积量并安排 Move 归零。不得因清空队列而吞掉已开始表达的显式 CANCEL。
- 离散事件队列首版上限为 64；溢出会产生诊断并拒绝新事件。队列年龄 TTL 尚未冻结，必须通过低帧率与暂停恢复测试后再确定，不能臆造阈值。

以上是首轮实现决策，不代表已接入 PlayerState、CameraController、InteractionSystem 或 ExpressionSystem。

### 12.3 当前实现补充

- TouchControls 已改为左下动态摇杆：无触点时隐藏；左下 MOVE 区域 BEGIN 时显示，END/CANCEL 时隐藏。
- InputAdapter 在 pointer BEGIN 时锁定 MOVE/LOOK owner；动态 MOVE 只根据原始触点位置计算 Move 向量，拖入右侧区域也不改变 owner。
- MOVE 与 LOOK 可以由不同触点并行；同一动作仍只允许一个有效 owner。
- 动态摇杆底盘位置通过 Viewport 坐标映射到 HUD Canvas 坐标，向量计算则在 MoveZone 本地坐标中完成。
- Godot 自动化回归已增加动态中心、左右输入隔离和横屏触发区边界断言；Android 真机的输入串线现象仍需复测，不能仅凭 headless 测试宣告修复。

### 12.4 当前未决项

- 离散动作队列的最大年龄/TTL，由低帧率与暂停恢复测试确定。
- 键盘和手柄映射由后续独立设备适配器转换，不允许玩法模块直接读取设备事件。
- Look 灵敏度的最终倍率由 Android 真机测试决定。

## 13. 实现顺序

1. 实现 InputIntent、InputAdapter 与 InputRouter。
2. 建立触控 HUD 区域并注册到 InputAdapter。
3. 接入 CameraController 与 PlayerState。
4. 再接入 InteractionSystem、ExpressionSystem。
5. 验证多指并行、失焦取消、低帧率离散事件与暂停恢复。
6. 完成 Godot 4.7.2 解析、桌面测试、Android 导出和目标手机测试。

### 状态声明

本文件定义接口与验收规则。当前 InputIntent / InputAdapter / InputRouter 已交付首轮 GDScript；Godot 4.7.2 Stable headless 导入/全局类注册、首关与 Input Lab 场景实例化均通过。当前自动化结果：InputRouter 41/41、TouchControls Layout 49/49、Player Runtime 79/79、Seed Bounce 483/483、First Encounter 73/73、Completion Zone 18/18、Progress Repository 30/30、LevelFlow Save 25/25，合计 798/798。方向回归提交 `f16a0938ed4190f651a4db7ab6baca5f498edaf0` 对应 Run `47264520393`；桌面 GUI、Android 导出和目标手机方向复测仍未完成。正式输入系统必须完成这些设备阶段后，才可标记整体通过。


## 14. TETHER 持续行动输入扩展（2026-12-05）

首版持续连接输入新增独立 `InputIntent.Action.TETHER`，不复用 EXPRESSION：

- InputAdapter 接受 TETHER 区域，仍按 BEGIN 时的 pointer/action owner 锁定归属；松开产生 END，触控取消/区域注销产生带原因 CANCEL。
- InputRouter 将 TETHER 纳入离散活动生命周期，发出独立 `tether_phase_received`；不影响欢笑 `expression_phase_received`。
- 队列容量现为软上限：容量满时拒绝新 BEGIN/普通离散事件，但保留 END/CANCEL，防止按住式动作无法结束。终止边沿可能使队列暂时超过配置容量。
- PlayerInputBridge 支持可选 `tether_session_controller_path`，向其转发 `handle_tether_intent`，全局取消时转发 `cancel_input`。
- TouchControls 通过 `set_tether_mode(enabled)` 在同一能力按钮切换 EXPRESSION/TETHER；切换先注销旧 region，确保活动 pointer 收到 CANCEL。

本轮 Godot 4.7.2 CI 正在验证上述代码与现有全套回归。持续会话、目标解析、张力快照仍未实现；该扩展不代表喜爱能力已可在游戏中实际连接物体。


## 15. TETHER 当前实现验收（2026-12-05）

当前 TETHER 已不止是输入占位：`TetherTargetHandle`、`TetherTargetResolver`、`TetherSnapshot` 与 `TetherSessionController` 已进入运行时代码。控制器按 Motor `snapshot_updated` 生成只读张力快照；END/CANCEL 和全局取消保证会话结束并清零张力。

Godot 4.7.2 Stable CI Run `47461162316`：InputRouter 55/55、TetherTargetResolver 14/14、TetherSessionController 15/15；完整现有回归 918 assertions passed，0 failed。尚未将控制器配置进正式玩家场景，也没有正式环境锚点节点或 Android 真机牵念验收。详见[持续连接运行时契约](TETHER-SUSTAINED-ACTION-RUNTIME-CONTRACT-v0.1.md)。


## 16. TETHER 运行时集成验证（2026-12-05）

新增 `TetherableAnchor` 环境端点组件，支持稳定 ID、可选独立连接点、busy/enabled 状态和 resolver generation 注册/注销。新增 `scenes/player_runtime_lab.tscn` 专用接线：TETHER 经 InputRouter → PlayerInputBridge → TetherSessionController → TetherTargetResolver → TetherableAnchor 完成 BEGIN/END 闭环。

CI Run `47461595255` completed / success：InputRouter 55/55、Resolver 14/14、SessionController 15/15、Anchor 5/5、Runtime Lab 集成 7/7；全套 930 assertions passed，0 failed。该验证只证明运行时管线和独立验证场景成立；第一章正式关卡/小怂遭遇尚未接入，Android 真机触控尚未验收。
