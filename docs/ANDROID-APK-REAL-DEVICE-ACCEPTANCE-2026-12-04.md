# Android APK 真机验收记录（2026-12-04）

> 项目：表情包大作战
> 设备：iQOO 13 / Android 16
> 引擎：Godot 4.7.2 Stable
> 工作分支：reconstructed/prototype-4.1-r-phase7-k
> 记录性质：用户实机反馈；不是自动化测试报告。

## 1. 本次验收结果

用户已确认当前导出的 Android APK 已安装，并反馈“一切正常”。该反馈对应本轮明确安排的以下检查：

- [x] APK 可独立安装。
- [x] 首次启动正常，可进入首关。
- [x] 退出应用后重新启动正常。
- [x] 屏幕保持横屏，未出现意外旋转或明显画面错位。
- [x] 切换到其他应用后返回，游戏可正常恢复。

因此，本次 ENG-00E（Debug APK 导出并安装）与 ENG-00F（独立 APK 基础启动/重启验收）记录为用户真机通过。

## 2. 证据边界

本次“一切正常”只覆盖上列安装、启动、重启、方向和后台恢复检查。当前没有记录 APK 文件 SHA-256、文件大小、导出日志、设备帧率/帧时间或温度；不据此推断这些项目已验证。

以下项目仍未通过本次反馈获得证据，必须继续单独验收：

- ENG-00G：欢笑脉冲 → 种子激活 → 种子有效落到蘑菇 → 玩家主动跳上蘑菇 → 弹跳 → 抵达高台 → 完成状态保存。
- 失败/越界后检查点恢复。
- 完成后彻底退出 APK 并重启，验证里程碑和完成状态持久化。
- 暂停/恢复后的触控清理与存档可靠性专项检查。
- ENG-00H：从 GitHub 干净恢复工程后重新导入、运行和导出。
- ENG-00I：设备性能、帧时间、温度与长时间运行记录。
- ENG-00J：正式准入审查。

自动化测试通过、编辑器内运行、APK 安装、APK 基础运行、完整玩法闭环和性能验收属于不同证据等级，不得互相替代。

## 3. 下一步

继续 ENG-00G。先在当前安装的 APK 中完成一次首关核心玩法闭环；确认高台完成提示出现后，再单独检查退出重进后的完成进度是否保留。若任何一步与预期不符，记录具体步骤并提供截图，不先调整冻结的移动、跳跃、相机、欢笑脉冲或种子弹跳参数。


## 4. ENG-00G 首次核心路线实机结果（2026-12-04）

用户已在独立安装的 APK 中完成本次要求的核心路线：欢笑脉冲激活种子、种子落到蘑菇、玩家主动跳上蘑菇触发弹跳、空中调整方向并抵达高台。用户确认左上角出现了对应的状态/完成文字提示，但提示文字有一部分被屏幕边缘遮挡。

结论：ENG-00G 的**核心玩法路线**已有用户真机通过证据；本次不把存档持久化、退出重进后的完成状态、失败恢复或性能一并判为通过。当前明确发现 HUD 左上角提示未适配 Android 显示安全区域。

已在工作分支加入 SafeAreaHudLabel：读取 Android DisplayServer.get_display_safe_area()，将物理屏幕坐标通过 Viewport screen transform 转换到 HUD 使用的视口坐标，再对提示标签进行安全区域定位和宽度约束。该调整只作用于左上角提示 Label，不改摇杆、按钮命中区域或玩家物理参数。场景测试增加了安全区域脚本挂载、非负位置和视口宽度边界断言。后续 Godot 4.7.2 CI 已于 Run 47268521685 全部通过；用户明确表示无需为这次文字遮挡修复再次进行手机复测。

下一步：先验证 HUD 修复构建和真机显示；随后再单独完成完成进度退出重进持久化、检查点失败恢复和性能记录。


## 5. ENG-00G HUD 修复与完整自动化回归（2026-12-04）

用户明确授权：HUD 文字遮挡修复完成后无需再次安排手机复测，助手可继续推进后续工作。本节记录实现和自动化证据，不把它伪装成新增的 Android 真机截图验收。

### 修复内容

- 新增 `scripts/ui/safe_area_hud_label.gd`，挂载到 `HUD/Instructions`。
- Android 平台读取 `DisplayServer.get_display_safe_area()`，通过 Viewport screen transform 将物理屏幕坐标转换为 HUD 视口坐标，再设置标签位置和宽度。
- 非 Android 环境回退到视口矩形。
- 不修改 TouchControls、摇杆/动作按钮命中区域、MOVE/LOOK 路由或任何冻结的角色物理参数。

### CI 结果

- Workflow：Godot Runtime Validation
- Run：47268521685
- Commit：`77e740cf2e0f11a97b3cc4a7ffdfbc3033f2acbd`
- 结果：completed / success
- 总计：**801/801 断言通过，0 失败**

分项：
- InputRouter：41/41
- TouchControls layout：49/49
- Player runtime：79/79
- Seed bounce integration：483/483
- First encounter scene：76/76（包含 HUD 安全区域 3 项断言）
- Completion zone physics：18/18
- Progress repository：30/30
- LevelFlow save transaction：25/25

首关完整场景测试还验证了高台完成里程碑写入 SaveRepository、完整场景卸载/重载后完成状态恢复、种子有效落地状态重建，以及阿笑学习记忆恢复。

### 证据边界与后续

本轮自动化已验证代码导入、首关场景、HUD 边界、玩法闭环和存档/场景重载逻辑。它不等于 Android 设备实际 safe inset、系统栏/挖孔坐标转换的新增实机复测；用户已明确免除此项再次验收。此前用户已完成首关核心路线的 APK 真机操作，但退出整个 APK 后重启的持久化、失败/越界恢复和设备性能仍未获得真机证据。

下一步由助手继续做存档与恢复边界审查、干净恢复流程和性能验收准备；只在确实需要用户操作设备时再通知。


## 6. 存档跨进程持久化自动化验证（2026-12-04）

为补强“场景重载”与“应用进程退出后重新启动”之间的证据差异，新增两个独立 Godot 进程测试：
- `tests/world/save_process_writer_test.gd`：第一个 Godot 进程写入已完成高台和种子有效落地的版本化快照。
- `tests/world/save_process_reader_test.gd`：第二个全新 Godot 进程读取同一个 `user://` 存档，核对 revision、checkpoint ID、checkpoint transform 和两个里程碑，再清理测试文件。

CI Workflow Run **47268924137**：completed / success，commit `0c81617ff883f6e97c2a1fa5333c7073449220f7`。
- 总计 **810/810 断言通过，0 失败**。
- 新增 writer：2/2。
- 新增 fresh-process reader：7/7。

该测试证明在 CI/Linux 相同项目 user data 路径下，存档可跨 Godot 进程关闭与重新启动读取；它比同进程场景卸载/重载更接近冷启动，但仍不是 Android APK 真机杀进程验收。Android 的系统暂停、进程回收、设备存储行为和恢复后触控仍需真实设备证据。此前用户已确认 APK 一般退出/重启与后台恢复正常，但尚未专门在完成高台后彻底结束进程并核验该完成里程碑。


## 7. 首关 LevelFlow 冷进程恢复自动化验证（2026-12-04）

在上一版“两个进程直接读写 SaveRepository”的测试基础上，进一步升级为完整首关场景跨进程恢复：

- Writer 进程实例化真实 `first_encounter_graybox.tscn`，通过 LevelFlow 依次确认种子激活、种子有效落地和抵达高台，并确认完成状态已经保存、dirty 状态清空后退出。
- Reader 进程是全新 Godot 进程，再次实例化同一首关场景，从同一 `user://` 路径恢复进度。
- Reader 验证 LevelFlow 已完成且识别为已持久化、无 dirty 状态、种子重建为 BounceReady、三项里程碑全部恢复，且 HUD 显示“进度已保存”。

Godot 4.7.2 Stable CI Run **47269291558**：completed / success，commit `cafde3836cb02ca56f17652c1a11826156d388da`。
- 总计 **815/815 断言通过，0 失败**。
- Cross-process writer：6/6。
- Fresh-process reader：8/8。
- 其他输入、触控、玩家、种子、首关、完成区、存档仓库和 LevelFlow 测试全部保持通过。

这是目前更接近应用冷启动的自动化证据：不仅验证存档文件可读，还验证完整首关 LevelFlow、种子状态和完成 HUD 能在新进程中恢复。它仍然运行在 CI/Linux，而不是 Android APK 真机进程被系统终止后的恢复；因此 Android 设备专项仍保留为待验。用户无需为 HUD 文字修复重复测试；未来需要手机时，只安排“完成高台后彻底结束 APK，再启动确认完成状态保留”这一项针对性验证。
