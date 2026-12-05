# Ordinary Interaction / HUD Lifecycle Audit — 2026-12-05

## Scope

Reviewed the ordinary interaction target registry and both HUD presenters for detach/re-entry safety, stale service references, and event subscription cleanup. Changes are scoped to lifecycle handling; interaction selection/range/priority tuning and gameplay movement parameters are unchanged.

## Findings and repairs

### 1. InteractionHudPresenter retained a focus subscription while detached

The presenter subscribed to `InteractionSystem.focus_changed` in `_ready()` without disconnecting in `_exit_tree()`. A detached-but-live presenter could continue changing a TouchControls instance that no longer belonged to its active scene. Re-entry also relied on the original ready-time connection.

**Repair:** the presenter now resolves its current scene services through one binding helper, connects idempotently on initial entry/re-entry, disconnects on exit, clears the contextual interaction button while detached, and immediately re-renders the current focus when re-entered.

### 2. InteractionSystem retained player/camera references across scene detach

The ordinary interaction system did not clear actor/camera references or focus when leaving the scene tree, and did not re-resolve exported NodePaths when re-entering.

**Repair:** actor and camera are resolved by a shared helper on initial ready and subsequent entry. Exit cancels the current focus and clears actor/camera references. Interaction sequence monotonicity and registered live targets are retained; re-entry recomputes focus from the current actor and valid registrations.

### 3. Ordinary target unregister left an obsolete tree-exit callback connected

Each target registration connected an anonymous bound Callable, but unregister erased only the registry entry. Repeated companion detach/re-entry could leave obsolete callbacks attached to the same still-live target.

**Repair:** the exact exit Callable is now stored in the registration record and disconnected during explicit unregister. Actual target tree exit remains one-shot and removes the registry entry.

### 4. LevelCompletionPresenter retained LevelFlow subscriptions while detached

The completion presenter connected to four LevelFlow events in `_ready()` without a symmetric exit disconnect. It could update a stale Label after detachment and did not explicitly restore subscriptions after re-entry.

**Repair:** all four subscriptions are now connected idempotently through a binding helper and disconnected symmetrically on exit. Re-entry resolves the current LevelFlow/Label and immediately renders an already-completed state. The original default label text is retained across re-entry.

## Regression coverage

The first-encounter scene test now verifies:
- InteractionHudPresenter disconnects while detached, cannot receive focus updates, reconnects on re-entry, and restores the current focus state.
- LevelCompletionPresenter disconnects all four LevelFlow event handlers while detached and reconnects them exactly on re-entry.
- InteractionSystem clears actor/focus references on exit, resolves the current actor on re-entry, and recomputes focus from live targets.
- A-Xiao's ordinary interaction unregister disconnects its exact target tree-exit callback.

## Validation

Godot 4.7.2 Stable CI: [Run 47455310553](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47455310553), completed / success.

- InputRouter: 41/41
- TouchControls layout: 49/49
- Player runtime: 89/89
- Pulse idempotency lifetime: 8/8
- Seed bounce integration: 483/483
- First encounter scene: 101/101
- Completion zone physics: 18/18
- Progress repository: 30/30
- LevelFlow save transactions: 25/25
- Cross-process persistence writer: 6/6
- Cross-process persistence reader: 8/8

**Total: 858/858 assertions passed, 0 failed.**

The workflow reported only existing non-blocking notices: the nested `prototype/godot-gate0` project is ignored by the root project scan, and `actions/checkout@v4` emits a Node.js 20 deprecation warning. No Godot parse, scene-instantiation, test, or cleanup failure occurred in the final run.

## Device impact

No Android phone retest is required for this lifecycle-only change. Touch geometry, input routing semantics, movement, jump, camera, expression pulse, seed bounce, save schema, and APK export settings were not modified.
