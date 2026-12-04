# ENG-00：Godot 4.7.2 Stable 手机端单引擎准入 v0.3

> 更新日期：2026-12-04  
> 状态：**引擎方向已冻结；Android-first 当前工程已完成首次手机导入、首关运行、Debug APK 导出/独立安装、控制验收与首关核心路线真机验收。冷启动、失败恢复、干净恢复和性能证据仍待补齐。**  
> 本文件 v0.3 取代此前要求先完成 Windows 桌面编辑器验证的执行顺序。  
> Android-first 详细步骤见 [ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md](ANDROID-FIRST-DEVELOPMENT-AND-ENG-00-PLAN-v0.1.md)。

## 1. 当前结论

正式生产引擎唯一选择：

- Godot 4.7.2 Stable；
- GDScript；
- Android Mobile Renderer；
- 当前主要开发与设备验证环境：Godot Android Editor + iQOO 13 / Android 16；
- Android 首轮 APK 采用匹配版本的预构建模板、非 Gradle 导出。

当前不把 Windows PC、桌面编辑器、Android Studio、JDK、Android SDK 或 NDK 设为开工前置条件。Godot 4.7 官方文档确认 Android Editor 可开发和导出 2D/3D 项目；从 Android Editor 导出 Android 项目不需要另装 OpenJDK 或 Android SDK。Gradle 构建才需要额外配置 GABE。

Android Editor 仍处于 early access，手机端 UX 未充分适配；不支持 C#/Mono 与外部脚本编辑器，Android 上不推荐 Forward+。因此本项目使用 GDScript + Mobile Renderer，并将批量代码编辑、审查、版本控制与自动化交给 GitHub 工作流，手机主要承担工程导入、运行、导出和真机验收。

## 2. 当前已知事实

- iQOO 13 / Android 16 曾运行 Godot Android Editor 4.8 RC1 的独立 Gate 0 最小工程，并完成部分移动、镜头、双指、非 Gradle APK 导出/安装/重启与干净目录恢复验证。
- 4.8 RC1 是历史预览版证据，不能代替 4.7.2 Stable 当前工程验收。
- 当前分支根目录包含 Godot 工程、首关 3D 技术灰盒、Input Lab、Player Runtime Lab 与自动化测试；它们是技术验证资产，不等于正式美术/完整产品切片。
- Godot 4.7.2 Stable 的 GitHub CI 已完成自动化验证，但 CI 不代表 Android Editor 实机导入、APK 构建或玩家体验验收。
- 用户已在 Godot Android Editor 4.7.2 Stable 上导出 Debug APK，并在 iQOO 13 上独立安装、运行和完成首关核心路线；后续代码/测试仍由当前工作分支管理。

## 3. ENG-00 子阶段

| 阶段 | 内容 | 当前状态 |
|---|---|---|
| ENG-00A | iQOO 13 Godot Android Editor 4.7.2 Stable 启动与版本确认 | 用户已在目标设备使用 4.7.2 Stable；通过 |
| ENG-00B | 当前工作分支工程导入、资源导入、关闭重开 | 首次导入与运行已完成；从最新 HEAD 干净恢复仍待测 |
| ENG-00C | 默认首关灰盒场景在编辑器内解析与运行 | CI 场景实例化通过；目标设备 APK 首关运行通过 |
| ENG-00D | 移动、镜头、跳跃、欢笑与交互多指触控 | 用户真机验收通过 |
| ENG-00E | 匹配 4.7.2 的预构建导出模板与非 Gradle Debug APK | 用户已成功导出 Debug APK；通过 |
| ENG-00F | APK 独立安装、启动、退出重启 | 用户确认独立安装、首次启动、退出重启、横屏和后台恢复正常；通过 |
| ENG-00G | 欢笑→种子→蘑菇弹跳→高台完成→存档/恢复完整闭环 | 核心路线真机通过；自动化 815/815，完整 LevelFlow 冷进程恢复通过；Android APK 完成后冷启动与失败恢复仍待真机验证 |
| ENG-00H | 从 GitHub 干净恢复后重复导入、运行与导出 | 最新 HEAD 手机干净恢复待测 |
| ENG-00I | 帧率/帧时间、温度、暂停恢复、存档和失败恢复记录 | 帧时间、温度、长时间运行与失败恢复数据待测 |
| ENG-00J | 正式准入审查 | 未通过 |

## 4. 执行顺序与工具链纪律

1. 生产版本固定 Godot 4.7.2 Stable；不使用 4.8 RC 或其他预览版替代。
2. 先在 iQOO 13 上确认 Android Editor 精确版本，再导入当前 GitHub 工作分支。
3. 先使用 Android Editor 的预构建 Android 模板与非 Gradle 导出；不为此安装 Android Studio、JDK、SDK、NDK 或 GABE。
4. 只有实际需要 Gradle 或原生 Android 插件时，才重新评估 GABE/SDK/JDK；当前首个切片没有此需求。
5. 不开启 Android 开发者选项中的 “Don't keep activities”，避免触发 Android Editor 已知恢复问题。
6. 手机编辑器不适合复杂场景树操作；批量代码与场景文件由助手在 GitHub 工作分支维护，不要求用户手工拼接脚本。
7. 所有真实测试保留版本、步骤、结果和证据；未执行项一律标记待测。

## 5. ENG-00 硬门槛

- [x] iQOO 13 上 Godot Android Editor 精确版本为 4.7.2 Stable，能够正常启动；
- [ ] 当前 GitHub 分支可在手机干净目录导入，资源导入无持续错误；
- [x] 默认首关灰盒、Input Lab 可在编辑器内打开和运行；
- [x] 移动、视角、跳跃、欢笑和情境交互的触控仲裁无持续输入卡死；
- [x] 匹配版本的 Android 预构建导出模板可用，非 Gradle APK 已成功导出；
- [x] APK 可独立安装、启动、退出并重启；
- [ ] 核心闭环可在目标设备重复完成：欢笑脉冲→目标解析→种子激活→有效落地→主动跳上蘑菇→受控弹跳→抵达高台；
- [ ] 失败恢复、检查点、里程碑、本地存档与场景重载通过；
- [ ] 暂停/恢复后输入状态清空，存档无丢失；
- [ ] 记录稳定 FPS、帧时间 P95、温度、加载和异常；
- [ ] 从 GitHub 干净恢复后可以重复导入、运行与导出。

**ENG-00J 只有在所有适用硬门槛有真实证据后才能通过。** 自动化通过、编辑器运行、APK 构建、APK 安装、完整玩法和性能验收是不同证据等级。

## 6. 失败与回退

- Android Editor 导入或编辑效率不足：先由助手在 GitHub 远端修复文件，避免用户手机端手工大规模改代码。
- 预构建模板导出失败：先核对模板与编辑器版本、导出 preset 和具体报错；不盲目安装整套 Android 工具链。
- 非 Gradle 路径无法满足实际需求：记录阻断后再评估 GABE/Gradle；不得把未验证的构建路线写成已通过。
- Android Editor 出现可复现且无法合理规避的引擎级阻断：保留最小复现与日志，再评估远程/桌面环境；不直接换引擎。
- 任何实机性能或操作问题先记录，不提前调整移动、跳跃、相机、脉冲或弹跳参数。

## 7. 下一步

1. 已完成首关显示与 HUD safe-area 修复、完整 815/815 自动化回归和 LevelFlow 跨进程恢复验证。
2. 下一次真实设备验收只针对完成高台后彻底结束 APK 并重新启动，确认完成状态保留；不重复 HUD 文字、摇杆或基础控制测试。
3. 随后安排最新 HEAD 的手机干净恢复，以及有目标的失败恢复/性能采样。
4. 所有适用证据完成后再进行 ENG-00J 正式准入审查；通过后才启动 ENG-01。

**当前状态：Godot 4.7.2 Stable 单引擎决策已完成；ENG-00A、00C、00D、00E、00F 已有通过证据；ENG-00G 部分通过；00B 最新 HEAD 干净恢复、00G Android 冷启动/失败恢复、00H/00I 仍待验；ENG-00J 未通过。**


## 8. 2026-12-04 真机控制验收与下一门槛

用户已在 iQOO 13 / Godot Android Editor 4.7.2 Stable 上运行当前工作分支首关灰盒，并确认本轮控制问题已无异常：
- 动态摇杆按下出现、松开隐藏；
- 左侧 MOVE 不再带动镜头；
- 右侧 LOOK 独立控制镜头；
- 摇杆上/下方向正确，左右与斜向移动无异常；
- 跳跃、欢笑和其他此前已正常的操作未出现新问题。

因此 ENG-00D（当前首关控制触控）标记为用户真机验收通过。该结论只覆盖本次实际操作的控制范围，不外推到 APK 独立运行、完整关卡闭环、存档恢复、后台恢复或性能。

下一阶段转入 ENG-00E：匹配 Godot 4.7.2 Stable 的 Android 预构建导出模板、Android Export Preset 与非 Gradle Debug APK。执行约束：
1. 仅创建 Debug APK，不创建 Release 签名，不生成/提交 keystore。
2. 仅启用 ARM64（iQOO 13 目标设备）；APK 先用于本机测试。
3. Package/Unique Name 使用临时且稳定的反向域名标识；确认最终正式包名之前，不把它当作发布包名。
4. Export Preset 在 Android Editor 本机创建。export_presets.cfg 可能包含签名凭据，禁止提交到公开 GitHub 仓库。
5. 不启用 Gradle/Custom Build，不安装 Android Studio、JDK、SDK、NDK 或 GABE。
6. 导出成功后才进入 ENG-00F：独立安装、启动、退出和重启。

Godot 4.7 官方 Android 导出文档确认 Android Editor 导出不需要另装 OpenJDK/Android SDK；预构建 APK 模板与 Gradle 是不同路径。官方亦说明 Android 包名使用反向域名格式，导出 preset 应谨慎保管。
参考：
- https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html
- https://docs.godotengine.org/en/4.7/classes/class_editorexportplatformandroid.html


## 9. 2026-12-04 ENG-00G 核心路线实机反馈与 HUD 修复

用户确认已在当前独立 APK 中完成欢笑脉冲→种子落到蘑菇→主动跳上蘑菇→触发弹跳→空中调整方向→抵达高台，并看到对应左上角提示文字。故 ENG-00G 的核心路线可玩性获得首轮用户真机通过证据。用户同时发现提示文字有一部分被屏幕边缘遮挡。

已新增 Android HUD safe-area 标签脚本并接入首关 HUD/Instructions。脚本读取 DisplayServer.get_display_safe_area()，把物理屏幕坐标经 Viewport screen transform 转为视口坐标，再定位提示文字并约束可用宽度；非 Android 环境使用视口矩形回退。修改不触及 TouchControls 的触控命中区和冻结的物理参数。首关场景测试增加 3 项边界断言；后续 Godot 4.7.2 CI Run 47268521685 已全部通过（801/801）。用户明确表示无需为这次文字遮挡修复再次进行手机复测。

ENG-00G 尚未整体关闭：完成里程碑退出重进持久化、失败/越界检查点恢复和暂停恢复专项证据仍待补齐。

## 10. 2026-12-04 HUD 修复与自动化回归结论

HUD safe-area 标签已接入首关 `HUD/Instructions`。Android 通过 `DisplayServer.get_display_safe_area()` 获取无遮挡区域，并使用 Viewport screen transform 转换物理屏幕坐标；非 Android 使用视口回退。该修复不改变 TouchControls、触控命中区域和冻结的移动/跳跃/相机/脉冲/弹跳参数。

Godot 4.7.2 Stable Runtime Validation Run **47268521685**：completed / success，commit `77e740cf2e0f11a97b3cc4a7ffdfbc3033f2acbd`。总计 **801/801 assertions passed，0 failed**：
- InputRouter 41
- TouchControls layout 49
- Player runtime 79
- Seed bounce integration 483
- First encounter scene 76（含 HUD 安全区域断言）
- Completion zone physics 18
- Progress repository 30
- LevelFlow save transaction 25

自动化首关场景已实际跑通欢笑激活、种子落地、玩家主动跳跃、蘑菇弹跳、高台完成、SaveRepository 读回，以及完整场景卸载/重载后完成状态和阿笑记忆恢复。存档专项和完成区域边界专项均重新执行并通过。

注意：此前 HUD 边界测试使用 Godot headless 默认 64×64 窗口，导致错误失败。现已将测试根窗口设置为 915×412 横屏逻辑尺寸，并对真实 Viewport.size 做边界断言；修正后的完整 CI 通过。旧失败是测试环境尺寸错误，不是运行时代码回归。

证据分层：
- 已有用户真机证据：APK 安装/首次启动/退出重启/横屏/后台恢复；首关核心玩法路线。
- 本次自动化证据：HUD 布局边界、完整首关、完成区物理边界、存档仓库和 LevelFlow save transaction。
- 尚缺真实设备证据：彻底结束 APK 进程后的完成进度恢复、失败/越界恢复、暂停恢复触控与存档、帧时间/温度/长时间运行，以及从 GitHub 干净恢复后的导入和导出。

用户已明确免除 HUD 文字修复后的再次手机复测。不得因此把未测的 Android 具体 safe inset 表现、进程重启持久化或性能数据写成实机通过。ENG-00J 仍未通过，继续按 Android-first 计划推进。


## 11. 2026-12-04 存档跨进程自动化增强

新增两个独立 Godot 进程测试：writer 进程提交已完成关卡快照；随后 reader 进程重新启动并从相同 `user://` 目录读取快照，验证 revision、checkpoint、完成里程碑与种子有效落地里程碑。

Godot 4.7.2 Stable CI Run **47268924137**：completed / success，commit `0c81617ff883f6e97c2a1fa5333c7073449220f7`，总计 **810/810 assertions passed，0 failed**。新增跨进程 writer 2/2、reader 7/7。

该证据证明 Linux CI 下磁盘存档能跨 Godot 进程重启保留；不能等同于 Android 系统杀进程/应用冷启动实测。ENG-00J 仍未通过，仍需真实设备验证完成高台后的冷启动恢复、失败/越界恢复、暂停恢复和性能。


## 12. 2026-12-04 首关完整状态冷进程恢复通过

跨进程持久化自动化已升级为真实首关场景 + LevelFlow 的完整恢复测试。Writer 进程通过 LevelFlow 保存种子激活、有效落地和高台完成；Reader 进程重新启动并实例化首关场景，验证完成状态、已保存标志、无 dirty、种子 BounceReady、三项里程碑及“进度已保存”HUD 均正确恢复。

Godot 4.7.2 Stable CI Run **47269291558**：completed / success，commit `cafde3836cb02ca56f17652c1a11826156d388da`，总计 **815/815 assertions passed，0 failed**。跨进程 Writer 6/6、Reader 8/8。

这证明 Linux CI 下完整 LevelFlow 状态可跨 Godot 进程重启恢复，但不是 Android APK 的系统杀进程实机证据。ENG-00G 的自动化持久化证据已充分；仍需在真实设备上针对性确认一次完成高台后彻底结束 APK、重新启动时完成状态保留。HUD 遮挡修复已按用户授权不再安排单独手机复测。ENG-00J 仍未通过。


## 13. 2026-12-04 Android APK 完成存档冷启动真机验收通过

用户在 Android 系统设置中对 APK 执行“强行停止”，再从桌面重新启动。重新进入后仍看到“世界回应了你的微笑”及“进度已保存”。因此，**完成高台后的完成状态跨 Android APK 进程退出与重新启动恢复已由用户真机确认通过**。

该结果与 Godot 4.7.2 Stable CI Run `47269291558` 的 815/815 完整 LevelFlow 冷进程恢复测试形成互补。ENG-00G 的完成存档冷启动专项通过；但 ENG-00G 整体仍需失败/越界恢复证据，ENG-00H 最新 HEAD 干净恢复和 ENG-00I 性能/温度采样仍未完成，ENG-00J 暂不准入。


## 14. 失败/越界恢复自动化证据核对

首关集成测试在 815/815 CI 中已验证：只有确认的有效落地里程碑才能重建 BounceReady；重生取消持续按住的表达输入；清空移动方向、待处理跳跃和外部冲量；回到已登记检查点；不伪造落地事件；连续两次越界恢复均回到同一权威检查点。

因此，**失败/越界恢复自动化通过**。Android 真机的越界体验与检查点恢复仍未验收；不得把自动化结果扩大为真机通过。
