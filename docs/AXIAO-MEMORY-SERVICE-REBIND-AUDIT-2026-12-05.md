# A-Xiao Memory and Runtime Service Rebinding Audit — 2026-12-05

## Scope

Reviewed the boundary between A-Xiao's temporary expression-learning sequence, persisted relationship/learning milestones, and runtime service references across scene detach/re-entry and service replacement.

## Findings and repairs

### 1. Scene re-entry reused stale cached service references

A-Xiao's prior `_enter_tree()` called `_register_scene_hooks()` but did not resolve its exported NodePaths again. If Player, InteractionSystem, ExpressionSystem, LevelFlow, VisualRoot, or SpeechBubble had been replaced while A-Xiao was detached, the companion could keep an obsolete reference and fail to observe the active scene.

**Repair:** added `_resolve_scene_references()`, called on initial `_ready()` and every re-entry after initialization. The helper refreshes all six exported NodePath references before registration/subscription. Existing `_exit_tree()` cleanup disconnects the old expression source and unregisters the old interaction target; the new entry then binds to the current services idempotently.

### 2. Persistent learning and temporary learning progress were kept separate

The persisted fact remains `a_xiao_learned_not_to_assume` in the existing `ProgressSnapshot.confirmed_milestones` whitelist. Partial laugh count, per-instance PulseToken deduplication, speech timers, and animation phase remain transient and are not written to save data. This is intentional: only the completed cognitive change is a durable shared experience.

No new save schema, parallel save file, affinity score, or generic NPC-memory framework was introduced.

### 3. Post-learning behavior needed explicit regression protection

The companion must continue to react after learning without re-counting or re-writing the completed milestone. A companion-only expression event must also remain presentation-only and must not mutate world challenge state or player motion.

**Coverage added:** tests assert that a post-learning laugh leaves the milestone revision and learning count unchanged, does not alter seed state or motor velocity, and that a laugh outside reaction range is ignored.

## Regression coverage

The first-encounter scene test now verifies:
- A-Xiao stops receiving expression events while detached and reconnects once after re-entry.
- Replacing ExpressionSystem while A-Xiao is detached causes A-Xiao to disconnect from the obsolete service and subscribe to the replacement.
- The retired expression service remains owned by the test scene until teardown; no detached test node is leaked.
- Post-learning laughter does not repeat the milestone write.
- A companion-only event cannot change seed state or player velocity.
- Out-of-range laughter is ignored.
- Existing full-scene reload behavior restores the learned response from the persisted milestone.

## Validation

Godot 4.7.2 Stable CI: [Run 47455929661](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47455929661), completed / success.

- InputRouter: 41/41
- TouchControls layout: 49/49
- Player runtime: 89/89
- PulseToken lifetime: 8/8
- Seed bounce integration: 483/483
- First encounter scene: 108/108
- Completion-zone physics: 18/18
- Progress repository: 30/30
- LevelFlow save transactions: 25/25
- Cross-process persistence writer: 6/6
- Cross-process persistence reader: 8/8

**Total: 865/865 assertions passed, 0 failed.**

No Godot script/runtime ERROR or ObjectDB/resource leak was reported in the successful run. The only non-blocking notice was the existing nested `prototype/godot-gate0` project being ignored during the root project scan.

## Device impact

No Android retest is required for this lifecycle/memory-boundary change. No touch geometry, movement/jump/camera tuning, pulse mechanics, seed-bounce behavior, save schema, or APK export settings changed.
