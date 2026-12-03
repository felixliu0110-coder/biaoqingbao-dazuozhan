# Gate 0 最小 3D 工程验证协议 v0.1

> 更新日期：2026-12-03  
> 状态：实验规格，未在真实 Android 设备执行。  
> 目标：用最小成本验证 Godot Android Editor 是否足以承担本项目首个 3D 原型。

## 1. 实验目的

本实验不验证完整游戏，也不验证最终画质。只回答五个问题：
1. Godot Android Editor 能否在实际手机上稳定创建、编辑、保存和重开工程？
2. 能否在手机端创建并运行真正的实时 3D 场景？
3. 能否从 Android 编辑器导出 APK，并安装、启动？
4. 能否在 APK 中完成触屏角色移动与第三人称摄像机控制？
5. 工程能否通过 Git 备份、恢复并再次导出？

任意关键问题失败，都先修复工具链，不进入正式内容生产。

## 2. 版本与设备基线

### 2.1 Godot 版本
- 优先从 Godot 官方 Android 下载页选择当前稳定版；本记录更新时官方页面列出的版本为 Godot 4.7.2。
- 实验必须记录完整版本号和构建渠道。
- 不混用不同版本编辑器、项目格式和导出模板。
- 项目脚本使用 GDScript，不使用 C#/Mono。
- 不使用依赖外部脚本编辑器的工作流。

官方 Android 下载页：https://godotengine.org/download/android/

### 2.2 手机最低要求与实际建议

Godot 稳定版系统要求给出的 Android 原生编辑器最低基线：
- Android 7.0（Compatibility）或 Android 9.0（Mobile / Forward+）；
- 编辑器最低 RAM 3 GB；
- Mobile 渲染器需要 Vulkan 1.0 兼容 GPU；
- Compatibility 渲染器需要 OpenGL ES 3.0；
- 编辑器和项目缓存基础占用约 200 MB，导出模板另需约 1.3 GB。

官方给出的手机端顺畅使用建议明显更高：
- Android 11；
- RAM 6 GB；
- 64 位 ARM 或 x86，至少 3 个性能核心；
- Mobile 渲染器支持 Vulkan 1.2；
- 约 1.5 GB 空间用于编辑器、工程、导出模板和缓存。

这些是官方参考基线，不代表满足最低要求就能舒适开发。编辑器与正在运行的游戏同时占用资源，因此本项目把“达到推荐档位”作为优先目标；低于推荐档位必须通过真实稳定性测试，不作纸面推断。

### 2.3 实验设备记录字段
- 手机品牌与完整型号；
- SoC / GPU（系统信息可查时记录）；
- Android 版本；
- 物理 RAM 与可用存储；
- Godot 版本；
- 渲染器；
- 是否连接蓝牙键盘/鼠标；
- 是否开启省电模式；
- 是否开启开发者选项中的 Don't keep activities（实验应关闭）。

## 3. 渲染器策略
- 第一轮优先尝试 Mobile 渲染器，但前提是设备满足 Vulkan 兼容要求。
- 若 Mobile 初始化失败，再单独测试 Compatibility；不能把两个渲染器的结果混成一条。
- Android Editor 官方明确指出 Forward+ 在编辑器内有严重性能问题，不作为本实验默认选项。
- 最终 APK 的渲染器也必须在目标设备单独验证。
- 不启用 SSAO、SSR、体积雾、复杂透明、动态高质量阴影和重型后处理。

## 4. 最小工程结构

工程名称：ExpressionWorld_Gate0

建议目录：
```text
ExpressionWorld_Gate0/
├── project.godot
├── scenes/
│   ├── main.tscn
│   └── player.tscn
├── scripts/
│   └── player_controller.gd
├── assets/
│   └── (empty in Gate 0)
└── README.md
```

首轮不安装第三方插件，不导入外部模型，不创建复杂资源目录。

## 5. 最小场景设计

### 5.1 Main 场景
根节点：Node3D

子节点：
- WorldEnvironment：使用简单默认环境，不加后处理；
- DirectionalLight3D：单一方向光；
- Ground：StaticBody3D + CollisionShape3D + MeshInstance3D；
- Player：实例化 Player 场景；
- DebugLabel：显示当前 FPS、玩家速度和地面状态（只在调试版本显示）。

地面尺寸建议 20m × 20m，使用简单 BoxMesh；不做森林、美术材质或远景。

### 5.2 Player 场景
根节点：CharacterBody3D

子节点：
- CollisionShape3D：CapsuleShape3D；
- Visual：简单 CapsuleMesh 或 BoxMesh 占位；
- CameraPivot：Node3D；
  - SpringArm3D；
    - Camera3D。

角色由 CharacterBody3D 统一结算移动与重力。禁止通过直接修改 Transform 绕过物理运动。

### 5.3 输入
- 第一阶段若编辑器支持，可先用屏幕虚拟摇杆和触控拖动镜头；
- 调试阶段允许键盘输入作为辅助，但不能以键盘通过代替触屏通过；
- 最终 APK 必须可仅用触屏完成移动、转向和镜头观察。

移动和镜头触控区域需要明确分离：左下区域移动，右侧区域镜头拖动；不加入跳跃、表达、交互按钮，避免在 Gate 0 同时引入多变量。

## 6. 实验步骤与验收

### G0-01：编辑器启动与工程创建
- 安装官方稳定版 Android Editor；
- 启动后完成权限检查；
- 创建空项目；
- 保存并关闭；
- 再次打开项目。

通过标准：项目可重复打开，无数据丢失、闪退或明显卡死。

### G0-02：3D 场景编辑
- 创建 Main 和 Player 两个场景；
- 放置地面、方向光、胶囊角色、摄像机；
- 保存并重开；
- 在编辑器内运行。

通过标准：场景可见、相机正常、角色与地面碰撞正常；编辑器不因基本 3D 视口操作持续失去响应。

### G0-03：脚本与运动
- 创建 GDScript；
- 实现基础方向移动、重力和地面检测；
- 加入简单的摄像机跟随；
- 保存并重开。

通过标准：脚本可编辑、解析无错误、角色能在 3D 场景移动；不能只用动画伪装位移。

### G0-04：触屏输入
- 加入左侧虚拟摇杆；
- 右侧触控拖动控制摄像机水平/垂直观察；
- 处理多指触点归属，摇杆触点不得同时驱动镜头；
- 测试松手、快速反向、屏幕边缘、系统手势区域。

通过标准：无需实体键盘即可移动和观察；无持续漂移、触点抢占或松手后输入残留。

### G0-05：Android 导出
Godot 官方说明：从 Android Editor 导出 Android 项目时，无论使用预构建 APK 还是 Gradle 构建，都不需要另外安装 OpenJDK 或 Android SDK；Gradle 自定义构建仍有额外步骤。

因此本实验优先使用最简单的预构建 APK 导出路径，不引入 Gradle 自定义构建。

通过标准：导出 APK 成功、APK 可安装、首次启动成功、退出后再次启动成功、运行时触控有效、无必须连接编辑器才能运行的依赖。

### G0-06：Git 备份与恢复
- 通过 Android Git 客户端/Termux 或已验证的 GitHub 工作流备份工程；
- 不提交导出缓存、临时文件和本地编辑器状态；
- 从远端恢复到独立目录；
- 再次打开工程并导出 APK。

通过标准：恢复后的工程可独立打开和重复导出。只有编辑器本地缓存中存在、无法从版本库恢复的内容，视为工程管理失败。

## 7. 性能与稳定性记录

在 APK 中测试，不在编辑器视口中代替真机测试。

记录：首次启动时间、场景加载时间、稳定运行 60 秒后的 FPS 与明显波动、卡顿/闪退/黑屏、连续运行 10 分钟的发热与降频、编辑器与游戏切换后是否丢失状态、后台切回表现、安装包体积。

Gate 0 只要求稳定完成基本交互，不以单次峰值 FPS 作为通过证据。帧率目标和低端机覆盖将在 Gate 1/后续性能测试中正式确定。

## 8. 失败分类

| 失败现象 | 归类 | 后续动作 |
|---|---|---|
| 编辑器无法安装/启动 | 设备兼容阻塞 | 检查 Android 版本、GPU、官方版本 |
| 编辑器频繁闪退/内存不足 | 手机开发能力不足 | 停止扩展，评估远程桌面 |
| 场景能编辑但无法导出 | 构建链路阻塞 | 先复现导出错误，不进入玩法制作 |
| APK 可安装但启动失败 | 运行时兼容问题 | 检查渲染器、设备日志与导出配置 |
| 触屏编辑效率不可接受 | 工具 UX 阻塞 | 评估键鼠辅助或远程桌面 |
| Git 恢复后工程损坏 | 工程可维护性阻塞 | 修正版本管理与资源同步 |
| APK 能运行但帧率明显不稳定 | 性能风险 | 降低场景复杂度，单独测渲染器 |

## 9. Gate 0 结论模板

每项只允许填写：通过 / 失败 / 阻塞 / 未测。
- [ ] G0-01 编辑器创建与重开
- [ ] G0-02 3D 场景编辑与运行
- [ ] G0-03 GDScript 与基础运动
- [ ] G0-04 触屏移动与镜头
- [ ] G0-05 APK 导出、安装、启动
- [ ] G0-06 Git 恢复与重复导出
- [ ] 10 分钟稳定性记录
- [ ] 设备与版本信息完整

最终结论：全部通过允许进入 Gate 1，但仍需完成 Gate 1 后才正式确认移动操控方案；任一关键项失败则不冻结 Godot，先评估远程桌面/桌面构建环境；设备低于推荐规格但满足最低规格时，只允许小规模灰盒验证，不承诺手机端长期制作效率。

## 10. 官方依据
- Godot Android Editor（稳定版）：https://docs.godotengine.org/en/4.7/tutorials/editor/using_the_android_editor.html
- Godot 系统要求（稳定版）：https://docs.godotengine.org/en/stable/about/system_requirements.html
- Godot Android 导出（最新文档，需注意版本差异）：https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_android.html
- Godot Android 官方下载页：https://godotengine.org/download/android/

## 11. 当前状态

本协议是待执行实验，不代表已安装编辑器、创建工程、导出 APK 或通过真机测试。

下一步必须先确认实际 Android 设备型号、系统版本、RAM 和可用存储，再判断是否值得启动手机端编辑器实验。