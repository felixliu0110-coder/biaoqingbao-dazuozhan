# 《表情包大作战》3D 技术方案评估 v0.1

> 状态：技术评估计划。Unity 与 Godot 均未冻结；尚未创建正式 3D 工程或完成设备性能测试。

## 1. 技术目标

交付真正可在 Android / iOS 手机运行的第三人称 3D 冒险游戏。技术方案要支持：
- 实时 3D 场景、角色控制、摄像机和动画；
- 触屏输入、物理碰撞、环境交互；
- 表达能力、角色行为和章节流程；
- 本地存档与版本迁移；
- 资源加载、性能监控和移动端构建。

## 2. 引擎候选

### Unity（产品能力候选；需桌面环境）
优势方向：成熟移动端生态、C#、URP、角色动画、物理、资源管理、设备构建和大量开发资料。
需要验证：工程体积、资源管线复杂度、目标手机帧率、授权/版本政策和团队实际操作能力。

### Godot（当前手机端验证候选）
优势方向：开源、轻量、可自主掌控。
需要验证：目标移动设备的 3D 性能、插件和资源生态、动画与资源生产流程、长期维护成本。

## 3. 当前技术判断（2026-12-02）

目前不应只凭“行业常见”就冻结 Unity。需要把项目成本、真实开发设备、移动端效果和长期维护放在一起判断。Gate 0 的最新结论与验证门槛见 [开发环境与引擎决策记录 v0.1](GATE-0-ENVIRONMENT-AND-ENGINE-DECISION-v0.1.md)。

| 维度 | Unity 6 + URP | Godot 4.x |
|---|---|---|
| 3D 移动游戏生态 | 更成熟，商业项目与移动端工具链广 | 能力完整，生态规模较小 |
| 费用 | Unity Personal 当前免费；官方列出的资格门槛为年收入/融资不超过 20 万美元 | MIT 开源许可，无引擎订阅费 |
| 语言 | C# | GDScript；也可用 C#，但 Android 编辑器不支持 C#/Mono |
| Android 编辑器 | 无适合手机完整制作的官方编辑器工作流 | 有 Android Editor，可创建/开发/导出 2D/3D 项目；仍属 Early Access，手机 UX 不理想 |
| 移动渲染 | URP 是成熟移动端路线，仍需目标机测试 | Mobile renderer 可用于移动端；Forward+ 不适合作为低端手机默认路线 |
| 资源/插件 | 商业资产、插件和教程资源丰富 | 开源生态灵活，部分插件需自行验证 Android 支持 |
| 本项目风险 | 需要桌面开发/构建环境，项目设置和资源管线相对复杂 | 手机端工作流有早期访问限制；商业资源和部分插件需筛选 |

官方资料：
- Unity 价格与 Personal 资格：[Unity Plans & Pricing](https://unity.com/products)
- Unity Runtime Fee 已取消：[Unity Pricing Changes](https://unity.com/products/pricing-updates)
- Godot Android Editor 可在 Android 设备创建/开发/导出 2D/3D 项目，但仍为 Early Access，且不支持 C#/Mono、Forward+ 在编辑器中不推荐、手机 UX 有限制：[Godot Android Editor](https://docs.godotengine.org/en/latest/tutorials/editor/using_the_android_editor.html)
- Godot Android 导出流程：[Exporting for Android](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_android.html)
- Unity 6 Editor 支持的桌面系统要求：[Unity 6 System Requirements](https://docs.unity.com/en-us/engine/6000.0/manual/get-started/install-and-upgrade/getting-started-installing-unity/system-requirements)
- Godot 编辑器及导出项目的设备要求：[Godot System Requirements](https://docs.godotengine.org/en/stable/about/system_requirements.html)

### 当前建议

- **产品能力比较：** Unity 6 + URP 在第三人称 3D 动作、动画、移动端商业化和后续资产生产方面生态更成熟；若获得稳定桌面开发环境，应纳入正式对照。它的产品能力优势不等于当前可执行性优势。
- **设备现实约束：** 在当前以 Android 手机为主要开发设备的前提下，Godot Android Editor 是 Gate 0 的第一验证路径；官方支持 Android 端创建、开发和导出 2D/3D 项目，但它仍属 Early Access，不支持 C#/Mono、手机 UX 不理想，且 Forward+ 在编辑器中不推荐。它是当前最值得验证的路径，不是已证明可长期承担本项目的完整开发环境。
- **当前执行顺序：** 先按 [Gate 0 开发环境与引擎决策记录](GATE-0-ENVIRONMENT-AND-ENGINE-DECISION-v0.1.md) 实测 Godot Android Editor 的编辑、APK 导出、安装、运行和 Git 恢复链路；全部通过前不冻结引擎。若失败，再评估远程桌面/云端桌面是否可持续。
- **当前决策：** 暂不冻结引擎。当前优先级按“可执行性先验证、产品能力再对照”排序，不把 Unity 的生态优势写成当前手机端可直接使用的首选工作流。先明确实际可用的开发/构建环境，再用同一灰盒场景对照第三人称移动、摄像机、表达特效和 Android 构建。没有真实构建与设备记录，不做最终引擎结论。

## 4. 初步工程结构方向

- 引擎：Unity 6 + URP 与 Godot 4.x 均保留候选；当前优先验证 Godot Android Editor 是否能满足手机端开发约束，正式引擎未冻结。
- 渲染：风格化、低成本光照；避免首版依赖重型后处理。
- 逻辑：Unity 侧 C#；Godot 侧优先 GDScript，避免 Android Editor 的 C# 限制。
- 摄像机：第三人称跟随，支持触屏拖动和情境调整。
- 控制：成熟角色控制器或经验证的自定义控制器。
- 资源：灰盒优先，正式模型和场景后置。
- 存档：首版本地存档，数据结构版本化。
- 版本管理：GitHub feature branch；大体积美术资源需制定 LFS/资源库策略。


## 4.1 引擎无关核心架构

详细职责、状态机、输入数据流、能力生命周期、世界交互对象契约、存档边界与首个可玩闭环见 [3D 核心架构与最小可玩闭环规格 v0.1](3D-CORE-ARCHITECTURE-v0.1.md)。

玩家移动、跳跃、摄像机与触控输入的初始参数及 14 项灰盒验收用例见 [玩家控制器、跳跃与第三人称摄像机规格 v0.1](PLAYER-CONTROLLER-CAMERA-INPUT-SPEC-v0.1.md)。

弹性蘑菇、共振种子、欢笑脉冲目标解析、受控弹跳、目标平台容错与失败复位的对象状态机和 16 项物理验收用例见 [表情森林物理交互规格 v0.1](FOREST-PHYSICS-INTERACTION-SPEC-v0.1.md)。

当前架构先固定产品规则，不固定引擎 API：
- 输入层只输出玩家意图；角色运动由单一 Character Motor 结算；
- 表达能力通过 Target Resolver 找目标，再由 World Interaction 执行真实世界效果；
- 动画/音效/粒子只呈现结果，不拥有玩法规则；
- 关卡逻辑只记录已经成功发生的世界结果；
- 首个完整链路限定为“欢笑共振脉冲 → 种子响应 → 玩家借弹跳抵达高处”；
- 首切片先完成移动、跳跃、摄像机、触控、单一表达、快速复位和最小存档；物理闭环按蘑菇 → 种子 → 弹跳路线的顺序逐项实现与验证。
- 蘑菇/种子不得绕过 Character Motor 直接改写玩家运动；所有弹跳请求由 Motor 统一限幅和去重。
- 首版种子采用受限运动与明确状态机，不依赖完全自由的刚体碰撞来决定关键关卡结果。
- 物理状态和玩法判定由逻辑组件持有；形变、粒子、音效和触觉仅呈现反馈。

引擎冻结后再将这些职责映射到 Unity 组件或 Godot 节点。不得为了跨引擎而过度抽象，也不得在引擎未定时把设计规格误写成已经存在的工程代码。

## 5. 移动端质量目标（待设备基准验证）

先定义目标档位，再确定画质：
- 基准设备：由项目实际可用 Android 测试机确认；
- 帧率目标：优先稳定 30 FPS，性能余量允许后再评估 60 FPS；
- 画面：清晰轮廓、适度材质、克制后处理；
- 场景：控制可见物件数量、阴影成本、粒子数量和透明叠加；
- 加载：地图分区与资源异步加载；
- 触控：主要按钮有足够触控尺寸，适配安全区。

以上是目标，不代表已经达到。

## 6. 验证顺序

1. 确认可用开发设备、操作系统和构建环境；
2. 建立最小 Unity / Godot 对照验证；
3. 在目标 Android 设备上运行第三人称移动与摄像机；
4. 测试一个灰盒场景、一个角色动画和一个表达效果；
5. 测量帧率、内存、发热、包体和加载；
6. 根据真实结果冻结引擎与项目结构。

## 7. 不允许的技术捷径

- 不把网页 CSS 伪 3D 当作最终三维游戏；
- 不以桌面浏览器展示代替手机原生/游戏构建；
- 不先购买或制作大量正式资产再验证核心玩法；
- 不把旧 Prototype 的 JavaScript 架构直接扩展成 3D 游戏引擎；
- 不在没有设备测试的情况下宣称移动端性能达标。
