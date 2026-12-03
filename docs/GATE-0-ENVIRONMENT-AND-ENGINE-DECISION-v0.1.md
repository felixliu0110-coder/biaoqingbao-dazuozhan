# Gate 0：开发环境与引擎决策记录 v0.1

> 更新日期：2026-12-03  
> 状态：环境决策方案已形成；尚未在目标设备安装、运行或构建验证。  
> 决策边界：不冻结正式引擎，不开始正式 3D 内容制作。

## 1. 本次结论

项目当前已知约束是：主要开发操作需要考虑 Android 手机环境，不能假设用户有可用 PC。基于这一约束，技术验证顺序调整为：

1. **先验证 Godot Android Editor 能否在实际手机上承担最小 3D 原型开发和 Android 导出。**
2. Unity 6 + URP 继续保留为产品能力与商业生态上的强候选，但它的官方 Unity Editor 支持平台是 Windows、macOS、Linux 工作站/笔记本；没有桌面环境时，不把它列为当前可直接操作的路径。
3. Godot 通过 Gate 0 不等于正式引擎已冻结。必须继续通过移动、摄像机、物理、表达效果、稳定性和性能门槛。
4. 若 Godot Android Editor 在手机上无法稳定完成编辑/导出，暂停引擎冻结，转而评估可用的远程桌面/云端桌面开发环境；不以网页伪 3D 或旧 JavaScript 原型替代正式 3D 工程。

## 2. 官方能力核对

手机端编辑器的设备门槛不能只看“Android 5+ / OpenGL 3”这一宽泛安装说明。Godot 稳定版系统要求对原生 Android 编辑器给出更具体的参考：最低为 Android 7.0（Compatibility）或 Android 9.0（Mobile），编辑器最低 RAM 3 GB；手机端推荐 Android 11、RAM 6 GB、约 1.5 GB 存储空间。Mobile 渲染器要求 Vulkan 1.0 最低兼容，推荐 Vulkan 1.2。该项目将 6 GB RAM / Android 11 作为优先实测档位，而不是把最低要求误当成舒适开发要求。

官方稳定版系统要求：https://docs.godotengine.org/en/stable/about/system_requirements.html

### Godot Android Editor

Godot 官方 Android Editor 文档明确说明：Android 编辑器可在 Android 设备上创建、开发和导出 2D/3D 项目。官方同时标注该编辑器仍处于早期阶段。Android Editor 导出 Android 项目时不需要另行安装 OpenJDK 或 Android SDK；本项目首轮应优先采用预构建 APK 导出，暂不引入 Gradle 自定义构建。

已知限制包括：
- 不支持 C#/Mono；
- 不支持外部脚本编辑器；
- Forward+ 渲染器在 Android 编辑器中因性能问题不建议使用；
- 手机形态的 UX 尚未优化；
- 官方建议使用硬件键盘和鼠标改善操作体验；
- Android 编辑器可直接执行 Android 导出流程；若使用 Gradle 构建则另有配置步骤。

因此，若走手机端 Godot 验证，原型语言采用 GDScript，渲染器优先测试 Mobile；不引入 C#、GDExtension 或依赖外部脚本编辑器的工作流。

### Unity 6

Unity 6 官方 Editor 系统要求列出的桌面平台为 Windows、macOS、Linux，并要求工作站或笔记本形态，不支持把 Android 手机当作 Unity Editor 的直接替代环境。

Unity 仍有成熟的移动 3D、动画、资产与插件生态优势，但它当前需要一个真实可用的桌面开发/构建环境。远程桌面可以作为待评估替代方案，但必须先确认网络、输入延迟、图形性能、文件传输、构建和费用，不能把“理论上可以远程”当作现成能力。

### 官方来源

- Godot Android Editor（stable 文档）：https://docs.godotengine.org/en/stable/tutorials/editor/using_the_android_editor.html
- Godot Android Editor 下载页与当前稳定版本：https://godotengine.org/download/android/
- Godot Android 导出：https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
- Godot 系统要求：https://docs.godotengine.org/en/stable/about/system_requirements.html
- Godot Android 导出：https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_android.html
- Godot Android Editor 下载与操作提示：https://godotengine.org/download/android/
- Unity 6 系统要求：https://docs.unity.com/en-us/engine/6000.0/manual/get-started/install-and-upgrade/getting-started-installing-unity/system-requirements

## 2.1 手机端验证基线（2026-12-03）

Godot 官方 Android 下载页当前列出的稳定版为 **4.7.2（2026-08-18）**。首轮实测统一使用 stable 4.7.2，不使用 preview/dev 版本，避免版本差异干扰结果。

官方系统要求给出的 Android 编辑器参考值：最低约 3 GB RAM，推荐约 6 GB；最低系统为 Android 7（Compatibility）或 Android 9（Mobile/Forward+），推荐 Android 11；导出模板另需约 1.3 GB 安装后空间。实际是否流畅仍取决于 SoC、GPU、内存与同时运行的应用。

Android Editor 导出 APK 时，官方说明无需另装 OpenJDK 或 Android SDK；若使用 Gradle 导出，则需要额外配置。Godot Android Build Environment（GABE）仅在 Android/XR 编辑器采用 Gradle 导出时需要。首轮因此选择非 Gradle debug APK 导出，减少变量。

详细步骤、测试记录表与停止条件见 [Godot Android Editor 手机端验证手册 v0.1](GATE-0-ANDROID-EDITOR-TEST-RUNBOOK-v0.1.md)。


## 2.2 已确认的目标设备：iQOO 13

用户已通过手机“关于手机”页面截图确认当前测试设备配置为 **iQOO 13，16GB 运行内存 + 512GB 存储，Android 16**。截图还显示 Snapdragon 8 至尊版八核处理器（最高 4.32 GHz）、6150 mAh 电池，以及 50 GB 存储压缩信息。此前官方规格核对显示该机型采用 Adreno 830 GPU并支持多点触控。截图中的 50 GB 是系统显示的存储压缩信息，不应计入物理 RAM 或可用存储。当前剩余可用存储、OriginOS 具体版本号、GPU/Vulkan 驱动实际能力仍需实测或读取。

设备判断：
- 16 GB 物理 RAM 与 Snapdragon 8 Elite / Adreno 830 硬件档位明显高于 Godot Android Editor 官方最低/推荐参考门槛，值得直接进行手机端编辑器验证。Android 16 已由用户截图确认。
- 第一轮使用 Mobile 渲染器；若编辑器无法启动、出现 Vulkan 初始化错误或场景不稳定，再单独切换 Compatibility 对照。
- 不因手机是旗舰机就预先承诺编辑器操作体验、持续运行温度、APK 帧率或长期开发效率；这些仍需实测。
- 已记录系统 Android 16、物理 RAM 16 GB、机身存储 512 GB；仍需记录可用存储、OriginOS 完整版本号、Godot 完整版本号。扩展 RAM 不计入物理 RAM。
- 本项目已新增最小验证工程：[MemeBattle Gate 0 Godot starter](../prototype/godot-gate0/README.md)。工程只包含胶囊占位角色、地面、第三人称摄像机、左侧触控移动和右侧镜头拖动，未包含正式玩法。

官方设备规格：
- vivo 中国 iQOO 13 参数页：https://www.vivo.com.cn/vivo/param/iqoo13
- iQOO Global iQOO 13 参数页：https://www.iqoo.com/en/products/param/iqoo-13

## 3. 当前候选评估

| 评估维度 | Godot Android Editor | Unity 6 + URP |
|---|---|---|
| Android 手机直接编辑 | 官方支持，仍属早期阶段 | 不支持作为 Unity Editor 工作环境 |
| Android 导出 | Android 编辑器支持导出 | 需要桌面 Unity Editor 构建 |
| 语言与工具 | GDScript；无 C#/Mono；无外部脚本编辑器 | C#；成熟 IDE 与工具链 |
| 手机端操作 | UX 未针对手机优化，建议键鼠 | 需要桌面环境 |
| 3D 渲染验证 | 可做，但必须避开 Android Editor 中不推荐的 Forward+ 路线并实测 | URP 移动路线成熟，仍需真机测试 |
| 资产/插件生态 | 较小，逐项检查 Android 兼容 | 更成熟，商业资产丰富 |
| 当前环境匹配度 | **优先做 Gate 0 实机验证** | 有桌面环境后再进行公平对照 |

## 4. Gate 0 实施方案

执行顺序与逐项验收步骤已固化在 [Godot Android Editor 手机端验证手册 v0.1](GATE-0-ANDROID-EDITOR-TEST-RUNBOOK-v0.1.md)。本决策文件负责门槛与决策，验证手册负责实际操作与结果记录。

### G0-A：手机端编辑器可用性

目标：确认 Godot Android Editor 在实际手机上能否完成基本开发操作。

检查：
- 能否安装并启动编辑器；
- 能否创建并保存项目；
- 能否导入一个简单 3D 场景；
- 能否编辑 GDScript、保存场景并重新打开；
- 能否运行场景并观察编辑器与运行窗口的内存/稳定性；
- 是否需要外接键盘、鼠标才能达到可接受的操作效率；
- 长时间使用是否明显发热、卡顿或频繁重启。

结果必须记录：设备型号、Android 版本、Godot 版本、渲染器、操作方式、问题复现步骤。未实际运行一律记为“未测”。

### G0-B：最小 3D 场景导出

只做一块空白灰盒场景：
- 一个地面；
- 一个简单玩家占位体；
- 一个第三人称摄像机；
- 一个可移动输入；
- 不导入正式美术、不加入复杂物理、不制作完整森林。

验收：
1. 编辑器内可运行；
2. 可从 Android 编辑器导出 APK；
3. APK 可安装并在同一手机启动；
4. 触控或虚拟摇杆可驱动角色移动；
5. 关闭应用后再次启动无项目损坏；
6. 可从 Git 版本恢复项目并再次导出。

只有 1–6 全部有记录，才算通过“手机端最小构建链路”。

### G0-C：项目可维护性

验证：
- 项目目录可通过 Git 进行版本管理；
- 场景、脚本和资源文件可提交、回滚和恢复；
- 不依赖只存在于手机本地且无法备份的编辑器状态；
- 导出模板和 SDK 依赖可被重复获得；
- 关键资源不会因手机存储清理或编辑器更新丢失。

不要求用户手工执行 Git 命令作为默认工作方式；版本库管理仍按项目既定协作方式进行。若 Android 编辑器与现有 GitHub 工作流无法可靠协同，必须先解决同步策略再进入 Gate 1。

## 5. 手机端路径通过条件（不等于正式引擎冻结）

以下项目全部满足，只能说明“Godot Android Editor 手机端路径达到最小原型开发门槛”，不能单独冻结 Godot 为正式引擎，也不能直接启动正式 Gate 1：
- [ ] 手机端编辑器可稳定创建、编辑、保存、重开项目；
- [ ] GDScript 工作流可接受；
- [ ] Android APK 成功导出、安装、启动；
- [ ] 最小第三人称移动与摄像机在手机上可运行；
- [ ] Git 可恢复并重复构建；
- [ ] 无阻断性编辑器崩溃、资源丢失或导出错误；
- [ ] 目标设备运行记录已归档。

正式引擎冻结与进入 ENG-01，必须另外满足 [ENG-00 引擎决策与退出条件](ENG-00-ENGINE-DECISION-AND-EXIT-CRITERIA-v0.1.md)：完成可持续开发环境确认、Godot Stable 与 Unity 6 + URP 同条件灰盒对照、目标设备构建运行、决策矩阵和全部硬门槛。手机端局部通过不得替代该流程。

## 6. 远程桌面路线（备选，不预设可用）

如果手机端编辑器无法满足开发效率，下一候选是远程桌面/云端桌面：
- 必须实际验证远程桌面能否流畅操作 Unity Editor 或 Godot Desktop；
- 必须验证项目文件、Git、Android SDK、构建产物与设备安装链路；
- 评估持续费用、会话持久性、GPU 能力、网络延迟和文件备份；
- 不接受只能远程看画面、无法稳定编辑或构建的方案。

在完成实际试用前，此路线状态为“待评估”，不是已具备的环境。

## 7. 本阶段明确不做

- 不冻结 Unity 或 Godot；
- 不创建正式六区地图；
- 不制作正式角色模型、动画和美术资产；
- 不引入多人联机、云存档、商城或复杂 AI；
- 不将编辑器内运行视为 Android 真机验收；
- 不把设计文档或理论兼容性写成已实现。

## 8. Gate 0 结束后的下一步

若 Godot 手机端路径通过：保留其作为原型验证与真机测试工具；仍须按 ENG-00 决策总控文件完成桌面/远程环境确认及 Unity/Godot 同条件比较。不得仅凭手机端通过就启动正式生产 Gate 1 或冻结引擎。

若手机端路径失败或长期效率不足：记录具体失败点，再评估远程桌面/云端桌面路线；使用同一灰盒比较 Unity 与 Godot。ENG-00 全部通过前不创建正式生产工程。

**最终判断原则：选能让项目持续、可维护地做成真正 3D 手机游戏的工具链，而不是选名气最大或理论功能最多的引擎。**
