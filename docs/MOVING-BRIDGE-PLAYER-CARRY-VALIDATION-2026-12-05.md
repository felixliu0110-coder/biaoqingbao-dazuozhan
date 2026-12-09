# Moving Bridge Player Carry Validation — 2026-12-05

## Scope
This validation distinguishes a moving collision carrier from a platform that actually carries the player. It instantiates the real PlayerRuntimeLab host and LittleTimidRootGorge encounter, removes the lab floor, and measures the real CharacterBody3D through CharacterMotor snapshots after move_and_slide().

## Motor platform contract
CharacterMotor explicitly sets platform_floor_layers to 0xFFFFFFFF and platform_on_leave to PLATFORM_ON_LEAVE_ADD_VELOCITY. This makes moving-floor detection and last-platform velocity inheritance an explicit contract rather than an undocumented engine default. Existing floor_snap_length, jump, gravity, acceleration, and route evidence rules are unchanged.

## Automated physical coverage
- Real player settles on the authored BridgeDeck collider and Motor reports its instance ID.
- Stable residual sway: repeated physics frames verify grounded support and bounded bridge-local horizontal drift.
- Actual WindCycle GUST: repeated unstable motion verifies the player remains supported and is not materially displaced.
- Run end: bridge returns to authored rest rotation while the player remains supported.
- Jump leave: a fresh run exercises the normal Motor jump path from the moving platform and checks upward displacement plus finite resulting velocity.
- Motor reset: platform carry is cleared and the checkpoint transform is restored.

## Evidence boundaries
Passing Godot 4.7.2 CI proves automated physics behavior in the authored graybox only. It does not replace Android touch playtesting, frame-time/thermal measurement, final angular amplitude/frequency tuning, or a full encounter route on device.
## Godot 4.7.2 CI result

- Workflow Run `47484038745` (run #424): completed / success.
- Moving bridge player carry: **21/21 passed**.
- Full regression: **1164 assertions passed, 0 failed** across 23 test suites.
- Stable sway and GUST each retained grounded support and BridgeDeck collider identity for all 180 sampled physics frames; measured maximum bridge-local horizontal drift was 0.000 m in both segments.
- During run-end bridge restoration, the player remained supported for at least 100 of 120 sampled frames and the bridge returned to its authored rest rotation.
- The jump-leave probe measured the platform contact-point velocity before takeoff and confirmed that the resulting Motor velocity includes it within the test tolerance.
- Reset was checked immediately after `Motor.reset_motion()`, before gravity advanced another physics tick.

The Motor now preserves the last confirmed floor collider ID across grounded ticks that contain no new slide-collision record, and clears that cached identity as soon as the body is no longer grounded. This makes the snapshot represent continuous confirmed support without inventing a new collider during airborne frames.

## Clean rerun after removing temporary diagnostics

- Final source commit `8c3c7a19d7e7ec5ebb9a44bf2fedaef80f10a584` was revalidated by Workflow Run `47484181008` (run #425): completed / success.
- Full regression remained **1164 assertions passed, 0 failed** across 23 suites; moving bridge player carry remained **21/21 passed**.
- The final test file contains no temporary velocity trace output. Godot import, scene instantiation, every automated suite, and cross-process persistence writer/reader all completed successfully.
