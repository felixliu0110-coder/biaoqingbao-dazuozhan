# Android-first 开发路线与 ENG-00 执行计划 v0.1

> 日期：2026-12-04  
> 状态：Android-first 路线已确定；首关核心路线、完成状态 APK 冷启动恢复已获用户真机通过；失败/越界恢复自动化通过但 Android 真机待验；最新 HEAD 手机干净恢复、性能/温度采样待验。ENG-00J 尚未准入。  
> 适用设备：iQOO 13 / Android 16。  
> 本文件优先于旧文档中“必须先恢复 Windows PC / 必须先完成桌面编辑器验证”的执行安排；不改变产品方向、引擎选择或核心玩法契约。

## 1. 当前执行决策

项目按 **手机优先（Android-first）** 推进，不把 Windows PC、桌面 Godot、Android Studio、JDK、Android SDK 或 NDK 设为当前开工前置条件。

- 唯一生产引擎：Godot 4.7.2 Stable。
- 当前编辑与设备验收环境：Godot Android Editor 4.7.2 Stable + iQOO 13。
- 脚本语言：GDScript；不使用 C#/Mono。
- 渲染：Mobile Renderer；不使用 Forward+ 作为 Android 首版目标。
- Android 首轮构建：优先使用 Android Editor 的预构建模板、非 Gradle APK 导出路径。
- 版本控制：GitHub 工作分支为唯一代码基线；助手负责代码审查、文件修改、提交、回读和 CI，用户不需要在手机上手工拼接大量代码。
- 桌面开发环境不是当前进度前置条件。若未来确实出现 Android Editor 无法处理的技术阻断，再单独评估远程/桌面构建，不预先要求用户安装整套桌面工具链。

## 2. 官方能力与限制

依据 Godot 4.7 官方文档：

1. Android Editor 可在 Android 设备上创建、开发和导出 2D/3D 项目。
2. 从 Android Editor 导出 Android 项目，不需要另行安装 OpenJDK 或 Android SDK。
3. 使用 Gradle 构建时才需要额外配置 Godot Android Build Environment（GABE）；本项目当前优先避开 Gradle。
4. Android Editor 仍处于 early access，手机 UI 未充分适配；官方建议连接蓝牙键盘和鼠标以改善效率。
5. Android Editor 不支持 C#/Mono，也不支持外部脚本编辑器；Forward+ 在 Android 上不推荐。
6. 启用 Android 开发者选项中的 “Don't keep activities” 会影响 Android Editor 恢复，验证时不得主动开启该选项。

官方资料：
- Android Editor：https://docs.godotengine.org/en/4.7/tutorials/editor/using_the_android_editor.html
- Android 导出：https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html
- Gradle 构建：https://docs.godotengine.org/en/4.7/tutorials/export/android_gradle_build.html

## 3. 仓库现状与证据边界

当前工作分支包含根目录 Godot 工程与以下技术验证内容：

- 默认主场景：`scenes/first_encounter_graybox.tscn`，是第三人称首关技术灰盒集成场景。
- 输入验证场景：`scenes/input_lab.tscn`。
- 玩家运行时验证场景：`scenes/player_runtime_lab.tscn`。
- 已有 CharacterMotor、PlayerState、CameraController、InputAdapter/Router、欢笑表达、目标解析、共振种子、受控弹跳、阿笑、检查点、完成区和本地存档的技术实现。
- 当前 Godot 4.7.2 Stable 自动化回归：Run `47269291558`，**815/815 断言通过**；控制与首关相关分项见第 12–14 节。
- 历史 GitHub Actions：Run `47251041013`，Godot 4.7.2 Stable，768/768 自动化断言通过；其中新增横屏触控布局测试 33/33。

这些内容属于**技术灰盒与自动化验证资产**，不等于已经完成正式美术、正式关卡体验、完整第一章或 Android 真机验收。此前 Godot 4.8 RC1 的 Gate 0 最小工程 APK 证据，只适用于当时的独立最小工程和 4.8 RC1；不能替代当前分支、Godot 4.7.2 Stable 的实机验证。

## 4. 手机端 ENG-00 验收顺序

| 阶段 | 验收内容 | 当前状态 |
|---|---|---|
| ENG-00A | iQOO 13 上确认 Godot Android Editor 精确版本为 4.7.2 Stable，并可正常启动 | 用户已在目标设备使用 4.7.2 Stable；通过 |
| ENG-00B | 从当前 GitHub 工作分支取得工程，导入根目录 `project.godot`，完成资源导入与关闭/重开 | 首次工程导入与运行已完成；从最新 HEAD 干净恢复仍待测 |
| ENG-00C | 打开默认首关灰盒，确认无脚本/资源错误并可在编辑器内运行 | CI 场景实例化通过；目标设备 APK 首关运行与核心路线通过 |
| ENG-00D | 在目标设备完成移动、视角、跳跃、欢笑、情境交互的多指触控验证 | 用户真机验收通过 |
| ENG-00E | 使用与 Godot 4.7.2 匹配的 Android 导出模板，通过非 Gradle 路径生成 Debug APK | 用户已在 Android Editor 4.7.2 导出 Debug APK；通过 |
| ENG-00F | APK 独立安装、启动、退出重启；确认不依赖编辑器 | 用户确认安装、首次启动、退出重启、横屏和后台恢复正常；通过 |
| ENG-00G | 实机完成欢笑脉冲→种子响应→有效落地→主动跳上蘑菇→弹跳→抵达高台→完成存档；再验证失败恢复和重载 | 核心路线、完成状态 APK 强行停止后冷启动恢复、角色越界后自动回到出生点均获用户真机通过；自动化 815/815 |
| ENG-00H | 干净恢复：从 GitHub 当前分支重新取得工程，重复导入、运行和导出 | 最新 HEAD 手机干净恢复、运行及 APK 导出通过；新导出 APK 已安装并启动 |
| ENG-00I | 汇总真实设备、帧率、帧时间、温度、存档、暂停恢复与失败恢复证据 | 帧时间、温度、长时间运行和失败恢复数据待测 |

**只有 ENG-00A 至 ENG-00I 的适用硬门槛都有证据，才可宣布当前正式工程的 ENG-00 通过。** 旧 4.8 RC1 最小工程的通过项保留为历史证据，不自动迁移到本表。

## 5. 手机编辑与协作边界

- 由助手通过 GitHub 工作分支完成批量脚本/场景/文档编辑；每次写入前读取最新 blob SHA，写入后逐文件回读。
- 用户手机主要负责导入工程、编辑器运行、APK 导出/安装和真实操作验收。
- 不要求用户在手机上进行复杂场景树 Reparent、手工批量改代码或调试跨脚本运行入口。
- 每次设备测试只要求完成一个明确的小步骤；没有必要时不要求重复已验证的基础操作。
- 不因为 CI 通过就要求用户立即做所有真机测试；等版本具备清晰验收目标后再通知。

## 6. 当前不做

- 不安装 Unity、Android Studio、JDK、SDK、NDK 或 GABE，除非实际采用的构建路径明确要求。
- 不启用 Gradle 作为首轮 APK 构建路径。
- 不升级到 Godot 4.8 RC 或其他预览版作为生产基线。
- 不修改移动、跳跃、相机、欢笑脉冲和种子弹跳物理参数，直到当前灰盒在 iQOO 13 上获得真实手感记录。
- 不把旧技术灰盒描述成正式产品完成，不把自动化结果描述成玩家体验通过。


## 8. 首关显示与触控只读审查（2026-12-04）

本轮只读检查了 `project.godot`、`scenes/first_encounter_graybox.tscn`、`scripts/input/touch_controls.gd` 和 `scripts/input/input_adapter.gd`，没有修改运行时代码或显示参数。

### 项目显示设置

- `project.godot` 当前只显式设置应用名称、默认主场景和 Mobile Renderer。
- 未显式写入 viewport 宽高、stretch mode/aspect、Handheld Orientation、Android frame pacing 或高刷新策略；这些项目当前继承 Godot 4.7.2 默认值。
- Godot 4.7 的 `SCREEN_LANDSCAPE` 枚举值为 0，且 Handheld Orientation 默认值为 0，因此当前没有显式设置时默认方向是横屏；仍需在导出 APK 后核实设备实际方向和系统旋转锁行为。
- 根目录当前没有 `export_presets.cfg`。这不阻止 Android Editor 里建立本地导出预设，但当前仓库没有可回读的正式 Android 导出配置。

### 当前触控布局

`TouchControls._layout_regions()` 按 390×844 参考尺寸计算，缩放系数为 `clamp(min(width/390, height/844), 0.78, 1.35)`：

- 摇杆区域：172×172 基准，左下角；
- 跳跃/欢笑按钮：88×88 基准，右下角并排；
- 情境交互按钮：在跳跃按钮上方；
- LOOK 区域：屏幕右侧 58%，覆盖全高；
- 按钮优先级高于 LOOK；摇杆优先级高于 LOOK；交互按钮优先级最高。

按 915×412 的横屏逻辑视口静态计算，缩放会触及 0.78 下限，摇杆约 134×134、动作按钮约 69×69，所有区域仍落在视口内，左右操作区没有矩形重叠。该计算只是布局几何审查，不代表触控目标在真实屏幕上足够大或手感合格。

### 已识别风险

1. 当前 TouchControls 的摇杆和动作按钮仍未统一映射到 Android safe area；左上角 HUD Instructions 已在第 11 节接入 SafeAreaHudLabel。DisplayServer safe area 返回物理屏幕坐标，必须经 Viewport screen transform 转换后再使用。
2. 竖屏尺寸下，摇杆矩形与欢笑按钮矩形可能发生约十余逻辑像素重叠；由于欢笑按钮优先级更高，重叠处会由欢笑区域取得触点。当前默认目标为横屏，因此先记录为旋转/非目标方向风险，不在没有产品方向变更时调整。
3. HUD Instructions 的固定偏移风险已由第 11 节 SafeAreaHudLabel 修复；该修复已通过 815/815 CI，但用户按授权不再单独进行 HUD 手机复测。
4. 当前触控区域由屏幕尺寸比例缩放，没有按设备 DPI、手掌覆盖、系统手势边缘区做实机校准。
5. 没有明确的 viewport/stretch 配置，当前在不同宽高比设备上的 3D 视野、HUD 逻辑尺寸和安全区表现仍需设备截图确认。

### 本轮决定

- 不改移动、跳跃、相机、欢笑脉冲和种子弹跳参数。
- 本节当时“不直接写 safe-area 坐标转换”的决定已被第 11 节后续修复取代；目前只为左上角说明文字加入安全区域映射，TouchControls 区域仍保持不变。
- 设备验收若证实按钮落入不安全区域，再采用单一的 safe-area 映射入口统一调整 HUD 与触控命中区，避免只移动绘制、不移动命中区域。
- 若实机证明横屏下按钮可达、无系统手势冲突，再冻结首版横屏布局并补充自动化几何测试。

参考官方文档：
- [Godot 4.7 Android Editor](https://docs.godotengine.org/en/4.7/tutorials/editor/using_the_android_editor.html)
- [Godot 4.7 Project Settings](https://docs.godotengine.org/en/4.7/tutorials/editor/project_settings.html)
- [Godot DisplayServer safe area API](https://docs.godotengine.org/en/4.7/classes/class_displayserver.html)

## 7. 下一步

1. 先完成根目录工程、默认主场景、HUD/触控布局和 Android 显示设置的只读审查。
2. 对可能影响真机的项目设置先写明理由与测试方法，不凭桌面模拟猜测安全区、屏幕方向或触控尺寸。
3. 整理一份最小手机验收步骤；当当前分支版本达到可测条件时，再通知用户执行 ENG-00B 至 ENG-00D。
4. 根据实机结果决定是否调整 UI 安全区与布局；物理参数保持冻结。


## 9. 2026-12-04 动态摇杆与方向映射更新

本节更新当前实现事实，并修正第 8 节中“摇杆区域：172×172 基准、左下角”的旧描述。当前已不是固定可见的固定中心摇杆：

- 左侧摇杆平时隐藏；左下允许触点区域按下时，在触点位置显示。
- 摇杆底盘在本次手势期间固定，摇杆帽跟随手指偏移；松开、取消、失焦或应用暂停后隐藏并清零。
- MOVE 和 LOOK 由各自起始触点锁定归属；MOVE 拖动不能转为 LOOK；左右多指可以同时操作。
- 玩家转身不再带动相机 yaw；右侧 LOOK 才控制相机朝向。
- 方向映射修正为摇杆上推对应相机水平前向，下推对应相机水平后向。

验证证据：
- 方向修复与回归测试精确提交：`f16a0938ed4190f651a4db7ab6baca5f498edaf0`。
- Godot 4.7.2 Stable CI Run `47264520393`：completed / success，**798/798 自动化断言通过**。
- 当前工作分支 HEAD：`930c08c9529097808184322504d98694438ebafc`；其后续提交仅为文档更新。

真机状态：用户已完成方向修复后的上/下、左右和斜向控制复测，ENG-00D 后续在第 10 节正式记录为通过。APK 导出/独立安装/基础后台恢复已在第 10 节记录通过；HUD safe-area 修复见第 11–12 节；性能和温度仍待验。


## 10. 2026-12-04 iQOO 13 控制验收结果与 APK 导出准备

用户已确认当前工作分支首关灰盒在 iQOO 13 / Godot Android Editor 4.7.2 Stable 上，动态摇杆、MOVE/LOOK 隔离、上下/左右/斜向方向、跳跃和欢笑操作均正常。本轮 ENG-00D 控制验收通过。自动化证据为 Godot 4.7.2 Stable Run 47264520393（798/798）；对应运行时代码/测试 SHA f16a0938ed4190f651a4db7ab6baca5f498edaf0。当前分支后续仅有文档更新，不改变该测试代码。

### 下一步：ENG-00E 非 Gradle Debug APK

只使用 Godot Android Editor 4.7.2 Stable 的预构建 Android 导出模板，不启用 Gradle/Custom Build。

1. 在编辑器中检查 Export Template Manager，确保安装与当前编辑器版本完全匹配的 4.7.2 Stable 导出模板。
2. Project → Export → Add → Android，创建本机 Android Export Preset。
3. Export Format 选 APK；Use Gradle Build / Custom Build 保持关闭。
4. Architecture 仅保留 arm64-v8a，与目标 iQOO 13 匹配。
5. 设置一个临时稳定的反向域名 Package/Unique Name，供开发测试安装；最终发布前再由产品正式确定。
6. 不配置 Release Keystore、不创建发布签名，只导出 Debug APK。
7. 不把本机 export_presets.cfg 提交到 GitHub；Android 官方文档明确提示该文件可能含 keystore credentials。
8. 先导出到手机可访问目录。导出成功后再进行 ENG-00F 独立安装、首次启动、退出和重启测试。

重要说明：Android Editor 导出 Android 项目不需要额外安装 OpenJDK 或 Android SDK；这是预构建模板路径。Gradle 是另一条路线，本项目当前不采用。Godot 官方文档：
- https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html
- https://docs.godotengine.org/en/4.7/classes/class_editorexportplatformandroid.html

### 当前状态更新

- ENG-00D：真机控制验收通过。
- ENG-00E：Debug APK 已由用户成功导出。
- ENG-00F：独立安装、首次启动、退出重启、横屏和后台恢复通过。
- ENG-00G：核心玩法路线真机通过；自动化 815/815，完整 LevelFlow 冷进程恢复通过；Android APK 完成后冷启动与失败恢复仍待针对性验收。
- ENG-00H：最新 HEAD 干净恢复待测。
- ENG-00I：帧时间、温度、长时间运行和失败恢复数据待测。


## 11. 2026-12-04 首关核心路线与 HUD 安全区域修复

用户已在独立 APK 中实际完成欢笑→种子激活→有效落到蘑菇→主动跳上蘑菇→弹跳→空中转向→抵达高台的路线，并确认左上角出现对应文字提示。该结果证明 ENG-00G 核心路线在目标设备上可玩；但左上角文字有一部分被遮挡，且本轮尚未验证完成状态退出重进持久化、失败恢复和性能，因此 ENG-00G 整体尚不关闭。

根因定位：首关 HUD/Instructions 原先使用固定左上偏移，未读取 Android safe area。现已新增 scripts/ui/safe_area_hud_label.gd，只对状态提示 Label 使用 DisplayServer.get_display_safe_area()，并将物理屏幕坐标经 Viewport screen transform 转换后再定位。触控按钮、动态摇杆、输入命中区、移动/跳跃/相机/弹跳参数均未改变。

场景集成测试新增 3 项 HUD 安全边界断言；后续 Godot 4.7.2 CI 已通过（Run 47268521685，801/801），之后又扩展为 815/815 并验证完整 LevelFlow 跨进程恢复。用户明确表示无需为这次文字遮挡修复再次进行手机复测。


## 12. 2026-12-04 HUD 安全区域回归通过与后续 ENG-00 安排

### HUD 修复回归

首关 `HUD/Instructions` 已接入 `SafeAreaHudLabel`。Android 平台通过 DisplayServer safe area 与 Viewport screen transform 计算安全区域；桌面/CI 使用视口回退。该改动只作用于左上角状态文字，不改变 TouchControls 和物理参数。

Godot 4.7.2 Stable CI Run **47268521685** 已 completed / success，提交 `77e740cf2e0f11a97b3cc4a7ffdfbc3033f2acbd`，总计 **801/801**：
- InputRouter 41/41
- TouchControls layout 49/49
- Player runtime 79/79
- Seed bounce integration 483/483
- First encounter scene 76/76
- Completion zone physics 18/18
- Progress repository 30/30
- LevelFlow save transaction 25/25

本轮第一次 HUD 测试曾错误使用 CI 默认 64×64 headless 窗口作为边界，已将首关场景测试窗口明确设为 915×412 横屏逻辑尺寸；该测试环境修正后全量回归通过。不得把先前错误窗口导致的失败视为产品 HUD 失败。

用户明确免除本次 HUD 修复的再次手机复测。记录上保持证据区分：自动化回归通过；Android safe inset 在更新 APK 上未追加单独的实机截图验证。

### 当前 ENG-00 证据更新

- ENG-00D：用户此前已确认摇杆、镜头隔离、方向、跳跃和欢笑正常。
- ENG-00E / ENG-00F：用户已确认 Android Editor 4.7.2 Stable 导出 APK、独立安装、首次启动、退出重启、横屏和后台恢复正常。
- ENG-00G：用户已完成 APK 首关核心玩法路线；自动化现已覆盖高台完成、SaveRepository 写入和完整场景卸载/重载后的完成状态恢复。APK 进程彻底退出后的持久化、失败/越界恢复和性能仍需单独实机证据。
- ENG-00H：GitHub 干净恢复、重新导入和重新导出待执行。
- ENG-00I：设备帧时间、温度、长时间运行、暂停恢复和后台杀进程恢复数据待采集。
- ENG-00J：不提前关闭；待所有适用硬门槛具备证据后审查。

### 助手继续执行顺序

1. 审查 SaveRepository / ProgressSnapshot / LevelFlow 的异常、损坏档、备份回滚和进程重启边界。
2. 检查 CI 工作流是否覆盖干净导入、资源扫描、主场景实例化与存档专项；必要时补齐自动化。
3. 整理 ENG-00H 的最小真机步骤，避免要求用户重复已通过的基础控制测试。
4. 设备性能测试只在需要真实设备数据时通知用户；不凭 CI 推测 FPS、温度或帧时间。


## 13. 2026-12-04 存档跨进程回归增强

在原有 SaveRepository 30 项、LevelFlow save transaction 25 项、首关完整场景卸载/重载验证之外，新增独立进程写入/读取测试，并加入 Godot Runtime Validation 工作流。

CI Run **47268924137**（commit `0c81617ff883f6e97c2a1fa5333c7073449220f7`）completed / success：**810/810 assertions passed，0 failed**。其中新增 writer 2/2、fresh-process reader 7/7。writer 与 reader 是两次独立的 Godot headless 进程启动，使用同一项目 `user://` 路径；reader 确认完成里程碑、种子落地里程碑、checkpoint ID、transform 和 revision 均被恢复。

这增强了磁盘持久化的自动化证据，但仅代表 CI/Linux 环境跨进程读取成功，不代替 Android APK 的后台进程终止/冷启动真机验收。ENG-00G 仍需区分：
- 自动化：完整首关、存档事务、场景重载和独立 Godot 进程重启均通过。
- 真机：用户已完成核心玩法路线、一般 APK 重启和后台恢复；完成高台后彻底结束 APK 进程并确认完成状态保留，仍待一次有针对性的设备验收。


## 14. 2026-12-04 首关完整状态跨进程恢复验证

跨进程测试现已从单纯 SaveRepository 读写升级为完整场景冷启动恢复：

1. Writer Godot 进程实例化首关场景，通过 LevelFlow 确认 seed_activated、seed_landed_valid、player_reached_high_platform 三项里程碑，并确认写入成功、dirty 清空后退出。
2. Reader 在新的 Godot 进程重新实例化首关场景。
3. Reader 验证 LevelFlow 完成状态、已保存状态、无 dirty、种子 BounceReady、三个里程碑和“进度已保存”HUD 均恢复。

Godot 4.7.2 Stable CI Run **47269291558**（commit `cafde3836cb02ca56f17652c1a11826156d388da`）completed / success，**815/815 assertions passed，0 failed**。新 writer 6/6，reader 8/8；其余所有既有测试保持通过。

该结果证明完整首关状态可在 Linux CI 的独立 Godot 进程间恢复，显著强于同进程场景重载测试；仍不能代替 Android 系统终止 APK 进程后的实机验证。用户未来需要执行的手机步骤已缩减为一项：完成高台后彻底结束 APK、重新启动并确认完成状态仍在。HUD 文字修复不再单独要求复测。


## 15. 2026-12-04 Android APK 完成状态冷启动真机通过

用户在目标设备上通过 Android 系统设置对游戏执行“强行停止”，随后从桌面重新启动 APK。用户明确反馈重新进入后仍看到“世界回应了你的微笑，进度已保存”。

结论：**完成高台后的完成状态跨 APK 进程退出/重新启动恢复，真机通过。** 这项结果与 Run `47269291558` 的 815/815 完整 LevelFlow 独立 Godot 进程恢复测试相互补强。ENG-00G 的完成状态冷启动专项不再待验。

剩余事项不受此结果影响：失败/越界检查点恢复仍待针对性验收；最新 HEAD 手机干净恢复仍待验；设备帧时间、温度与长时间运行数据仍待采集。HUD 文字遮挡修复按用户明确授权不再单独安排手机复测。


## 16. 失败/越界恢复自动化覆盖核对

复核首关集成测试，815/815 的 CI 结果已经覆盖：有效落地里程碑控制 BounceReady 重建、重生取消持续按住的表达输入、清除移动/待处理跳跃/外部冲量、恢复到权威检查点、不制造伪落地事件，以及连续两次越界恢复仍回到同一检查点。

结论：**失败/越界恢复的首关自动化集成测试通过**。这不等于 Android 真机实际越界体验验收通过；真机存档冷启动已在第 15 节单独通过，失败恢复仍是剩余手机专项之一。


## 17. 当前权威状态汇总（2026-12-04，覆盖前文历史待验描述）

本节为当前状态的唯一汇总；第 4、7、8、10–16 节中的旧“待验”描述是当时记录，不覆盖本节及其后续更新。

| 项目 | 当前权威状态 | 证据边界 |
|---|---|---|
| ENG-00A | 通过 | iQOO 13 使用 Godot Android Editor 4.7.2 Stable |
| ENG-00B | 部分通过 | 首次导入/运行通过；从最新 GitHub HEAD 干净恢复仍待手机执行 |
| ENG-00C | 通过 | CI 首关场景实例化；目标 APK 首关运行 |
| ENG-00D | 通过 | 用户真机确认动态摇杆、MOVE/LOOK、方向、跳跃、欢笑 |
| ENG-00E / 00F | 通过 | Debug APK 导出、独立安装、启动/退出重启、横屏和一般后台恢复 |
| ENG-00G 核心路线 | 通过 | 用户完成首关路线并抵达高台 |
| ENG-00G 完成存档冷启动 | 通过 | Android 系统强行停止 APK 后重新启动，完成提示和“进度已保存”仍存在 |
| ENG-00G 失败/越界恢复 | 自动化通过；Android 真机待验 | CI 815/815覆盖连续越界恢复、输入清理、检查点恢复和不伪造落地；不外推为真机体验通过 |
| ENG-00H | 待验 | 最新 HEAD 干净恢复、重新导入、运行和导出 |
| ENG-00I | 待验 | iQOO 13 帧时间/FPS、温度、长时间运行；不得以 CI 数据代替 |
| ENG-00J | 未准入 | ENG-00A–I适用证据完成前，不启动 ENG-01 |

### 最新自动化基线

- Godot Runtime Validation Run：47269291558
- Commit：`cafde3836cb02ca56f17652c1a11826156d388da`
- 结果：completed / success，815/815 assertions passed，0 failed。
- 本节以用户真实设备反馈与 CI 自动化分别记录，不互相替代。

### 后续顺序

1. 完成 GitHub 工程结构/依赖/导入边界只读审查。
2. CI 路径过滤遗漏已修复并完成完整工作流验证（Run 47274767518）。
3. 准备一次合并式手机验收：最新 HEAD 干净恢复；在同一轮合适时机再做一次明确的失败/越界恢复操作。
4. 单独采集真实设备性能与温度；在需要用户操作前先把步骤压缩为最少动作。
5. 证据齐全后才进行 ENG-00J，不提前启动 ENG-01。


## 18. 工程导入边界与 CI 路径过滤审查（2026-12-04）

### 仓库与导入边界只读审查

审查对象为当前工作分支 HEAD 的完整 Git tree（非本机缓存）：

- Git tree 未被截断，共 131 个文件。
- 根目录 `project.godot` 指向 `scenes/first_encounter_graybox.tscn`。
- 首关依赖的 GDScript、场景和资源均位于仓库内；当前灰盒不依赖外部运行时插件、外置二进制资源包或本机绝对路径。
- `.gitignore` 排除 `.godot/`、`.import/`、`export.cfg`、`export_presets.cfg` 和 Android build 输出；本机 Android 导出预设继续不进入公开仓库。
- 当前工程使用 Godot 4.7 功能标记和 Mobile Renderer；与 Android-first 引擎决策一致。
- 本次只读审查未发现需要为干净导入新增的运行时依赖。该结论仍不替代 ENG-00H 在 iQOO 13 上从 GitHub 最新 HEAD 实际重新导入和导出。

### 发现并修复的 CI 路径遗漏

原 `godot-input-validation.yml` 的 push 路径过滤已包含 `scripts/ci/**`，但 pull_request 路径过滤未包含该目录；同时，工作流实际会实例化 `scenes/input_lab.tscn`，原过滤却只列出两个特定场景。因此，某些只修改输入实验场景或 CI 检查脚本的 PR 可能跳过完整验证。

已修复：
- push 与 pull_request 均统一使用 `scenes/**`。
- push 与 pull_request 均包含 `scripts/ci/**`。
- 两种事件继续覆盖项目配置、输入/玩家/世界/UI 脚本、测试目录和验证工作流本身。

验证：
- 修复后的工作流文件 blob SHA：`d4d4f030e3ed768776178517a0869219039ff71b`。
- Godot Runtime Validation Run **47274767518**，commit `e1cd7b15910b6be9564b01b4047885c5a05ba194`：completed / success。
- Job 中以下步骤全部 success：Godot 4.7.2 安装与版本核验、干净 checkout 后项目导入与全局类扫描、首关主场景实例化、Input Lab 场景实例化、输入/触控/玩家/种子/首关/完成区/存档/LevelFlow 全部回归、独立进程写入与读取。
- 这次工作流路径修复只改变 CI 触发范围，不改变运行时代码或 APK 内容。

### 存档实现审查

只读复核 `SaveRepository`、`ProgressSnapshot`、`LevelFlow` 与相关测试：

- JSON schema/version、整数 revision、已知里程碑白名单和有限数值 transform 均经过校验。
- 保存先写临时文件、flush、关闭并重新解析验证，再轮换有效主档为备份并替换主档。
- 损坏主档不会覆盖有效备份；主档缺失/损坏时尝试恢复备份；主备均无效时明确报告失败，不凭空创建进度。
- 保存失败保留 dirty 状态；pause 尝试同步保存，resume/focus-in 对 dirty 快照进行延迟重试。
- 现有回归已覆盖临时文件无法打开、备份轮换失败、主档损坏恢复、损坏主档后再次保存、主档缺失、主备双损坏、暂停/恢复重试，以及首关跨独立进程恢复。

结论：当前静态审查未发现应立即修改的存档 P0/P1 问题；不据此声称 Android 真机失败/越界恢复或设备性能通过。

### 当前门槛

- 工程仓库结构与 CI 干净 checkout 自动导入：CI 通过。
- CI 路径过滤完整性：已修复并通过。
- Android 最新 HEAD 干净恢复：仍待用户手机验收。
- Android 真机失败/越界恢复：仍待验收。
- 设备性能/温度/长时间运行：仍待验收。
- ENG-00J：未准入；ENG-01 不启动。


## 19. ENG-00H 手机干净恢复执行卡（准备就绪）

本步骤只验收“从当前 GitHub HEAD 取得完整工程后，Android Editor 能否独立导入、运行并重新导出”。旧工程必须保留，不覆盖、不删除。

### 获取最新工程

1. 在手机浏览器打开当前工作分支：  
   `https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/tree/reconstructed/prototype-4.1-r-phase7-k`
2. 点击绿色 **Code → Download ZIP**。
3. 在手机文件管理器中将 ZIP 解压到全新目录，例如 `Godot-Gate0-Clean`；不要解压覆盖旧工程。
4. 确认新目录内直接存在 `project.godot`，而不是多套一层目录后才找到它。
5. 在 Godot Android Editor 4.7.2 Stable 的项目管理器中打开/导入这个新目录，等待首次资源扫描完成。

### 导入与运行

1. 打开根目录 `project.godot`。
2. 等待导入/全局类扫描结束。
3. 运行项目默认主场景，确认首关灰盒可以进入。
4. 只检查是否成功导入、是否有脚本/资源错误、主场景是否启动；不重复摇杆、跳跃、首关路线或存档冷启动验收。

### 重新导出

1. 新副本不会包含本机 `export_presets.cfg`（该文件按规则被 Git 忽略，且可能包含签名凭据）；这是预期行为，不是仓库缺文件。
2. 在新副本中重新建立 Android Export Preset，沿用旧工程已经验证过的设置：APK、ARM64、非 Gradle/Custom Build 关闭、Debug 导出，不创建 Release keystore。
3. Package/Unique Name 沿用旧工程当前已验证的标识，不在本轮改变应用身份。
4. 导出到新文件名，例如 `Download/biaoqingbao-clean-head.apk`。本轮只确认导出成功，不要求安装覆盖现有 APK。
5. 不把 `export_presets.cfg` 上传 GitHub，也不要删除旧工程或旧 APK。

### 回报内容

只需反馈三个结果：**新副本导入是否成功、默认首关能否运行、Debug APK 是否导出成功**。任何失败提供屏幕报错截图即可；无需重新测试已通过的玩法控制和完成存档冷启动。


## 20. ENG-00H 最新 HEAD 手机干净恢复通过（用户反馈）

用户已从当前工作分支下载 ZIP，在新目录完成恢复，并反馈：

- 新副本已成功导入 Android Editor。
- 默认首关可以正常运行。
- 左上角 HUD 提示在本次干净恢复运行中没有文字遮挡。
- 新副本可以正常导出 APK。

结论：**ENG-00H 的干净恢复、导入、默认场景运行和 Debug APK 导出均记录为用户设备通过。** 这项证据覆盖当前 HEAD 的新副本，不要求重复执行旧工程导入或导出。由于用户尚未反馈新导出 APK 已安装启动，本记录不额外声明新 APK 独立安装通过。

下一项真机验收转为 ENG-00G 失败/越界恢复：安装并启动本次新导出的 APK，在首关安全地从外圈地面边缘走出，观察是否自动回到起始检查点。不要删除旧 APK/旧工程。


## 21. ENG-00G 越界恢复真机通过与 ENG-00H 新 APK 安装确认（2026-12-04）

用户在从最新 HEAD 干净恢复的新工程导出的 APK 上完成专项操作：

- 安装时 Android 系统显示“风险敏感”提示；用户选择忽略提示并继续安装。
- APK 安装后没有报告其他安装或启动问题。
- 用户操纵角色从绿色地面边缘掉出场景，确认角色能够自动回到出生点。

结论：
- **ENG-00G Android 真机失败/越界检查点恢复：通过。** 本次用户确认的可观察结果是角色掉下去后自动回到出生点。
- **ENG-00H 新导出 APK 安装与启动：通过。** 该 APK 来自最新 HEAD 的干净恢复副本。
- 风险提示仅记录为 Android 安装时出现的系统提示；没有 APK 安全扫描结果或文件哈希证据，不将提示解释为恶意判定，也不宣称已完成安全性鉴定。

仍待完成：
- ENG-00I：iQOO 13 帧时间/FPS、温度和长时间运行采样。
- ENG-00J：ENG-00 适用证据齐全后进行正式准入审查；ENG-01 暂不启动。


## 22. ENG-00I 设备性能与温度采样方案（2026-12-04）

### 目标与原则

在 iQOO 13 / Android 16 上，对最新 HEAD 导出的 Debug APK 做一次低干扰设备观察。优先使用系统自带的游戏侧边栏/性能面板；不安装第三方 FPS、温度悬浮窗，不增加常驻游戏内 HUD，不修改渲染、帧率限制、移动或物理参数。

设备侧入口以当前系统实际显示为准：
- iQOO 13 官方支持说明提供「设置 > 游戏魔盒」启用游戏魔盒、支持游戏和游戏侧边栏的路径。
- 若游戏侧边栏中存在「性能面板」，再检查其可选指标；不同系统版本/地区固件可能存在差异，不假设一定有 FPS 或温度项目。
- 若没有性能面板或缺少指标，记录「系统未提供/当前不可见」，不要求安装 Shizuku、第三方监控软件或额外授予悬浮窗权限。

### 采样环境

- 使用最新 HEAD 新导出的 Debug APK。
- 手机不连接充电器；测试前关闭不必要的后台重负载应用。
- 手机置于正常室温、无遮挡散热的位置；不刻意开启 Monster/电竞极限模式，保持日常默认/均衡性能策略。
- 记录测试开始时电量、环境/室内大致温度（若已知）和手机温度面板的原始指标名称。
- 游戏启动后停留首关默认位置，不重复首关路线、越界恢复或存档验收。

### 单轮采样

1. 若系统支持，将游戏加入「游戏魔盒 > 支持游戏/游戏列表」，从游戏入口启动 APK。
2. 游戏运行后，从系统游戏侧边栏打开性能面板；只启用面板原生提供的 FPS、温度、CPU/GPU、内存等指标，不改变性能模式。
3. 记录启动稳定后约 1 分钟的 FPS 与温度初值；记录每个指标的准确名称和单位，避免把电池温度、机身表面温度和 CPU/GPU 温度混为一谈。
4. 保持游戏前台运行约 5 分钟，角色停在安全地面，不持续触控；观察 FPS 是否稳定、是否明显掉帧/卡顿，记录 5 分钟末 FPS 和温度。
5. 若设备状态正常，再延长至约 15 分钟观察长时间温升/帧率变化；若明显烫手、系统弹出过热警告或出现异常卡顿，立即停止，不为完成采样强行继续。
6. 退出游戏并记录退出时温度；不要求再次强行停止或重测已通过的存档。

### 指标解释与证据边界

- 若面板给出 FPS，可用「单帧时间估算(ms) = 1000 / FPS」计算该时刻的近似值；这是 FPS 的倒数，不是引擎逐帧采集的真实帧时间分布，也不能推导 P95/P99。
- 若面板显示刷新率（Hz）而非游戏 FPS，不能把刷新率当成游戏帧率。
- 若面板只给出「温度」但未标明传感器类型，按面板原名记录，不擅自称为 CPU 温度或电池温度。
- Godot Performance 单例可读取 FPS、TIME_PROCESS、TIME_PHYSICS_PROCESS 等运行监视器；部分内存监视器在 Release 构建不可用。由于当前目标是独立 APK 真机表现，暂不为采样添加代码内 HUD 或日志写盘，避免诊断代码改变测试对象。官方 API 参考：https://docs.godotengine.org/en/4.7/classes/class_performance.html
- 5/15 分钟单机观察属于设备基线与热稳定性初筛，不等于完整压力测试、所有场景性能通过或正式 ENG-00J 准入。

### 用户回报格式

只需提供：
- 性能面板是否存在；
- FPS 初值/5 分钟末值（若有）；
- 温度面板的原始名称、初值/5 分钟末值（若有）；
- 运行中是否出现明显卡顿、掉帧、发热警告；
- 若方便，提供一张性能面板截图。

若性能面板不存在，直接反馈「没有性能面板」，不需要寻找第三方替代工具；再评估是否使用编辑器 Debugger Monitors 或系统级采样作为后备。

### 当前状态

- 方案已准备；尚无本轮设备 FPS、帧时间、温度或长时间运行实测数据。
- 不因方案完成而标记 ENG-00I 通过；ENG-00J 仍未准入，ENG-01 不启动。


## 23. ENG-00I 无系统性能面板时的后备方案与证据边界（2026-12-04）

用户已检查 iQOO 13 / Android 16 的游戏侧边栏，确认当前没有可用的「性能面板」入口。因此第 22 节的系统面板采样路径在当前设备固件上不可用；不要求用户继续寻找隐藏入口，也不安装 Shizuku、第三方 FPS/温度悬浮窗或其他监控软件。

### Godot Android Editor Debugger 的适用范围

Godot 4.7 编辑器提供 Debugger Monitors、Profiler 和 Visual Profiler，可在项目由编辑器启动并保持调试会话时观察 FPS、内存、节点数量及 CPU/GPU 渲染相关耗时。官方文档：
- Debugger panel：https://docs.godotengine.org/en/4.7/tutorials/scripting/debug/debugger_panel.html
- Godot 4.7 Android Editor：https://docs.godotengine.org/en/4.7/tutorials/editor/using_the_android_editor.html

但该路径有明确限制：
1. 采样对象是 Android Editor 启动的调试运行实例，不是用户已独立安装的 APK 运行实例。
2. 编辑器、调试通信和 Profiler 会占用额外设备资源，采样结果可能高于或低于独立 APK 的实际负载；不能直接作为 APK 的正式 FPS/帧时间基线。
3. Debugger Monitors 可用于发现明显的运行时异常或粗略瓶颈；Profiler/Visual Profiler 属于诊断工具，不应在本轮被包装成无干扰性能验收。
4. 该工具不能提供可信的机身表面温度、电池温度或 SoC 温度，因此不能补齐本轮温度证据。

### 当前决定

- 不为了得到一个数字而让用户重复导入工程、重新运行编辑器或进行复杂设置。
- 不新增游戏内 HUD、常驻日志、性能采样插件或改变渲染/帧率/物理参数。
- 只有后续确实出现性能问题，或用户已自然打开 Android Editor 进行其他开发工作时，才考虑用 Debugger Monitors 做一次诊断性观察；报告中必须标记为「Editor 调试运行数据」，不得标记为「独立 APK 性能通过」。
- 独立 APK 的温度和持续运行证据目前没有低干扰、无需额外工具且可信的采集来源。暂时保留为未采集，不以刷新率代替 FPS，不以编辑器数据代替 APK 数据，也不凭主观“运行流畅”推断帧时间。

### ENG-00I 状态

**待验 / 设备面板路径不可用 / 暂无合格替代采样。** 这不是游戏性能失败，也不是性能通过；只是当前缺少可接受的独立 APK 量化证据。ENG-00J 仍未准入，ENG-01 不启动。


### 用户实际使用观察（2026-12-04）

用户反馈当前日常游玩过程中手机温度一切正常，并明确表示暂时不需要进行性能测试。因此暂停 ENG-00I 的主动手机采样安排，不再要求用户为 FPS、帧时间或温度数据执行额外操作。

证据分类：
- **用户实际使用观察：** 当前手机温度正常，未报告明显发热异常。
- **未取得的数据：** 独立 APK 的 FPS、逐帧帧时间分布、温度传感器数值和长时间压力测试数据。
- **状态处理：** 不将主观温度正常外推为量化性能通过；ENG-00I 的量化性能证据保留为未采集，但暂时不作为当前工作阻塞项。若后续开发或用户体验出现卡顿/发热问题，再恢复针对性测量。
