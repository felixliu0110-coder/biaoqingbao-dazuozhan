# Android-first 开发路线与 ENG-00 执行计划 v0.1

> 日期：2026-12-04  
> 状态：执行路线已确定；Godot 4.7.2 Stable Android Editor 对当前正式工程的完整导入、运行、导出与真机闭环仍待逐项验证。  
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
- 最新已验证代码提交：`5937ab06a1157984c16ce5f1e88abdc4b6ee394a`。
- 精确 GitHub Actions：Run `47250149865`，Godot 4.7.2 Stable，735/735 自动化断言通过。

这些内容属于**技术灰盒与自动化验证资产**，不等于已经完成正式美术、正式关卡体验、完整第一章或 Android 真机验收。此前 Godot 4.8 RC1 的 Gate 0 最小工程 APK 证据，只适用于当时的独立最小工程和 4.8 RC1；不能替代当前分支、Godot 4.7.2 Stable 的实机验证。

## 4. 手机端 ENG-00 验收顺序

| 阶段 | 验收内容 | 当前状态 |
|---|---|---|
| ENG-00A | iQOO 13 上确认 Godot Android Editor 精确版本为 4.7.2 Stable，并可正常启动 | 版本基线已选；当前工程导入前再核对 |
| ENG-00B | 从当前 GitHub 工作分支取得工程，导入根目录 `project.godot`，完成资源导入与关闭/重开 | 待测 |
| ENG-00C | 打开默认首关灰盒，确认无脚本/资源错误并可在编辑器内运行 | CI 自动化通过；手机实机待测 |
| ENG-00D | 在目标设备完成移动、视角、跳跃、欢笑、情境交互的多指触控验证 | 待测 |
| ENG-00E | 使用与 Godot 4.7.2 匹配的 Android 导出模板，通过非 Gradle 路径生成 Debug APK | 当前工程待测 |
| ENG-00F | APK 独立安装、启动、退出重启；确认不依赖编辑器 | 当前工程待测 |
| ENG-00G | 实机完成欢笑脉冲→种子响应→有效落地→主动跳上蘑菇→弹跳→抵达高台→完成存档；再验证失败恢复和重载 | 自动化闭环通过；手机实机待测 |
| ENG-00H | 干净恢复：从 GitHub 当前分支重新取得工程，重复导入、运行和导出 | 当前工程待测 |
| ENG-00I | 汇总真实设备、帧率、帧时间、温度、存档、暂停恢复与失败恢复证据 | 待测 |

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

## 7. 下一步

1. 先完成根目录工程、默认主场景、HUD/触控布局和 Android 显示设置的只读审查。
2. 对可能影响真机的项目设置先写明理由与测试方法，不凭桌面模拟猜测安全区、屏幕方向或触控尺寸。
3. 整理一份最小手机验收步骤；当当前分支版本达到可测条件时，再通知用户执行 ENG-00B 至 ENG-00D。
4. 根据实机结果决定是否调整 UI 安全区与布局；物理参数保持冻结。
