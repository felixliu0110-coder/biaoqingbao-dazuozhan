# Gate 0：开发环境与引擎决策记录 v0.2

> 更新日期：2026-12-03  
> 状态：**引擎方向已选 Godot 4.7.2 Stable；桌面编辑器与 Android 生产链路仍待验证。**  
> 本文件 v0.2 取代 v0.1 的“先手机编辑器验证、再双引擎对照”路径。

## 1. 当前技术决策

项目唯一生产引擎基线：
- Godot 4.7.2 Stable；
- Windows x86_64 Standard（非 .NET）桌面编辑器；
- GDScript；
- Android 目标采用 Mobile Renderer；
- Android ARM64 为首要目标架构，最终导出配置待确认。

不再安装或制作 Unity 6 + URP 对照工程。Godot 4.8 RC1 手机端样本保留为历史实验，不升级为生产版本。

完整选型理由、版本依据、风险、开源项目参照和回退条件见：
[单引擎技术决策：Godot 4.7.2 Stable v0.1](ENGINE-DECISION-GODOT-4.7.2-v0.1.md)。

## 2. 决策依据

项目当前是 Android 优先、小规模第三人称 3D 动作探索游戏。首个切片重点为玩家移动/跳跃、第三人称摄像机、多指触控、欢笑脉冲、目标解析、共振种子状态机、受控弹跳、失败恢复和本地存档。

Godot 4.x 的 CharacterBody3D、Camera3D、PhysicsDirectSpaceState3D、Area3D、GDScript、场景系统和 Android 导出能力覆盖首个切片所需基础功能。项目现有核心架构契约保持引擎无关，正式实现时按状态所有权和依赖方向映射到 Godot 节点/脚本。

Unity 在商业资产、动画生产工具、移动端 SDK 和人才生态方面有优势，但当前项目没有已确认的 Unity 独占需求；为避免维护两套工程及更重的工具链，停止 Unity 并行评估。

## 3. 官方版本与平台依据

截至 2026-12-03，Godot 官方归档将 4.7.2 标记为 Stable，4.8 为 RC1。生产基线因此固定为 4.7.2 Stable，不采用预览版。

- Godot 4.7.2：[官方归档](https://godotengine.org/download/archive/4.7.2-stable/)
- Windows 下载：[官方页面](https://godotengine.org/download/windows/)
- 系统要求：[官方文档](https://docs.godotengine.org/en/stable/about/system_requirements.html)
- Android 导出：[官方文档](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)
- 许可：[Godot MIT License](https://godotengine.org/license/)

Windows 主机环境已盘点：Windows 11 Pro、i5-12500H、15.63GB RAM、Intel Iris Xe、Git 2.55.0。D 盘剩余 166.54GB，项目已迁移到 D 盘。该硬件可以开始轻量 Godot 3D 桌面验证，但不预先保证编辑器视口性能或目标 Android 帧率。

## 4. 目标设备与历史证据

目标设备：iQOO 13 / Android 16。

已有 Godot Android Editor 4.8 RC1 最小工程的部分导入、运行、触控、APK 导出/安装、重启和 ZIP 恢复证据。它只证明该实验样本在预览版上的有限可行性，不证明 Godot 4.7.2 桌面版、正式生产工程或完整玩法通过。

不得卸载、覆盖或破坏现有手机 4.8 RC1 样本。后续目标机回归使用正式构建包。

## 5. Gate 0 单引擎工作包

| 工作包 | 内容 | 当前状态 |
|---|---|---|
| ENG-00A | Windows PC 环境盘点与项目路径 | 已取得盘点；D 盘路径确认 |
| ENG-00B | Godot 4.7.2 桌面编辑器启动、版本识别、渲染初始化 | 未测 |
| ENG-00C | 最小工程导入、运行、关闭重开 | 未测 |
| ENG-00D | 正式工程骨架与模块映射 | 未开始 |
| ENG-00E | Android 导出模板与必要构建依赖 | 未测 |
| ENG-00F | APK 构建、iQOO 13 安装启动 | 未测 |
| ENG-00G | 核心闭环、性能、稳定性、存档与干净恢复 | 未测 |
| ENG-00H | 正式工程准入 | 未通过 |

## 6. 执行与停止规则

- 先下载 Godot 4.7.2 Stable Windows x86_64 Standard（非 .NET），解压至 `D:\Projects\biaoqingbao-dazuozhan\engines\Godot-4.7.2`。
- 首先只验证桌面编辑器启动、Mobile 渲染初始化、最小工程导入和运行。
- 暂不安装 Unity、Android Studio、Android SDK、NDK 或独立 JDK；等桌面编辑器验证通过后，再按 Android 导出实际依赖配置最小工具链。
- 若 Mobile Renderer 在 Intel Iris Xe 或目标设备出现可复现问题，先建立最小复现，再评估 Compatibility Renderer。
- 若 Godot 出现持续、可复现且无法合理解决的核心阻断，暂停正式工程扩张，才重新评估其他引擎。
- 不以编辑器启动、桌面运行、APK 构建、真机启动或玩家体验中的任一项替代其他验收。

**当前状态：Godot 4.7.2 Stable 已选；ENG-00 验证未完成；正式 3D 工程尚未通过准入。**
