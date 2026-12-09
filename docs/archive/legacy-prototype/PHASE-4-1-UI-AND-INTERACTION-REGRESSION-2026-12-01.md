# Phase 4.1 — 体验界面与交互回归实施记录

初始实施日期：2026-12-01；后续更新：2026-12-02
目标版本：Prototype 4.1-R Phase 3 → Phase 4.3
状态：源码已同步 GitHub feature 分支；最新自动化回归 61/61 PASS，GitHub Actions 成功。

## 本轮实际修改

### 1. Combo Feint 防错累积消耗

文件：`prototype/engine.js`

一次成功触发 feint 后，将当前组合识别的防守累积 `recognition.count` 归零。NPC 需要重新建立两次部分防守，才可能再次防错。

目的：避免玩家在一次成功变化之后，连续多个表达都触发同一防错事件，造成喜剧反馈疲劳。

### 2. Discovery 只在事件发生时显示

文件：`prototype/app.js`

点击表达前记录 discovery 数量。只有本回合产生新 discovery，或出现 overturned/countered 事件时，才显示 discovery 提示。避免旧 discovery 在后续每一次点击时重复弹出。

### 3. 玩家界面信息分层

文件：`prototype/index.html`

- 页面标题从“整活实验室”调整为“表情森林 · 初遇”。
- 暴脾气/冷脸旁观者选择器收进折叠的“开发测试：切换角色”区域。
- “它目前的感觉 / 它心里正在琢磨”收进默认折叠的信息区，避免机制解释抢在角色互动之前。

### 4. 移动端基础适配

文件：`prototype/index.html`、`prototype/styles.css`

- viewport 增加 `viewport-fit=cover`。
- 页面使用 `100dvh` 并处理顶部、底部 safe-area inset。
- 主要操作按钮保留 64px 高表达按钮，通用操作按钮至少 48px。
- 底部操作区加入安全区感知的 sticky 布局。
- 小屏幕下缩小场景边距和卡片内边距。

这些是代码层的基础适配，不代表已经通过 iOS/Android 真机验收。

## 自动化验证

执行命令：

```bash
node --check prototype/engine.js
node --check prototype/app.js
node --check prototype/test-engine.js
node prototype/test-engine.js
```

结果：
- JavaScript 语法检查：通过。
- 初始回归：56/56 PASS。
- Combo Feint、Discovery 修复后：58/58 PASS。
- 文案与玩家自由结束回合修复后：**61/61 PASS**；最新结果由 GitHub Actions 复核。

新增测试：
1. feint 成功后立即使用其他表达，不得重复触发同一 feint。
2. NPC 重新建立两次部分防守后，允许再次触发 feint。

## 2026-12-02 Phase 4.3 补充修复

发现原型强制至少完成 4 次表达才允许结束一局，这与自由离开原则冲突。现已移除最低回合数门槛：玩家可在第 0、1、2、3 回合或之后任意结束；0 回合结束时显示非惩罚性文案。新增静态 UI 回归测试，验证旧门槛不存在，且结束操作可直接进入结束态。

- GitHub Actions：`https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/46836632695`
- 61/61 测试通过，日志中包含 `PASS 61: player can end a session before four expressions`。

## 尚未完成 / 不得宣称通过

- 尚未在真实浏览器进行完整交互验收。
- 尚未完成 iOS/Android 真机、刘海屏、系统字体放大、单手可达性验收。
- 尚未进行 5–8 名独立玩家的体验测试。
- 因此 Phase 4 仍为进行中，不得进入 Phase 5 正式实现。

## 下一步

1. 将完整本地原型源码和测试同步到 GitHub 分支，并逐文件回读核验。
2. 在浏览器和真实手机验证本轮界面修改。
3. 进行独立玩家测试，收集原话与行为记录。
4. 修复 P0/P1 后完成 Phase 4 验收。
