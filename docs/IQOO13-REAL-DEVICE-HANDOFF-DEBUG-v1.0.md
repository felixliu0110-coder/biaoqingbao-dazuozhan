# iQOO 13 真机交接包（Debug / 当前冻结基线）

> 项目：表情包大作战  
> 分支：`reconstructed/prototype-4.1-r-phase7-k`  
> 交接基线：CI #1331 对应提交 `d96ae3ea74326d31ca5218859f24c64a867b754d`  
> 引擎：Godot 4.7.2 Stable；项目配置声明 Godot 4.7  
> 设备：iQOO 13（由实际操作人填写 Android 版本）  
> 性质：真机验收说明，不是验收通过报告。所有勾选必须由手机实际操作人回填。

## 0. 冻结与安全边界

- 只在 `reconstructed/prototype-4.1-r-phase7-k` 工作，不修改 `main`。
- 移动、跳跃、相机、角色尺寸参数冻结。本交接阶段不调整它们。
- 不生成发布包；只允许本地导出 Android **Debug APK**。
- 不配置 Release keystore，不导出 Release APK。
- `export_presets.cfg` 是本机导出配置，必须保持未跟踪；不要提交。
- Headless CI 只作为自动化证据，不能替代触屏、显示、设备性能和真实路线验收。
- 设备侧每项由操作人填写 PASS / FAIL / BLOCKED，并附必要截图/录屏；没有反馈保持 TODO。

## 1. 手机 Godot Editor 导入与启动

### 版本要求

优先使用 **Godot 4.7.2 Stable Android Editor**，与当前项目基线一致。导出模板也必须与编辑器版本完全匹配。

如果手机目前只有 4.8 RC/其他高版本：
1. 不要卸载、覆盖或降级现有编辑器，也不要让较新版本直接覆盖唯一工程副本。
2. 先将分支 ZIP 解压到新的独立目录，再用该编辑器打开副本。
3. 如果编辑器提示项目格式升级/资源重写，取消并停止；不要保存迁移结果覆盖原始分支副本。改用匹配版本的编辑器后再继续。
4. 真机结果必须记录实际 Godot 版本；非 4.7.2 的结果不能标成“4.7.2 已验收”。

### 导入步骤

1. 从 GitHub 下载本分支当前 HEAD 的 ZIP（不要取 main），解压到手机可读写的独立目录。
2. 打开 Godot Android Editor → Project Manager → Import。
3. 选择解压目录中的 `project.godot`，导入并打开项目；等待首次扫描和资源导入完成。
4. 首次导入完成后，检查 FileSystem 中至少能看到：
   - `scenes/first_encounter_graybox.tscn`
   - `scenes/encounters/little_timid_root_gorge.tscn`
   - `scenes/characters/a_xiao_visual.tscn`
5. 不要把 `.godot/` 导入缓存复制回仓库，也不要手工改 `project.godot`。

### 应打开的场景与启动方式

**唯一默认启动入口：** `res://scenes/first_encounter_graybox.tscn`

依据：当前 `project.godot` 的 `run/main_scene` 明确指向该场景。它会加载玩家阿笑、触控 HUD、第一章遭遇和牵念运行时。不要把 Input Lab 或 Resonance Playground 当作本轮游戏入口。

- 从 Project Manager 打开项目后，点击编辑器右上角的运行项目（三角形 / Play）即可启动默认首关。
- 如需手动确认入口：在 FileSystem 打开 `scenes/first_encounter_graybox.tscn)，确认场景名为 `FirstEncounterGraybox`，再运行当前场景。
- `scenes/input_lab.tscn` 和 `scenes/resonance_playground.tscn` 是独立验证场景，不是本次验收入口。
- 第一次运行先确认横屏、阿笑和 HUD 正常显示；随后进入断根风道进行下文两条路线测试。

## 2. Android Debug APK 导出配置

### 导出模板

1. 在 Godot Editor 的 Editor / Manage Export Templates（或导出模板管理入口）安装与当前编辑器完全匹配的 Export Templates。
2. 确认模板安装完成；不要混用 4.8 RC 与 4.7.2 Stable 模板。
3. 打开 Project → Export，添加 Android preset。

### Android preset 必须值

| 项目 | 设置 |
|---|---|
| 平台 | Android |
| 构建类型 | Debug |
| 架构 | 只勾选 `arm64-v8a` |
| `armeabi-v7a` | 关闭 |
| `x86` / `x86_64` | 关闭 |
| Gradle Build | 关闭（非 Gradle） |
| Custom Build | 关闭 |
| Release 导出 | 不执行 |
| Release keystore | 不填写、不配置 |
| 包名 | 使用开发包名，例如 `com.felixliu.biaoqingbao.dev` |
| 输出 | 本机可写目录中的 `biaoqingbao-debug.apk` |

注意：
- Android APK 安装需要签名。使用 Godot 的 Debug 导出路径及其默认 Debug 签名即可；这不等于配置或使用 Release 签名证书。
- 不要切换到 Release 构建，不要填入正式发布 keystore、密码或别名。
- 非 Gradle / Custom Build 关闭是本轮固定条件；若编辑器要求额外 Gradle 工具链，先停止并记录，不临时改成 Gradle 方案。
- 导出后记录 APK 文件大小、导出结果、实际编辑器版本和对应 Git commit。不要把 APK 提交到仓库。

### `export_presets.cfg` 的仓库规则

仓库原本的 `.gitignore` 已忽略 `export_presets.cfg`。本交接修复会删除此前误跟踪的该文件；手机本地新增 preset 后，该文件只留在本机工作副本，不应出现在 Git diff / commit 中。

导出后检查 Git 状态：只能看到本地导出配置被忽略；不要强制 add `export_presets.cfg`。

## 3. 最短真机路线

两条路线都位于首关场景加载的 `LittleTimidRootGorge`（小怂断根风道）遭遇内。进入范围后 HUD 会提示点按“牵念”。牵念是**点按切换连接**：点按建立，抬指后保持；再点按主动断开。不是要求一直按住。

通用准备：
1. 从出生点向前接近断根风道，等待 HUD 出现牵念提示。
2. 将镜头对准藤蔓锚点，点按一次牵念；确认连接线出现。
3. 松开手指，确认连接仍在。不要持续按住牵念。
4. 观察小怂回应并向远端移动、固定锚点。安全风势下藤桥应变得稳定。
5. 全程记录 HUD 文字、连接线和桥体状态；如果路线未能按步骤推进，记录当时位置和提示，不修改冻结参数。

### 路线 A：直接跨越（`direct_bridge`）

1. **选择路线：** 从遭遇入口沿中间的 DirectApproach 直行，踩过 DirectEntry 区域。判定：本次路线选择为“直接跨越”；未先踩左侧观察坡。
2. **建立牵念：** 在起始藤端附近对准锚点，点按牵念。判定：连接线出现；抬指后仍保持；小怂进入回应/靠近状态。
3. **等待固定：** 让小怂到达远端藤端并固定；留意风势。判定：HUD 显示远端已固定，风势进入安全窗口时桥体明显趋稳。风势不安全时先等待，不要强行把不稳定桥面判为通过。
4. **跨桥：** 沿 BridgeDeck 向东侧（场景前方）走过桥面，保持正常移动；允许镜头观察。判定：脚下确实是桥面，角色没有掉落；跨过 BridgeCommit 后 HUD 出现“已安全通过藤桥”提示。
5. **抵达出口：** 继续走到 EastLanding 并进入东侧出口触发区。判定：HUD 显示“直接跨越”完成；本次路线结束。

### 路线 B：观察绕行（`observation_detour`）

1. **选择路线：** 从遭遇入口向左侧 ObservationSlope 移动并踩入 ObservationEntry。判定：路线选择为“观察绕行”；本次不再切换成直接跨越。
2. **观察站：** 沿观察坡到 ObservationStand，保持站稳。判定：系统记录观察站证据；小怂收到观察路线提示，后续根枝路线被激活。
3. **根枝通过：** 从观察坡转到 LowRootBranch，沿低根枝前进。判定：脚下为低根枝平台，跨过 RootBranchPass；不允许从空中跳过门槛或跨平台碰撞体来伪造路线证据。
4. **抵达锚点侧平台：** 沿根枝到 AnchorSidePlatform。判定：脚下为锚点侧平台，跨过 AnchorSideArrival。
5. **固定并稳定桥面：** 按通用准备建立牵念；等小怂固定远端、桥体进入安全稳定状态。判定：桥体稳定、玩家连接有效、小怂的固定贡献仍属于本次遭遇。
6. **共用桥段与出口：** 从锚点侧平台进入 BridgeDeck，跨过 BridgeCommit，再到 EastLanding / EastExit。判定：HUD 显示“观察绕行”完成。

### 两条路线共用的硬判定

- 路线证据按地面碰撞体与有序门槛采样；单次大跳不能连续跳过多个门槛。
- 必须在地面稳定落脚，不以空中穿过门槛作为通过。
- BridgeCommit 只在本次 run 的玩家牵念有效、小怂已固定远端、桥体处于稳定通行状态时成立。
- EastExit 必须在东侧落地区域实际落地并触发；仅仅看起来到了对岸不算完成。
- 路线结束后应看到明确完成提示：直接跨越 / 观察绕行。
- 若掉入苔垫或越界回出生点，本次尝试中止；重新进入遭遇后从头选择路线。

## 4. 真机验收清单

状态填写：TODO / PASS / FAIL / BLOCKED。Headless 状态只表示自动化覆盖，不代表设备 PASS。

### A. 必须先通过（进入基线冻结前）

| 勾选 | 真机检查项 | Headless 覆盖 | 真机判定标准 / 回填 |
|---|---|---|---|
| [ ] | 最新分支干净导入 | 部分：场景加载和资源路径测试；不覆盖 Android Editor 实际导入 | 项目成功打开、导入无红错、无资源丢失；版本/分支/commit：TODO |
| [ ] | 默认场景启动 | 是：首关场景加载与集成测试 | Play 项目进入 `first_encounter_graybox.tscn`，横屏、阿笑、HUD 可见：TODO |
| [ ] | Debug APK 导出/安装/启动 | 否：CI 不导出本机 Android APK | arm64-v8a Debug APK 成功导出、安装、独立启动：TODO |
| [ ] | MOVE + LOOK 双指并发 | 是：`touch_multitouch_integration_test.gd`（模拟 MOVE+LOOK） | 左手移动同时右手转镜头，移动不中断、镜头连续响应：TODO |
| [ ] | MOVE + TETHER 双指并发 | 是：独立 `touch_move_tether_multitouch_integration_test.gd`（模拟 MOVE+TETHER） | 一指移动、另一指点按牵念；两个指针职责不串线、不互相抢占：TODO |
| [ ] | 牵念点按后松指保持 | 是：`tether_session_controller_test.gd`、`tether_runtime_lab_test.gd`、遭遇运行时测试 | 抬起牵念手指后连接线仍在；再次点按才主动断开：TODO |
| [ ] | 移动期间连接持续 | 部分：状态机和输入并发逻辑；没有 Android 触摸采样 | 移动手指持续控制角色时连接不误断、不拖尾：TODO |
| [ ] | 转镜头期间连接持续 | 部分：目标解析/快照与 MOVE+LOOK、MOVE+TETHER 分项覆盖；没有设备渲染验证 | 转动镜头时连接仍有效，连接线端点跟随锚点和玩家：TODO |
| [ ] | 跳跃期间连接持续 | 部分：Tether 状态与玩家物理分别覆盖；没有设备触控并发实测 | 起跳、空中、落地全过程连接保持；HUD 不误报需要重新牵念：TODO |
| [ ] | 路线 A 直接跨越 | 是：路线 gate 顺序、地面碰撞体、桥稳定前置条件有 headless 测试；无设备操作证据 | 按路线 A 五步完成，出现“直接跨越”完成提示：TODO |
| [ ] | 路线 B 观察绕行 | 是：路线 gate 顺序、观察站/根枝/锚点侧平台顺序有 headless 测试；无设备操作证据 | 按路线 B 六步完成，出现“观察绕行”完成提示：TODO |
| [ ] | 桥面承载与过桥稳定性 | 部分：桥体物理、风势状态、角色承载与稳定门槛有 headless 模拟 | 真机持续站立/行走通过桥面，无穿透、弹飞、异常滑落或长时间抖动：TODO |
| [ ] | 阿笑双手四姿态可辨认 | 部分：四姿态、48 点/掌、≥1/3 表面外露且超出躯干 2cm；负向整掌埋入验证 | 手机实际镜头下 laugh/curiosity/startle/sharing 的左右手掌、手指都能辨认：TODO |
| [ ] | 失败/越界恢复 | 是：Motor reset、检查点、输入清理和恢复逻辑自动化；历史真机已有旧基线回出生点反馈 | 当前 commit 版本掉出边界/落入苔垫后回到出生点，旧牵念线与输入状态清除：TODO |

### B. 仅记录手感 / 性能（不作为上述功能逻辑的替代证据）

| 勾选 | 记录项 | Headless 覆盖 | 真机记录 |
|---|---|---|---|
| [ ] | 触控舒适度与误触 | 否：只能测路由，不测手指舒适度 | MOVE/牵念/跳跃/镜头按钮是否好按、误触次数：TODO |
| [ ] | 触控延迟与系统手势干扰 | 否 | 是否有明显输入延迟、边缘返回手势抢占：TODO |
| [ ] | 灰盒尺度与空间辨识 | 部分：几何尺寸、可达性和碰撞体有测试；手机屏幕比例感受无 | 台阶/桥宽/间隔/锚点距离是否直观：TODO |
| [ ] | 帧率与帧时间 | 否：headless 不代表设备 GPU 帧率 | 平均 FPS / 明显掉帧场景 / 可复现步骤：TODO |
| [ ] | 发热与长时间运行 | 否 | 连续游玩时长、温热/烫手位置、性能衰减：TODO |
| [ ] | 内存与后台恢复 | 部分：存档跨进程和状态恢复逻辑有测试；Android 系统回收不覆盖 | 切后台/返回/强停重启后的实际表现：TODO |
| [ ] | 手部/连接线遮挡与可读性 | 否：几何探针不做屏幕渲染感知 | 镜头角度、背景、桥体遮挡情况和截图：TODO |

## 5. 真机记录模板

- 手机型号：iQOO 13
- Android 版本：TODO
- Godot Android Editor 版本：TODO
- 分支：`reconstructed/prototype-4.1-r-phase7-k`
- 工程 commit SHA：TODO
- Debug APK SHA-256 / 文件大小：TODO
- 导出 preset：arm64-v8a / Debug / non-Gradle / Custom Build off
- 路线 A：TODO（PASS / FAIL / BLOCKED）
- 路线 B：TODO（PASS / FAIL / BLOCKED）
- 必须先通过项：TODO
- 性能/手感记录：TODO
- 截图或录屏链接：TODO
- 失败复现步骤：TODO

## 6. 证据分层与停止条件

1. Headless 绿色：只证明自动化断言成立。
2. Android Editor 导入/运行：证明手机编辑器能加载并运行当前工程。
3. Debug APK 安装/启动：证明导出包能独立运行。
4. 两条路线 + 输入并发：证明目标设备上的实际触控和玩法闭环。
5. 性能记录：描述设备表现，不替代玩法通过。

任一必须先通过项 FAIL/BLOCKED，先记录证据并停止宣称真机基线完成；不通过调整移动、跳跃、相机或角色尺寸来换取通过。所有结果由实际操作手机的人回填。
