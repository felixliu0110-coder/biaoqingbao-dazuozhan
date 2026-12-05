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