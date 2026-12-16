extends SceneTree

## MSC-01 ~ MSC-12: isolate the three MotorSnapshot consumers (BounceSurface,
## CompletionZone, Chapter01RootOverlook) and verify they read grounding, floor
## identity, floor normal and speed facts from the MotorSnapshot rather than
## reaching back into the player body. The probe Motor returns an injected
## snapshot so each gate can be exercised in isolation; no real seeded flight
## or authored scene geometry is required here.

var _passed: int = 0
var _failed: int = 0
var _completion_events: int = 0


class SnapshotProbeMotor extends CharacterMotor:
	## Returns the injected snapshot instead of a physics-refreshed one so the
	## consumer under test can be driven through every gate deterministically.
	var probe_snapshot: MotorSnapshot

	func get_snapshot() -> MotorSnapshot:
		if probe_snapshot != null:
			return probe_snapshot.duplicate_snapshot()
		return super.get_snapshot()


class SeedProbe extends ResonanceSeed:
	## Minimal reservation stub so the bounce success path can commit without
	## the full seed state machine. State-machine semantics are covered by the
	## seed bounce integration test.
	func reserve_bounce_contact(_contact_token: StringName) -> bool:
		return true

	func commit_bounce_reservation(_contact_token: StringName) -> bool:
		return true

	func release_bounce_reservation(_contact_token: StringName) -> bool:
		return true

	func get_activation_token() -> StringName:
		return &"probe_activation"


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _run_bounce_cases()
	await _run_completion_cases()
	await _run_overlook_cases()

	print("")
	print("Motor snapshot consumers tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_snapshot(
	p_grounded: bool,
	p_floor_normal: Vector3,
	p_floor_collider_id: int,
	p_velocity: Vector3,
	p_landed_event_id: int = 0
) -> MotorSnapshot:
	return MotorSnapshot.new(
		p_grounded,
		MotorSnapshot.VerticalPhase.GROUNDED if p_grounded else MotorSnapshot.VerticalPhase.FALLING,
		false,
		false,
		p_velocity,
		p_floor_normal,
		false,
		0,
		p_landed_event_id,
		p_floor_collider_id,
		0
	)


# ---------------------------------------------------------------------------
# BounceSurface: MSC-01 ~ MSC-04
# ---------------------------------------------------------------------------

func _run_bounce_cases() -> void:
	var world := Node3D.new()
	world.name = "MscBounceWorld"
	root.add_child(world)

	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_collider.shape = capsule
	player.add_child(player_collider)
	world.add_child(player)

	var probe_motor := SnapshotProbeMotor.new()
	probe_motor.name = "CharacterMotor"
	player.add_child(probe_motor)
	probe_motor.set_physics_process(false)

	var valid_floor := _make_box_body("ValidFloor", Vector3(0.0, -0.5, 0.0), Vector3(4.0, 1.0, 4.0))
	world.add_child(valid_floor)

	var wrong_floor := _make_box_body("WrongFloor", Vector3(2.0, -0.5, 0.0), Vector3(1.0, 1.0, 1.0))
	world.add_child(wrong_floor)

	var seed_probe := SeedProbe.new()
	seed_probe.name = "SeedProbe"
	world.add_child(seed_probe)

	var bounce := BounceSurface.new()
	bounce.name = "BounceSurface"
	bounce.seed_path = NodePath("../SeedProbe")
	bounce.motor_path = NodePath("../Player/CharacterMotor")
	bounce.valid_floor_body_path = NodePath("../ValidFloor")
	bounce.position = Vector3(0.0, 0.27, 0.0)
	world.add_child(bounce)
	player.global_position = Vector3(0.0, 1.0, 0.0)

	var rejected: Array[StringName] = []
	bounce.bounce_rejected.connect(func(_token: StringName, reason: StringName) -> void:
		rejected.append(reason)
	)

	var valid_id := valid_floor.get_instance_id()
	var wrong_id := wrong_floor.get_instance_id()

	# MSC-01: an airborne snapshot (grounded=false) must not be treated as a
	# valid floor contact merely because its floor normal is UP.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(false, Vector3.UP, valid_id, Vector3.ZERO, 0)
	_expect(
		not bounce.try_contact(player, &"msc_01_probe", -1),
		"MSC-01: airborne snapshot is rejected before floor contact is accepted"
	)
	_expect(rejected.is_empty(), "MSC-01: airborne gate returns without a floor-contact rejection reason")

	# MSC-02: a grounded snapshot with a tilted normal fails the top-contact
	# gate; once the snapshot normal is UP the top-contact gate passes.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3(0.6, 0.3, 0.0).normalized(), valid_id, Vector3.ZERO, 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_02_tilted", -1),
		"MSC-02: tilted floor normal fails the top-contact gate"
	)
	_expect(rejected.has(&"not_top_contact"), "MSC-02: tilted normal reports not_top_contact")

	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 1.0, 0.0), 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_02_up_normal", -1),
		"MSC-02: UP-normal snapshot moves past the normal gate"
	)
	_expect(not rejected.has(&"not_top_contact"), "MSC-02: UP-normal snapshot is not rejected for normal")

	# MSC-03: floor identity comes from the snapshot floor_collider_id, not a
	# slide-collision traversal; a wrong collider id is rejected.
	# Fixture note: the probe Motor is a stub with physics processing disabled,
	# so the body has no real slide-collision record here; the identity/normal
	# gates are driven purely by the injected snapshot. Body-vs-snapshot speed
	# conflicts are covered bidirectionally by MSC-14/15. A genuine body
	# collision against the valid floor paired with a wrong snapshot id is
	# covered by the real landing fixture MSC-23; the production identity gate
	# reads only the snapshot floor_collider_id (see BounceSurface._has_valid_floor_contact).
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, wrong_id, Vector3.ZERO, 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_03_wrong_floor", -1),
		"MSC-03: snapshot floor identity mismatch rejects the contact"
	)
	_expect(rejected.has(&"wrong_floor_collider"), "MSC-03: wrong collider id reports wrong_floor_collider")

	# MSC-04: upward speed is read from velocity_snapshot; a fast upward
	# snapshot is blocked, while a slow upward snapshot commits through the stub.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 1.0, 0.0), 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_04_fast_up", -1),
		"MSC-04: snapshot upward speed above the 0.35 cap is blocked"
	)

	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 0.1, 0.0), 1
	)
	_expect(
		bounce.try_contact(player, &"msc_04_slow_up", -1),
		"MSC-04: snapshot upward speed within the cap accepts the contact"
	)

	# MSC-13 (R09): threshold-literal input. The snapshot y uses the same
	# exported threshold source as the production gate. Under float32 the UP dot
	# of that literal evaluates slightly below the threshold (measured
	# 0.349999994 vs 0.35), so this asserts the inner-side acceptance, not a
	# mathematical equality on the boundary; the gate rejects only when the
	# upward speed is strictly greater than the cap.
	rejected.clear()
	var bounce_cap: float = bounce.maximum_upward_speed
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, bounce_cap, 0.0), 1
	)
	var msc13_up: float = probe_motor.probe_snapshot.velocity_snapshot.dot(Vector3.UP)
	print("MSC-13 diag: cap=", bounce_cap, " snapshot_up=", msc13_up, " over=", msc13_up > bounce_cap)
	_expect(
		bounce.try_contact(player, &"msc_13_boundary", -1),
		"MSC-13: threshold-literal snapshot is accepted inside the upward cap"
	)

	# MSC-14 (R10): reverse speed conflict. The body velocity is over the cap,
	# but the injected snapshot is legal; the consumer must follow the snapshot.
	rejected.clear()
	player.velocity = Vector3(0.0, 5.0, 0.0)
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 0.1, 0.0), 1
	)
	_expect(
		bounce.try_contact(player, &"msc_14_body_over_snapshot_ok", -1),
		"MSC-14: body velocity over cap but legal snapshot follows the snapshot"
	)

	# MSC-15 (R10): reverse speed conflict the other way. Body velocity is at
	# rest while the snapshot is over the cap; the consumer must reject on the
	# snapshot, not fall back to the body velocity.
	rejected.clear()
	player.velocity = Vector3.ZERO
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 1.0, 0.0), 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_15_body_ok_snapshot_over", -1),
		"MSC-15: body at rest but over-cap snapshot is rejected from the snapshot"
	)

	# MSC-16 (cross): a valid floor collider id paired with a failing floor
	# normal still rejects on the normal gate; a correct identity must not be
	# read as a correct contact direction. Same fixture note as MSC-03: the
	# normal decision comes from snapshot.floor_normal, not a body collision.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3(0.6, 0.3, 0.0).normalized(), valid_id, Vector3.ZERO, 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_16_id_ok_normal_bad", -1),
		"MSC-16: valid id plus failing normal rejects on the normal gate"
	)
	_expect(rejected.has(&"not_top_contact"), "MSC-16: id/normal cross reports not_top_contact")
	_expect(not rejected.has(&"wrong_floor_collider"), "MSC-16: valid id does not report wrong_floor_collider")

	# MSC-23 (T3, real landing): the snapshot identity gate must hold even when
	# the body has a genuine slide-collision record against the valid floor.
	# The player is dropped on ValidFloor through real move_and_slide() so its
	# slide-collision list actually records the valid ground; only then is the
	# probe snapshot injected. The gate must read the snapshot floor identity,
	# not fall back to the body slide collision.
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0.0, 2.0, 0.0)
	await physics_frame
	var real_landed_on_valid := false
	for _tick in range(120):
		player.velocity = Vector3(0.0, -6.0, 0.0)
		player.move_and_slide()
		await physics_frame
		if player.is_on_floor():
			for collision_index in player.get_slide_collision_count():
				if player.get_slide_collision(collision_index).get_collider() == valid_floor:
					real_landed_on_valid = true
					break
			if real_landed_on_valid:
				break
	_expect(
		real_landed_on_valid,
		"MSC-23: probe body genuinely lands on the valid floor"
	)

	# Negation: body really rests on the valid floor, but the snapshot carries
	# a wrong collider id. The contact must be rejected on the snapshot identity.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, wrong_id, Vector3.ZERO, 1
	)
	_expect(
		not bounce.try_contact(player, &"msc_23_wrong_id_real_ground", -1),
		"MSC-23: real body contact with wrong snapshot id is rejected"
	)
	_expect(
		rejected.has(&"wrong_floor_collider"),
		"MSC-23: real body contact does not bypass the snapshot identity gate"
	)

	# Positive control: same real contact, snapshot id restored to the valid
	# floor, proving the fixture otherwise satisfies every acceptance gate.
	rejected.clear()
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3.ZERO, 1
	)
	_expect(
		bounce.try_contact(player, &"msc_23_valid_id_real_ground", -1),
		"MSC-23: real contact with valid snapshot id accepts the contact"
	)

	# MSC-17 (cross / freed floor): releasing the valid floor object must be a
	# safe miss. This frees the node (not merely swapping the snapshot id for a
	# wrong number); the consumer must reject without accepting the contact or
	# erroring on the freed object.
	player.velocity = Vector3.ZERO
	valid_floor.queue_free()
	await process_frame
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3.ZERO, 1
	)
	rejected.clear()
	_expect(
		not bounce.try_contact(player, &"msc_17_freed_floor", -1),
		"MSC-17: freed valid floor object rejects the contact safely"
	)
	_expect(rejected.has(&"runtime_missing"), "MSC-17: freed floor reports runtime_missing")

	world.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# CompletionZone: MSC-05 ~ MSC-08
# ---------------------------------------------------------------------------

func _run_completion_cases() -> void:
	var world := Node3D.new()
	world.name = "MscCompletionWorld"
	root.add_child(world)

	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_collider.shape = capsule
	player.add_child(player_collider)
	world.add_child(player)

	var probe_motor := SnapshotProbeMotor.new()
	probe_motor.name = "CharacterMotor"
	player.add_child(probe_motor)
	probe_motor.set_physics_process(false)

	var valid_floor := _make_box_body("ValidFloor", Vector3(0.0, -0.5, 0.0), Vector3(4.0, 1.0, 4.0))
	world.add_child(valid_floor)

	var zone := CompletionZone.new()
	zone.name = "CompletionZone"
	zone.motor_path = NodePath("../Player/CharacterMotor")
	zone.valid_floor_body_path = NodePath("../ValidFloor")
	zone.required_stable_ticks = 2
	zone.top_surface_half_extents = Vector2(1.2, 1.2)
	var zone_shape := BoxShape3D.new()
	zone_shape.size = Vector3(3.4, 2.2, 3.4)
	var zone_collision := CollisionShape3D.new()
	zone_collision.shape = zone_shape
	zone.add_child(zone_collision)
	zone.position = Vector3(0.0, 0.7, 0.0)
	world.add_child(zone)

	_completion_events = 0
	zone.player_reached_high_platform.connect(_on_completion_reached)
	# Fixture note: the test overrides the production required_stable_ticks=10
	# down to 2; the six-frame wait is enough for this fixture threshold, and
	# every case resets the stable counter before its snapshot is injected.
	_expect(zone.required_stable_ticks == 2, "MSC: completion fixture overrides stable ticks to 2")

	var valid_id := valid_floor.get_instance_id()
	var stable_snapshot := _make_snapshot(
		true, Vector3.UP, valid_id, Vector3.ZERO, 1
	)

	# MSC-05: an airborne snapshot never enters the normal/identity stability
	# window, so the zone does not complete.
	probe_motor.probe_snapshot = _make_snapshot(false, Vector3.UP, valid_id, Vector3.ZERO, 0)
	player.global_position = Vector3(0.0, 1.0, 0.0)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-05: airborne snapshot does not complete the zone")
	_expect(_completion_events == 0, "MSC-05: airborne snapshot emits no completion fact")

	# MSC-06: a tilted floor normal fails the gate; an UP normal on the valid
	# floor, inside the footprint and at rest, completes the stable window.
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3(0.6, 0.3, 0.0).normalized(), valid_id, Vector3.ZERO, 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-06: tilted normal does not complete the zone")

	zone.reset_completion()
	_completion_events = 0
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(zone.is_completed(), "MSC-06: UP normal on the valid floor completes the zone")
	_expect(_completion_events == 1, "MSC-06: stable valid contact emits one completion fact")

	# MSC-07: snapshot speed outside the horizontal/vertical caps resets the
	# stability window even while grounded on the valid floor.
	zone.reset_completion()
	_completion_events = 0
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(1.0, 0.0, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-07: snapshot horizontal speed above the cap does not complete")
	_expect(_completion_events == 0, "MSC-07: fast snapshot emits no completion fact")

	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 1.0, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-07: snapshot vertical speed above the cap does not complete")

	# MSC-08: the center-height position fact is retained; a center sitting
	# below the authored 0.25 clearance cannot complete.
	zone.reset_completion()
	_completion_events = 0
	probe_motor.probe_snapshot = stable_snapshot
	player.global_position = Vector3(0.0, 0.8, 0.0)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-08: center below the top-surface clearance does not complete")

	# MSC-18 (R09): inner side of the horizontal cap. A tangent speed clearly
	# below 0.85 must not be reset by the horizontal gate. The equality point
	# itself is not asserted here: float32 makes length()/literal values land
	# slightly above the cap, and this batch must not change the production gate.
	zone.reset_completion()
	_completion_events = 0
	player.global_position = Vector3(0.0, 1.0, 0.0)
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.84, 0.0, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(zone.is_completed(), "MSC-18: snapshot horizontal speed inside the 0.85 cap completes the zone")

	# MSC-19 (R09): inner side of the vertical cap. A vertical snapshot speed
	# clearly below 0.8 must not be reset by the vertical gate. Equality is not
	# asserted for the same float32 reason as MSC-18; the production gate is
	# outside this batch's change scope.
	zone.reset_completion()
	_completion_events = 0
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, 0.79, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(zone.is_completed(), "MSC-19: snapshot vertical speed inside the 0.8 cap completes the zone")

	# MSC-20 (R10): body velocity over the cap, legal snapshot; the zone must
	# follow the snapshot and complete. The probe Motor has physics processing
	# disabled, so the body velocity must survive the wait unchanged; this
	# guards the fixture against a hidden Motor-driven body rewrite.
	zone.reset_completion()
	_completion_events = 0
	player.velocity = Vector3(5.0, 5.0, 0.0)
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(
		player.velocity == Vector3(5.0, 5.0, 0.0),
		"MSC-20: probe Motor leaves body velocity unchanged across the wait"
	)
	_expect(zone.is_completed(), "MSC-20: body over cap but legal snapshot completes from snapshot")
	_expect(_completion_events == 1, "MSC-20: legal snapshot emits one completion fact")

	# MSC-21 (R10): body at rest, over-cap snapshot; the zone must reject on
	# the snapshot and must not fall back to the body velocity.
	zone.reset_completion()
	_completion_events = 0
	player.velocity = Vector3.ZERO
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(1.0, 0.0, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-21: body at rest but over-cap snapshot does not complete")
	_expect(_completion_events == 0, "MSC-21: over-cap snapshot emits no completion fact")

	# MSC-24 (R11): horizontal-speed outer neighbor. The snapshot tangent speed
	# is just above the exported horizontal cap; threshold read from the zone,
	# no hardcoded literal. The equality point is not asserted.
	zone.reset_completion()
	_completion_events = 0
	player.velocity = Vector3.ZERO
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(zone.maximum_horizontal_speed + 0.02, 0.0, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-24: snapshot horizontal speed above the exported cap neighbor does not complete")
	_expect(_completion_events == 0, "MSC-24: horizontal outer neighbor emits no completion fact")

	# MSC-25: vertical-speed outer neighbor, just above the exported vertical cap.
	zone.reset_completion()
	_completion_events = 0
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, valid_id, Vector3(0.0, zone.maximum_vertical_speed + 0.02, 0.0), 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-25: snapshot vertical speed above the exported cap neighbor does not complete")
	_expect(_completion_events == 0, "MSC-25: vertical outer neighbor emits no completion fact")

	# MSC-26/27: footprint X neighbor. local Y keeps a valid height baseline
	# (baseline_local_y = height_t + 0.02) and local Z stays inside, so only the
	# footprint X boundary varies; positions go through the zone transform.
	var baseline_local_y := zone.minimum_player_center_height + 0.02
	zone.reset_completion()
	_completion_events = 0
	player.global_position = zone.to_global(Vector3(zone.top_surface_half_extents.x - 0.01, baseline_local_y, 0.0))
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(zone.is_completed(), "MSC-26: footprint X inside the half-extents neighbor completes the zone")
	_expect(_completion_events == 1, "MSC-26: footprint inner neighbor emits one completion fact")

	zone.reset_completion()
	_completion_events = 0
	player.global_position = zone.to_global(Vector3(zone.top_surface_half_extents.x + 0.01, baseline_local_y, 0.0))
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-27: footprint X outside the half-extents neighbor does not complete")
	_expect(_completion_events == 0, "MSC-27: footprint outer neighbor emits no completion fact")

	# MSC-28/29: center-height neighbor. local X/Z stay inside; only local Y
	# varies relative to the zone transform.
	zone.reset_completion()
	_completion_events = 0
	player.global_position = zone.to_global(Vector3(0.0, zone.minimum_player_center_height + 0.02, 0.0))
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(zone.is_completed(), "MSC-28: center above the clearance neighbor completes the zone")
	_expect(_completion_events == 1, "MSC-28: height inner neighbor emits one completion fact")

	zone.reset_completion()
	_completion_events = 0
	player.global_position = zone.to_global(Vector3(0.0, zone.minimum_player_center_height - 0.02, 0.0))
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-29: center below the clearance neighbor does not complete")
	_expect(_completion_events == 0, "MSC-29: height outer neighbor emits no completion fact")

	# MSC-30: floor-normal outer neighbor. Build a normalized vector whose dot
	# with UP equals minimum_floor_normal_dot - 0.02, so it lands on the
	# rejected side by construction rather than an approximate arbitrary tilt.
	var dot_n := zone.minimum_floor_normal_dot - 0.02
	var normal_outer := Vector3(sqrt(1.0 - dot_n * dot_n), dot_n, 0.0)
	zone.reset_completion()
	_completion_events = 0
	player.global_position = zone.to_global(Vector3(0.0, baseline_local_y, 0.0))
	probe_motor.probe_snapshot = _make_snapshot(
		true, normal_outer, valid_id, Vector3.ZERO, 1
	)
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-30: tilted floor-normal neighbor does not complete")
	_expect(_completion_events == 0, "MSC-30: normal outer neighbor emits no completion fact")

	# MSC-22 (cross / freed floor): free the valid floor node (not just a wrong
	# snapshot id). The zone must stay incomplete, emit no fact, and not error
	# on the freed object.
	zone.reset_completion()
	_completion_events = 0
	player.velocity = Vector3.ZERO
	valid_floor.queue_free()
	await process_frame
	probe_motor.probe_snapshot = stable_snapshot
	await _wait_physics_frames(6)
	_expect(not zone.is_completed(), "MSC-22: freed valid floor object keeps the zone incomplete")
	_expect(_completion_events == 0, "MSC-22: freed floor emits no completion fact")

	world.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# Chapter01RootOverlook: MSC-09 ~ MSC-12
# ---------------------------------------------------------------------------

func _run_overlook_cases() -> void:
	var world := Node3D.new()
	world.name = "MscOverlookWorld"
	root.add_child(world)

	var flow := LevelFlow.new()
	flow.name = "LevelFlow"
	world.add_child(flow)
	var baseline_progress := flow.get_progress_snapshot()

	var expressions := ExpressionSystem.new()
	expressions.name = "ExpressionSystem"
	world.add_child(expressions)

	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_collider.shape = capsule
	player.add_child(player_collider)
	world.add_child(player)

	var probe_motor := SnapshotProbeMotor.new()
	probe_motor.name = "CharacterMotor"
	player.add_child(probe_motor)
	probe_motor.set_physics_process(false)

	var packed := load("res://scenes/encounters/chapter01_root_overlook_graybox.tscn") as PackedScene
	_expect(packed != null, "MSC: overlook graybox scene exists")
	if packed == null:
		world.queue_free()
		return

	var overlook := packed.instantiate() as Chapter01RootOverlook
	overlook.level_flow_path = NodePath("../LevelFlow")
	overlook.player_path = NodePath("../Player")
	overlook.motor_path = NodePath("../Player/CharacterMotor")
	overlook.expression_system_path = NodePath("../ExpressionSystem")
	world.add_child(overlook)
	# Isolate the observer: disable the automatic _process so the observation
	# hold and milestone are only advanced by the explicit _update_canopy_pause_observation
	# calls below; automatic frames must not accumulate state between cases.
	overlook.set_process(false)
	await process_frame

	var branch := overlook.get_node("Branch")
	var bridge_lookout := branch.get_node("CanopyEchoLookout") as Node3D
	player.global_position = bridge_lookout.global_position + Vector3.UP * 0.7

	# MSC-09: the explicit motor_path resolves to the configured CharacterMotor.
	_expect(
		is_instance_valid(overlook._motor) and overlook._motor == probe_motor,
		"MSC-09: motor_path resolves to the configured CharacterMotor"
	)

	# MSC-12: stillness is judged from velocity_snapshot. A still snapshot lets
	# the observation accumulate; a moving snapshot does not. The player body
	# velocity is set to the opposite value to prove the consumer follows the
	# snapshot rather than the body.
	flow.restore_from_snapshot(baseline_progress)
	await process_frame
	probe_motor.probe_snapshot = _make_snapshot(true, Vector3.UP, 0, Vector3.ZERO, 1)
	player.velocity = Vector3(5.0, 5.0, 0.0)
	overlook._canopy_signal_elapsed = 2.4
	overlook._update_canopy_pause_observation(0.9)
	_expect(
		flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"MSC-12: still snapshot records the canopy pause observation"
	)

	flow.restore_from_snapshot(baseline_progress)
	await process_frame
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, 0, Vector3(0.5, 0.0, 0.0), 1
	)
	player.velocity = Vector3.ZERO
	overlook._canopy_signal_elapsed = 2.4
	overlook._update_canopy_pause_observation(0.9)
	_expect(
		not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"MSC-12: moving snapshot does not record the observation"
	)

	flow.restore_from_snapshot(baseline_progress)
	await process_frame
	probe_motor.probe_snapshot = _make_snapshot(
		true, Vector3.UP, 0, Vector3(0.0, 0.3, 0.0), 1
	)
	overlook._canopy_signal_elapsed = 2.4
	overlook._update_canopy_pause_observation(0.9)
	_expect(
		not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"MSC-12: snapshot vertical motion above the cap does not record"
	)

	# MSC-10: a missing motor reference leaves the observer inert and does not
	# fall back to reading player motion.
	flow.restore_from_snapshot(baseline_progress)
	await process_frame
	var missing := packed.instantiate() as Chapter01RootOverlook
	missing.level_flow_path = NodePath("../LevelFlow")
	missing.player_path = NodePath("../Player")
	missing.expression_system_path = NodePath("../ExpressionSystem")
	world.add_child(missing)
	missing.set_process(false)
	await process_frame
	_expect(not is_instance_valid(missing._motor), "MSC-10: missing motor_path leaves an invalid motor reference")
	missing._canopy_signal_elapsed = 2.4
	missing._update_canopy_pause_observation(0.9)
	_expect(
		not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"MSC-10: missing motor reference does not trigger the speed observation"
	)

	# MSC-11: a freed motor reference is treated as invalid; the observer must
	# not reach back to the player body velocity.
	flow.restore_from_snapshot(baseline_progress)
	await process_frame
	var stale_motor := SnapshotProbeMotor.new()
	stale_motor.name = "StaleMotor"
	player.add_child(stale_motor)
	var stale := packed.instantiate() as Chapter01RootOverlook
	stale.level_flow_path = NodePath("../LevelFlow")
	stale.player_path = NodePath("../Player")
	stale.motor_path = NodePath("../Player/StaleMotor")
	stale.expression_system_path = NodePath("../ExpressionSystem")
	world.add_child(stale)
	stale.set_process(false)
	await process_frame
	stale_motor.queue_free()
	await process_frame
	_expect(not is_instance_valid(stale._motor), "MSC-11: freed motor reference is detected invalid")
	stale._canopy_signal_elapsed = 2.4
	stale._update_canopy_pause_observation(0.9)
	_expect(
		not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"MSC-11: freed motor reference does not fall back to player velocity"
	)

	world.queue_free()
	await process_frame


func _make_box_body(body_name: String, body_position: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = body_position
	var shape := BoxShape3D.new()
	shape.size = box_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _on_completion_reached(_body: CharacterBody3D) -> void:
	_completion_events += 1


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
