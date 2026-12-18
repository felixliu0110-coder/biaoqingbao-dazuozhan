extends SceneTree
## R5 moss-recovery confirmation policy tests (chapter01).
##
## Production semantic under test (host.gd): entering the moss trigger only opens
## a pending contact; recovery is confirmed after 6 consecutive stable-grounding
## frames on MossRecoveryGround, a broken chain resets the run counter, an
## abandoned pending times out after 30 frames, and the confirmed lock for a run
## survives the abort/restore/respawn of that run and resets only when a fresh run
## begins.
##
## Two layers:
## - State-machine unit steps: the host's own pending/clear/region/poll helpers are
##   driven directly. Only the motor snapshot fact is injected through the motor's
##   private snapshot field; no production file, signal, collider or scene node is
##   modified.
## - Real-physics integration: a genuine vertical drop onto the moss shelf is
##   captured through the connected production trigger and host callbacks.
##
## Synthetic distortions that the current physics cannot produce as a standalone
## trajectory (air-only graze, sub-6-frame brief contact, immediate slide-off)
## are covered by the deterministic injected sequences below; the off-line N=6/T=30
## matrix probe (gorge_confirm_param_probe_test.gd) records the real-trajectory FP/FN
## evidence.
##
## Overlap facts are kept separate from injected snapshot facts: a real
## PhysicsServer overlap reads trigger.overlaps_body(player); the motor._snapshot
## injection below only drives the grounded/floor/tick fact and never claims to be
## a physics overlap.
##
## A2 gap (not covered by design): a stale trigger overlap that persists into a
## fresh run after respawn cannot be produced by the current fixture or public
## interfaces (the respawn teleports the player to the checkpoint, outside the
## trigger volume). It is left uncovered here; no production test hook is added
## and this case must not be reported as verified.

var _passed: int = 0
var _failed: int = 0

const MOSS_INSIDE := Vector3(0.0, -4.75, -31.5)
const MOSS_SPAWN := Vector3(0.0, -3.5, -31.5)
const OUTSIDE_REGION := Vector3(0.0, 0.6, 4.0)

var _moss_id := 0
var _main_id := 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://tests/fixtures/chapter01_encounter_integration_fixture.tscn") as PackedScene
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	var save := scene.get_node("SaveRepository") as SaveRepository
	save.save_file_path = "user://chapter01_moss_recovery_test.json"
	save.delete_snapshot()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await physics_frame

	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var host := scene.get_node("Chapter01EncounterHost") as Chapter01EncounterHost
	var trigger := scene.get_node("LittleTimidRootGorge/RouteEvidence/MossRecoveryTrigger") as Area3D
	var moss_ground := scene.get_node("LittleTimidRootGorge/Geometry/MossRecoveryGround") as StaticBody3D
	var main_ground := scene.get_node("Ground") as StaticBody3D
	var encounter := scene.get_node("LittleTimidRootGorge/RouteEvidence/EncounterController") as LittleTimidEncounterController
	var checkpoint := scene.get_node("Checkpoint") as Checkpoint

	_moss_id = moss_ground.get_instance_id()
	_main_id = main_ground.get_instance_id()

	_expect(host._initialized, "chapter host validates and binds every shared recovery dependency")
	_expect(is_instance_valid(host._recovery_ground) and host._recovery_ground == moss_ground,
		"recovery host resolves the MossRecoveryGround collider")

	# Open a genuine encounter run so the pending/lock lifecycle has a run to bind.
	host._on_encounter_bounds_body_entered(player)
	await process_frame
	_expect(encounter.is_run_active(), "fixture starts an active encounter run before recovery cases")

	# ---- Unit: 5 valid frames do not confirm (N=6 rejects short contact) ----
	_arm_pending(host, motor, 0)
	for tick in range(1, 6):
		_step(host, motor, player, true, _moss_id, tick, MOSS_INSIDE)
	_expect(host._recovery_valid_run == 5, "five moss-grounded frames leave the consecutive run at 5")
	_expect(not host._recovery_confirmed_this_run, "five frames do not confirm recovery")
	_expect(host._recovery_pending, "the short contact keeps the pending contact armed")

	# ---- Unit: a broken valid chain resets the run counter ----
	_arm_pending(host, motor, 10)
	for tick in range(11, 14):
		_step(host, motor, player, true, _moss_id, tick, MOSS_INSIDE)
	_step(host, motor, player, false, 0, 14, MOSS_INSIDE)
	_expect(host._recovery_valid_run == 0, "one airborne frame breaks the moss-grounded chain")
	_expect(not host._recovery_confirmed_this_run, "the broken chain does not confirm recovery")

	# ---- Unit: airborne graze never accumulates a valid run ----
	_arm_pending(host, motor, 20)
	for tick in range(21, 25):
		_step(host, motor, player, false, 0, tick, MOSS_INSIDE)
	_expect(host._recovery_valid_run == 0, "airborne frames do not accumulate a grounded run")
	_expect(not host._recovery_confirmed_this_run, "an airborne graze does not confirm recovery")

	# ---- Unit: leaving the region clears the pending contact ----
	_arm_pending(host, motor, 30)
	_step(host, motor, player, true, _moss_id, 31, MOSS_INSIDE)
	_step(host, motor, player, true, _moss_id, 32, OUTSIDE_REGION)
	_expect(not host._recovery_pending, "leaving the recovery region clears the pending contact")
	_expect(host._recovery_valid_run == 0, "leaving the region resets the consecutive run")

	# ---- Unit: T=29 still inside the timeout window, pending survives ----
	_arm_pending(host, motor, 0)
	for tick in range(1, 30):
		_step(host, motor, player, false, 0, tick, MOSS_INSIDE)
	_expect(host._recovery_pending, "elapsed 29 frames keeps the pending contact before T=30")
	_expect(host._recovery_valid_run == 0, "airborne frames do not accumulate a grounded run")
	_expect(not host._recovery_confirmed_this_run, "the T=29 pending does not confirm recovery")

	# ---- Unit: T=30 without stable grounding clears the pending contact ----
	_arm_pending(host, motor, 0)
	for tick in range(1, 31):
		_step(host, motor, player, false, 0, tick, MOSS_INSIDE)
	_expect(not host._recovery_pending, "a pending contact without stable grounding times out at T=30")
	_expect(not host._recovery_confirmed_this_run, "the timed-out pending does not confirm recovery")

	# ---- Unit: grounded on the main ground inside the moss region is rejected ----
	# The floor identity must be the MossRecoveryGround; standing on main_ground
	# while still inside the moss x/z region must not accumulate a valid run.
	_arm_pending(host, motor, 50)
	for tick in range(51, 55):
		_step(host, motor, player, true, _main_id, tick, MOSS_INSIDE)
	_expect(host._recovery_valid_run == 0, "a non-moss floor identity keeps the valid run at 0")
	_expect(not host._recovery_confirmed_this_run, "a main-ground contact inside the region does not confirm recovery")

	# ---- Unit: the overlap fallback does not arm without a real PhysicsServer overlap ----
	# The overlap fact here is the real trigger.overlaps_body(player) query, not an
	# injected snapshot. The player is moved outside the volume and the physics frame
	# settles before reading it.
	host._clear_recovery_pending()
	player.global_position = OUTSIDE_REGION
	player.force_update_transform()
	await physics_frame
	_expect(not trigger.overlaps_body(player), "fixture places the player outside the trigger volume before the fallback check")
	host._poll_recovery_pending()
	_expect(not host._recovery_pending, "the fallback does not arm pending without a real PhysicsServer overlap")
	_expect(not host._recovery_confirmed_this_run, "the fallback-only check does not confirm recovery")

	# ---- Unit: the sixth valid frame on the T=30 boundary confirms before timeout ----
	# Five airborne frames open the timeout window, five moss-grounded frames rebuild
	# the run, and the sixth valid frame lands exactly on tick T0+30. The production
	# order checks the confirmation run before the timeout, so confirmation wins.
	_arm_pending(host, motor, 0)
	for tick in range(1, 25):
		_step(host, motor, player, false, 0, tick, MOSS_INSIDE)
	for tick in range(25, 30):
		_step(host, motor, player, true, _moss_id, tick, MOSS_INSIDE)
	_expect(host._recovery_valid_run == 5, "five moss-grounded frames reach run 5 before the boundary frame")
	_step(host, motor, player, true, _moss_id, 30, MOSS_INSIDE)
	_expect(host._recovery_confirmed_this_run, "confirmation takes priority over the T=30 timeout on the same frame")
	_expect(not host._recovery_pending, "a confirmed contact clears the pending contact")
	# Reset the confirmed lock through the production fresh-run path before the real-physics case.
	host._start_encounter_run_if_needed()
	_expect(not host._recovery_confirmed_this_run, "the fresh run resets the previous confirmation lock")
	_expect(not host._recovery_pending, "the fresh run starts with no pending contact")

	# ---- Integration: a real drop onto the moss shelf confirms once and returns to checkpoint ----
	player.global_position = MOSS_SPAWN
	player.force_update_transform()
	var recovered := false
	for tick in range(120):
		await physics_frame
		if not encounter.is_run_active() and player.global_position.z > 0.0:
			recovered = true
			break
	_expect(recovered, "the real moss-shelf landing confirms recovery and returns the player toward the checkpoint")
	_expect(not encounter.is_run_active(), "recovery aborts the active encounter run")
	_expect(host._recovery_confirmed_this_run, "the confirmed recovery lock is set for this run")
	_expect(not host._recovery_pending, "the confirmed recovery clears the pending contact")
	_expect(absf(player.global_position.x - checkpoint.global_position.x) < 0.05
		and absf(player.global_position.z - checkpoint.global_position.z) < 0.05,
		"the recovered player settles at the chapter checkpoint")
	_expect(not _in_moss_region(player.global_position), "the recovered player is no longer on the moss shelf")

	# Real PhysicsServer overlap observation across the two-frame suppression window.
	# These overlaps_body reads are real physics queries, not injected snapshot facts.
	# The player is teleported outside the trigger volume; the stale overlap cache must
	# clear on the next frame and stay clear once the suppression window ends.
	var overlaps := [trigger.overlaps_body(player)]
	var suspended_after := [host._entry_poll_suspended_frames]
	for i in range(4):
		await physics_frame
		overlaps.append(trigger.overlaps_body(player))
		suspended_after.append(host._entry_poll_suspended_frames)
	_expect(overlaps[1] == false, "the stale trigger overlap clears on the first physics frame after respawn")
	var clear_after_window := true
	for i in range(suspended_after.size()):
		if suspended_after[i] == 0 and overlaps[i]:
			clear_after_window = false
	_expect(clear_after_window, "the trigger overlap stays clear after the suppression window ends")

	# ---- Lock: the same confirmed run refuses a second trigger entry ----
	# The lock is run-scoped: a fresh gorge run earns its own qualification (covered
	# below). Within the already-confirmed run, a repeat body_entered edge must not
	# re-arm the pending contact. This is a direct unit call into the production
	# body_entered callback; it is not a real physics contact.
	host._clear_recovery_pending()
	host._on_moss_recovery_trigger_body_entered(player)
	_expect(not host._recovery_pending, "the confirmed lock blocks a repeat trigger entry from re-arming pending")

	# ---- Fresh run: the next encounter run earns independent recovery qualification ----
	host._start_encounter_run_if_needed()
	_expect(encounter.is_run_active(), "a fresh encounter run begins after recovery")
	_expect(not host._recovery_confirmed_this_run, "the fresh run clears the previous recovery lock")
	_expect(not host._recovery_pending, "the fresh run starts with no pending contact")
	host._poll_recovery_pending()
	_expect(not host._recovery_pending, "the fresh run does not re-arm pending from a cleared physics overlap")
	encounter.abort_run(&"moss_recovery_test_cleanup")
	await process_frame

	save.delete_snapshot()
	scene.free()
	print("")
	print("Chapter 01 moss recovery tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _arm_pending(host: Chapter01EncounterHost, motor: CharacterMotor, tick: int) -> void:
	_inject(motor, false, 0, tick)
	host._clear_recovery_pending()
	host._begin_recovery_pending()


func _step(
	host: Chapter01EncounterHost,
	motor: CharacterMotor,
	player: CharacterBody3D,
	grounded: bool,
	floor_id: int,
	tick: int,
	pos: Vector3
) -> void:
	player.global_position = pos
	player.force_update_transform()
	_inject(motor, grounded, floor_id, tick)
	host._poll_recovery_pending()


func _inject(motor: CharacterMotor, grounded: bool, floor_id: int, tick: int) -> void:
	var phase := MotorSnapshot.VerticalPhase.GROUNDED if grounded else MotorSnapshot.VerticalPhase.FALLING
	motor._snapshot = MotorSnapshot.new(
		grounded,
		phase,
		false,
		false,
		Vector3.ZERO,
		Vector3.UP,
		false,
		tick,
		0,
		floor_id,
		0
	)


func _in_moss_region(pos: Vector3) -> bool:
	return absf(pos.x) <= 4.0 and pos.z >= -36.5 and pos.z <= -26.5


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
