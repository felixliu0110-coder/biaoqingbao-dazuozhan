# Phase 4 — Prototype 4.1-R 静态代码审查记录

> 审查日期：2026-12-01
> 审查对象：交接总档内嵌的 Prototype 4.1-R Phase 3 源码
> 审查类型：源码静态审查 + Node 自动化回归
> 注意：不是玩家体验验收报告，也不是移动端真机验收报告。

## 1. 本次源码来源与复现

本次从用户提供的《表情包大作战_项目全量交接总档_Prototype4.1-R_Phase3》提取以下文件到临时工作目录：

- prototype/engine.js
- prototype/app.js
- prototype/index.html
- prototype/styles.css
- prototype/test-engine.js
- package.json
- docs/PROTOTYPE-4.1R-REBUILD.md

源码来自交接档中“当前文件内容”章节。没有将其称为原始 Prototype 4.1，也没有把交接档之外的 93/93 历史报告当成本次测试。

执行命令：

```bash
node prototype/test-engine.js
```

提取后的原始 Phase 1–3 测试：**56/56 PASS**。

## 2. 本次发现并修复的代码问题

### P1 — Combo Feint 会连续重复触发

**复现路径：**

```text
laugh → laugh → laugh → love
→ skeptic → not_bro → skeptic → continue
→ love → clown → neutral → not_bro → continue
```

在获得两条同 NPC personal discoveries 后，NPC 对第一半套路的防守计数达到 2。第一次使用不同表达触发 feint 后，旧逻辑没有消耗/重置防守累积；因此后续每一个不匹配表达都会重复触发“防错了一半”，让一次喜剧反差变成重复提示。

**修复：** feint 成功后将该组合的 over-defense buildup 计数归零。NPC 必须重新建立部分防守，之后才可能再次防错。

**新增回归测试：**
- feint 之后紧接着的不同表达不应重复触发；
- NPC 重新建立两次部分防守后，允许再次触发 feint。

### P1 — Discovery 提示在后续每次点击时重复弹出

**原因：** app.js 的 showDiscovery() 只检查 session.discoveries 的最后一项是否存在。只要本局曾经产生过一条 discovery，之后每次 choose() 都会再次显示同一提示，即使当前回合没有新发现。

**修复：** choose() 在调用 Engine.choose() 前记录 discovery 数量，只在本回合新增 discovery，或发生 overturned/countered 事件时，才调用 showDiscovery()。

### 修复后测试

**58/58 PASS**，其中包含原 56 项测试与新增 2 项 Phase 4 回归测试。

## 3. 仍待体验验证的问题

以下问题不应靠开发者主观判断宣布通过。

### P1 — 关键体验缺少真实玩家证据

目前没有第一次接触游戏的独立测试者记录。尚不能判断玩家是否自然理解：
- 表达按钮与 NPC 回应的关系；
- NPC 是否在记住玩家的行为；
- 玩家是否意识到自己改变了 NPC 的判断；
- personal/combined discovery 是否来自自己的探索；
- partial counter 与 combo feint 是否可感知。

**处理：** 依照 Phase 4 玩家体验验证方案进行 5–8 人测试，至少 5 人完成全流程。测试主持人不得解释内部机制。

### P2 — 玩家文案暴露了过多机制术语

当前提示包含“判断漏洞”“两个不同的判断漏洞”“你发现了它的判断漏洞”等表达。它们准确描述了开发者机制，却会让玩家感觉在读系统说明。

**建议：** 把反馈改为角色当下的自然反应，例如迟疑、改口、承认猜错、误判后的尴尬；把发现的因果留在玩家可观察的前后行为中。不要在弹窗中直接讲解 trap/hypothesis 结构。

### P2 — 当前界面仍是调试实验室，不是最终游戏 UI

- 标题为“整活实验室”；
- 暴脾气/冷脸旁观者切换器直接暴露在主界面；
- “它现在怎么理解你 / 它正在怎么想”两张解释卡默认常驻；
- discovery 区块仍偏成就提示；
- 缺少正式场景、角色动作、自然的探索入口和章节流程。

这对机制实验可接受，但不能作为第一章最终 UI 验收。

### P2 — 移动端安全区与触控细节未完成

- viewport 未设置 `viewport-fit=cover`；
- 页面未使用 `env(safe-area-inset-*)` 处理刘海与底部安全区；
- 没有 iOS/Android 真机记录；
- 尚未核验单手可达性、连续点击反馈、窄屏长文案、滚动遮挡和系统字体放大。

表达按钮当前最小高度为 64px，尺寸本身达到 44px 目标，但不能据此判定移动端验收通过。

## 4. Phase 4 当前状态

| 项目 | 状态 |
|---|---|
| 交接档源码提取 | 已完成 |
| 原始 56 项测试重跑 | 56/56 PASS |
| 两项缺陷复现 | 已完成 |
| 两项缺陷修复 | 已在临时工作副本完成 |
| 新增回归测试 | 2 项，已通过 |
| 修复后自动化测试 | 58/58 PASS |
| 独立玩家测试 | 未执行 |
| iOS/Android 真机验收 | 未执行 |
| Phase 4 正式通过 | 未通过 / 待验收 |

## 5. 下一步执行顺序

1. 将本次确认的原型源码及 58 项测试作为明确版本提交到 GitHub feature 分支，并远端回读核验。
2. 对玩家文案进行角色化改写，不在玩家 UI 中解释 hypothesis/trap 等内部机制。
3. 建立可填写的观察记录模板，按既定任务脚本进行 5–8 人玩家测试。
4. 根据玩家真实反应修复 P0/P1，再复测。
5. 使用真实 iOS/Android 设备完成移动端专项验收。
6. 所有条件满足后，才形成 Phase 4 通过结论并进入 Phase 5。

**结论：本次确认并修复了两个代码层面的反馈问题；自动化测试为 58/58 PASS。但 Phase 4 尚未通过，因为玩家体验与真机验收证据仍然缺失。**
