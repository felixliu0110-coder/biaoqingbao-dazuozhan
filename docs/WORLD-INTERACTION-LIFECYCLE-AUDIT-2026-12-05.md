# World Interaction / Scene Lifecycle Audit — 2026-12-05

## Scope

Read-only review followed by focused lifecycle repairs on the current Android-first Godot 4.7.2 branch. The review covered expression target registration, WorldInteraction, TargetResolver handle validation, LevelFlow fact subscriptions, and scene detach/re-entry behavior.

## Findings

### 1. ExpressionTargetRegistration did not restore registration after re-entry

The helper registered its target in `_ready()` and unregistered in `_exit_tree()`. Godot does not call `_ready()` again when the same node is re-added unless explicitly requested. A still-live target could therefore remain absent from TargetResolver after a temporary detach.

**Repair:** registration is now centralized in an idempotent helper. Initial registration occurs in `_ready()`; subsequent tree entries register again in `_enter_tree()`; `_exit_tree()` unregisters. The helper re-resolves its resolver and target NodePaths before registration.

### 2. WorldInteraction kept receiving events while detached and did not reconnect on re-entry

The previous implementation connected `ExpressionSystem.pulse_released` only in `_ready()` and had no matching `_exit_tree()` disconnect. A detached-but-live WorldInteraction could still settle pulses. Re-entry did not provide an explicit reconnection boundary.

**Repair:** runtime NodePaths are re-resolved on re-entry, the pulse signal is connected idempotently, and the subscription is disconnected on exit. Rebinding to a different ExpressionSystem disconnects the previous source first. The PulseToken ledger is intentionally retained across temporary detach/re-entry; it is cleared only by the explicit session-boundary API, which now also invalidates old TargetHandles.

### 3. A new interaction session did not invalidate old TargetHandles

The old session reset cleared the resolution cache and WorldInteraction ledger, but TargetResolver's per-target generations remained unchanged. A previously issued TargetHandle could therefore still pass `validate_handle()` after a session reset if its target remained registered.

**Repair:** WorldInteraction now starts an explicit resolver session boundary. TargetResolver clears cached resolutions and advances the generation for every still-live registered target, replacing each target-exit callback with the new generation. Old handles become invalid while current target registrations remain available.

### 4. LevelFlow remained subscribed to gameplay facts while detached

LevelFlow previously connected to CharacterMotor, ResonanceSeed, and CompletionZone in `_ready()` without disconnecting on exit. A detached LevelFlow could continue consuming old scene facts, while a re-entered instance had no explicit service re-resolution/reconnection contract.

**Repair:** scene service references are resolved through one helper. Signal hooks are connected idempotently on initial setup and re-entry, and disconnected symmetrically on exit. Re-entry does not reload or reset the in-memory progress snapshot.

## Regression coverage

The first-encounter scene test now removes and re-adds:
- the seed's ExpressionTargetRegistration helper, checking resolver membership is removed and restored;
- WorldInteraction, checking its expression subscription is disconnected and restored;
- LevelFlow, checking all four gameplay fact subscriptions are disconnected and restored.

Existing PulseToken idempotency behavior remains unchanged. No movement, jump, camera, pulse, or seed-bounce tuning values were changed.

## Validation

Godot 4.7.2 Stable GitHub Actions runs:
- Scene lifecycle regression: [47454502682](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47454502682)
- Session-boundary stale-handle regression: [47454703553](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47454703553)

- Workflow conclusion: completed / success.
- InputRouter: 41/41
- TouchControls layout: 49/49
- Player runtime: 89/89
- Pulse idempotency lifetime: 8/8
- Seed bounce integration: 483/483
- First encounter scene: 90/90
- Completion zone physics: 18/18
- Progress repository: 30/30
- LevelFlow save transactions: 25/25
- Cross-process persistence writer: 6/6
- Cross-process persistence reader: 8/8

**Latest total: 847/847 assertions passed, 0 failed.**

The only observed non-blocking workflow warning was the existing GitHub Actions notice that `actions/checkout@v4` targets Node.js 20, which is deprecated on the runner. No Godot parse, scene-instantiation, test, or cleanup failure was reported.

## Remaining boundary

This audit proves automated scene-tree detach/re-entry behavior in the Godot 4.7.2 CI environment. It does not replace Android APK verification. No new phone action is required because this change does not alter touch layout, movement, camera, physics tuning, or exported project configuration.
