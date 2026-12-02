# 表情包大作战

> **简单的脸，复杂的世界。**

《表情包大作战》是一款以**表达与理解**为核心的轻量表情生命冒险游戏。

玩家不是单纯收集 Emoji，也不是在 AI 聊天窗口里和 NPC 斗智。玩家通过探索、表达、回应和选择，与表情生命共同经历事情；经历沉淀为记忆，记忆改变角色，角色变化继续推动冒险。

## 当前项目状态（2026-12-02）

- **当前开发分支**：`reconstructed/prototype-4.1-r-phase7-k`
- **当前原型名称**：Prototype 4.1-R（重建版，不是原始 4.1 源码恢复）
- **当前优先阶段**：Phase 4 — Player Experience Verification
- **自动化回归**：61/61 PASS；GitHub Actions 已在 Node.js 22 下通过语法检查和完整测试，最近一次运行：[46836632695](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/46836632695)
- **前序会话曾报告**：93/93；对应旧运行环境和日志未复核，不作为当前基线
- **当前 GitHub 分支内容**：v1.0 项目总纲、GDD、世界观、角色、玩法、MVP、Phase 4 测试方案、阿笑行为规格，以及 Prototype 4.1-R 源码与测试
- **Prototype 源码**：已从 2026-12-01 全量交接档提取并同步到当前 GitHub feature 分支；`package.json`、重建说明、`prototype/` 五个源码/测试文件均已逐文件回读核验，GitHub Actions 自动回归成功
- **main**：保留原始 Design Baseline v0.1，不在本次工作中修改

## 当前最高优先级文档

1. [项目总纲与开发路线图 v1.0](docs/PROJECT-MASTER-PLAN-v1.0.md)
2. [Phase 4 玩家体验验证方案](docs/PHASE-4-PLAYER-EXPERIENCE-VERIFICATION-v1.0.md)
3. [阿笑正式行为规格 v0.1](docs/CHARACTER-A-XIAO-BEHAVIOR-SPEC-v0.1.md)
4. [Phase 4 静态代码审查记录](docs/PHASE-4-STATIC-AUDIT-2026-12-01.md)
5. [Phase 4.1 界面与交互回归记录](docs/PHASE-4-1-UI-AND-INTERACTION-REGRESSION-2026-12-01.md)
6. [Phase 4.2 玩家可见文案审查](docs/PHASE-4-2-PLAYER-FACING-COPY-AUDIT-2026-12-02.md)
7. [Prototype 自动化回归工作流](.github/workflows/prototype-tests.yml)
8. [Phase 4 玩家观察记录模板](docs/PHASE-4-PLAYER-OBSERVATION-TEMPLATE.md)

以上 v1.0 文档用于统一当前产品方向与阶段状态。原始 Design Baseline v0.1 仍完整保留在 `main` 的基线 commit `44f360a8e2e211970bf777a814374afc1805c7e2` 中；本 feature 分支上的 GDD、WORLD、CHARACTERS、GAMEPLAY、MVP 已更新为当前 v1.0 方向。

## 核心法则

1. **表达律**：被表达的事物，会获得意义。
2. **经历律**：经历会改变表达。
3. **记忆律**：被真正记住的生命，不会真正消失。

> **表情可以复制，经历无法复制。**

## 核心体验循环

`发现表情生命 → 理解它的表达 → 互动/表达对决 → 产生经历 → 形成记忆 → 角色改变 → 探索新的关系与世界`

一次角色互动目标约 3–5 分钟；第一章整体体验目标约 10–15 分钟。两者不是同一个时长指标。

## 原始 MVP 方向

- 1 张地图：表情森林
- 2 个可操作角色：阿笑、小怂
- 3 个核心敌人：吓人团、模仿者、空壳
- 1 个完整章节：第一章《你为什么笑？》
- 表达对决、经历成长、表情簿和第一章剧情

大型世界服务器、复杂 PVP、公会、抽卡、商城、UGC 暂不进入首版核心范围。

## 开发顺序

- Phase 4：玩家体验验证（当前优先）
- Phase 5：长期记忆与玩家身份
- Phase 6：游戏框架与存档
- Phase 7：世界与角色体验
- Phase 8：第一章纵切片
- Phase 9：内容扩展
- Phase 10：产品化与发布

## 工程与交付原则

- 设计先于实现；实现后必须真实测试。
- 严格区分已确定、已设计、已实现、自动化测试通过、体验验收通过。
- 不把历史测试数字当作本次测试结果。
- 不直接修改 `main`；开发在 feature/reconstruction 分支进行。
- 每次提交后回读远端文件并核对 SHA。
- Prototype 4.1 原始源码已丢失；4.1-R 是基于 0.2 真实起点和既定规格重建的版本。

## 原始设计文档

- [GDD](docs/GDD.md)
- [世界观](docs/WORLD.md)
- [角色](docs/CHARACTERS.md)
- [核心玩法](docs/GAMEPLAY.md)
- [视觉规范](docs/VISUAL-BIBLE.md)
- [MVP](docs/MVP.md)
- [第一章流程](design/flows/chapter-01-flow.md)
