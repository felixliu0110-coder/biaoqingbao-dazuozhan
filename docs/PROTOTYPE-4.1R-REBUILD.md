# Prototype 4.1-R 重建记录

## 来源与边界

原 Prototype 4.1 源码不存在，因此本版本不是源码考古恢复，而是依据既定产品规格重新构建。

真实代码起点：Prototype 0.2。

## Phase 1 已确定规格

### Relationship

| expression | value |
|---|---:|
| love | +8 |
| laugh | -1 |
| skeptic | -1 |
| not_bro | -1 |
| neutral | 0 |
| clown | 0 |
| continue | 0 |

Relationship 不作为玩家可见分数。

### NPC

- `hothead`：暴脾气，重视态度、容易被挑衅、会记仇。
- `bystander`：冷脸旁观者，更重视规律和观察。

NPC 使用数据驱动 profile，不再硬编码为单一 NPC。

### Interpretation

`expressionMeanings` 描述表达本身的语义；`interpretationKey/Text` 描述 NPC 当前如何解释玩家行为。

### Prediction

- hothead：第 4 回合后，高频 dominant expression 达到 3 次即可形成 prediction。
- bystander：最近两个表达相同后形成 recent prediction；没有新重复模式时保留旧 prediction。

### Hypothesis / Belief

Hothead：
- repeated laugh → `player_intent_tease`
- repeated continue → `player_intent_control`
- repeated skeptic/not_bro → `player_intent_challenge`
- laugh + love → `player_intent_care_suspicious`

Bystander：
- repeated laugh → `player_intent_habit`
- prediction break → `player_intent_pattern_test`
- repeated continue → `player_intent_control`

当前阶段只建立判断，不实现 overturn/counter。

## 测试

Phase 1 建立新的测试套件，不追求恢复历史 185 条测试。

当前：37 个 Phase 1 核心测试场景全部通过。


## Phase 2 — Player Discovery（已完成）

本阶段在 Phase 1 基础上加入“推翻 NPC 判断 → NPC 学会 → 玩家发现”的最小闭环。

### 已实现
- hypothesis 增加 confidence。
- 5 条明确的可推翻路径：
  - 暴脾气：tease → ❤️；challenge → 你继续；control → 🤨。
  - 冷脸旁观者：habit → 😐；pattern_test → 你继续。
- 第一次有效推翻：`hypothesisEvent=overturned`。
- 推翻后仅抑制一次预测，不清空 NPC 已有记忆。
- `exploitationCount`、`lastOverturnedHypothesis`、`learnedTraps`。
- 同一已学习套路再次触发：`hypothesisEvent=countered`，提示“这招我见过。”，不再产生新的判断漏洞。
- `personalDiscoveries` 最多 5 条，按 NPC + trapKey 去重。
- 个人发现记录保存实际被推翻的旧 hypothesis，而不是被当前动作改写后的 hypothesis。
- UI 首次发现使用“等一下……刚才不一样”并提示回想/复刻实验。

### 当前未进入 Phase 2
- 跨局长期记忆持久化
- style / identity / meta hypothesis
- combined discovery
- combo counterplay / feint
- selective memory
- signature play / signature break

### 当前真实测试基线
Phase 1 + Phase 2：**50/50 PASS**。
测试覆盖首次推翻、重复套路反制、一次性 prediction suppression、旧 hypothesis 捕获、个人发现去重/上限、NPC 隔离等。


## Phase 3 — Discovery relationships

Phase 3 deliberately adds only the next layer of player learning:

`personal discovery → second distinct discovery → combined discovery → partial NPC recognition → possible over-defense / feint`

Constraints:
- combined discovery requires at least two distinct trap keys from the same NPC;
- it is not a combat combo, skill, class, equipment, or numeric reward;
- NPC recognition defends only one half of the pattern;
- reordered behavior is not automatically treated as the same combo;
- no cross-NPC combination;
- long-term persistence, selective memory, identity rewrite, signature play and meta hypothesis remain outside this phase.

Verification: 56/56 core tests pass.
