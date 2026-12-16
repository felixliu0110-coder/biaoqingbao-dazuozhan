extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _contact_tokens: Array[StringName] = []
var _bounce_rejection_reasons: Array[StringName] = []
var _landed_tokens: Array[StringName] = []
var _test_motor: CharacterMotor
var _test_seed: ResonanceSeed
var _motor_floor_ids_at_contact: Array[int] = []
var _seed_states_at_contact: Array[int] = []
var _activation_tokens_at_contact: Array[StringName] = []
var _watchdog: Timer


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var world := Node3D.new()
	world.name = "SeedBounceTestWorld"
	root.add_child(world)
	_watchdog = Timer.new()
	_watchdog.wait_time = 25.0
	_watchdog.one_shot = true
	root.add_child(_watchdog)
	_watchdog.timeout.connect(_on_watchdog_timeout)
	_watchdog.start()

	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)

	# A raised, deliberately invalid support surface inside the ContactGate footprint.
	var wrong_floor_body := StaticBody3D.new()
	wrong_floor_body.name = "WrongFloor"
	var wrong_floor_shape := CollisionShape3D.new()
	var wrong_floor_box := BoxShape3D.new()
	wrong_floor_box.size = Vector3(1.4, 0.5, 1.4)
	wrong_floor_shape.shape = wrong_floor_box
	wrong_floor_body.add_child(wrong_floor_shape)
	wrong_floor_body.position = Vector3(0.45, 0.25, 1.4)
	world.add_child(wrong_floor_body)

	var landing_zone := SeedLandingZone.new()
	landing_zone.name = "LandingZone"
	landing_zone.collision_mask = 2
	landing_zone.valid_floor_body_path = NodePath("../Floor")
	var zone_shape := CollisionShape3D.new()
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(1.8, 1.6, 1.8)
	zone_shape.shape = zone_box
	landing_zone.add_child(zone_shape)
	landing_zone.position = Vector3(0.0, 0.8, 0.0)
	world.add_child(landing_zone)

	var seed := ResonanceSeed.new()
	seed.name = "Seed"
	seed.landing_zone_path = NodePath("../LandingZone")
	seed.collision_layer = 2
	seed.collision_mask = 1
	seed.launch_flight_time = 0.9
	seed.gravity = 18.0
	seed.settling_horizontal_deceleration = 12.0
	seed.cooldown_seconds = 0.2
	seed.return_speed = 6.0
	var seed_shape := CollisionShape3D.new()
	var seed_sphere := SphereShape3D.new()
	seed_sphere.radius = 0.22
	seed_shape.shape = seed_sphere
	seed.add_child(seed_shape)
	var support_body := StaticBody3D.new()
	support_body.name = "SupportBody"
	support_body.collision_layer = 0
	support_body.collision_mask = 0
	var support_collision := CollisionShape3D.new()
	support_collision.name = "SupportCollision"
	var support_box := BoxShape3D.new()
	support_box.size = Vector3(1.5, 0.12, 1.5)
	support_collision.shape = support_box
	support_collision.disabled = true
	support_body.add_child(support_collision)
	seed.add_child(support_body)
	seed.support_body_path = NodePath("SupportBody")
	seed.support_collision_shape_path = NodePath("SupportBody/SupportCollision")
	seed.contact_gate_path = NodePath("../BounceSurface/ContactGate")
	seed.support_body_offset = Vector3(0.0, -0.06, 0.0)
	seed.position = Vector3(-2.0, 0.22, 0.0)
	world.add_child(seed)
	seed.seed_landed_valid.connect(_on_seed_landed_valid)

	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_shape.shape = capsule
	player.add_child(player_shape)
	player.position = Vector3(0.0, 3.0, 0.0)
	world.add_child(player)

	var motor := CharacterMotor.new()
	motor.name = "CharacterMotor"
	player.add_child(motor)
	_test_motor = motor
	_test_seed = seed

	var bounce_surface := BounceSurface.new()
	bounce_surface.name = "BounceSurface"
	bounce_surface.seed_path = NodePath("../Seed")
	bounce_surface.motor_path = NodePath("../Player/CharacterMotor")
	# LandingZone validates Floor; player bounce validates the seed-owned SupportBody.
	bounce_surface.valid_floor_body_path = NodePath("../Seed/SupportBody")
	bounce_surface.position = Vector3(0.0, 0.27, 0.0)
	bounce_surface.bounce_impulse = Vector3(0.0, 13.0, 0.0)
	world.add_child(bounce_surface)

	var contact_gate := ContactGate.new()
	contact_gate.name = "ContactGate"
	contact_gate.bounce_surface_path = NodePath("..")
	contact_gate.gate_id = &"seed_top_gate_test"
	contact_gate.collision_mask = 1
	contact_gate.monitoring = false
	var gate_shape := CollisionShape3D.new()
	var gate_box := BoxShape3D.new()
	gate_box.size = Vector3(2.0, 3.0, 3.0)
	gate_shape.shape = gate_box
	gate_shape.position = Vector3(0.0, 1.5, 0.0)
	contact_gate.add_child(gate_shape)
	bounce_surface.add_child(contact_gate)
	contact_gate.contact_accepted.connect(_on_contact_accepted)
	bounce_surface.bounce_rejected.connect(_on_bounce_rejected)

	print("SEED TEST: fixture ready")
	await _wait_frames(3)
	_expect(landing_zone.is_valid_floor_collider(floor_body), "seed landing zone accepts its designated floor support collider")
	_expect(support_collision.disabled, "SupportBody collision starts disabled")
	_expect(support_body.collision_layer == 0, "SupportBody collision layer starts disabled")
	_expect(not contact_gate.monitoring, "ContactGate monitoring starts disabled")
	_expect(not landing_zone.is_valid_floor_collider(wrong_floor_body), "seed landing zone rejects a different horizontal support collider")
	motor.set_motion_locked(true)

	var support_position_before_launch := support_body.global_position
	_test_seed_activation(seed)
	await _wait_frames(3)
	_expect(
		support_body.global_position.is_equal_approx(support_position_before_launch),
		"disabled SupportBody does not follow the seed during Launched"
	)
	_expect(support_collision.disabled, "Launched keeps SupportBody collision disabled")
	print("SEED TEST: waiting for BounceReady")
	var reached_bounce_ready := await _wait_for_seed_state(
		seed,
		ResonanceSeed.State.BOUNCE_READY,
		180
	)
	_expect(reached_bounce_ready, "seed reaches BounceReady only after a stable landing")
	await _wait_frames(2)
	_expect(not support_collision.disabled, "stable BounceReady enables the wide SupportBody collision")
	_expect(support_body.collision_layer == 1, "BounceReady restores SupportBody to the player's floor collision layer")
	_expect(contact_gate.monitoring, "BounceReady enables ContactGate monitoring")
	_expect(support_body.get_instance_id() > 0, "SupportBody exposes a live instance ID")
	var stable_seed_transform := seed.global_transform
	seed.global_position += Vector3(0.25, 0.0, 0.0)
	await _wait_frames(1)
	_expect(
		support_body.global_position.is_equal_approx(seed.global_position + Vector3(0.0, -0.06, 0.0)),
		"SupportBody follows the seed transform during BounceReady"
	)
	seed.global_transform = stable_seed_transform
	seed.force_update_transform()
	await _wait_frames(2)
	_expect(seed.is_on_floor(), "BounceReady seed is physically supported by the landing floor")
	_expect(_landed_tokens.size() == 1, "valid seed landing emits one confirmed fact")
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"seed exposes the authoritative BounceReady state"
	)

	print("SEED TEST: BounceReady wait complete state=%d" % seed.get_state())

	_expect(seed.reserve_bounce_contact(&"reservation_probe"), "seed accepts a unique bounce reservation")
	_expect(
		not seed.reserve_bounce_contact(&"reservation_probe"),
		"the same contact token cannot acquire two simultaneous reservations"
	)
	_expect(
		not seed.consume_bounce(&"reservation_probe"),
		"an in-flight reservation cannot be consumed through a competing path"
	)
	_expect(seed.release_bounce_reservation(&"reservation_probe"), "an uncommitted reservation can be released")
	_expect(
		seed.can_consume_bounce(&"reservation_probe"),
		"released reservation leaves its token available for a later valid contact"
	)

	# A Motor rejection must leave both the seed and player motion untouched.
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)))
	await _wait_frames(3)
	var velocity_before_rejected_bounce := motor.get_snapshot().velocity_snapshot
	_expect(
		not bounce_surface.try_contact(player, &"motor_locked_reject_probe", -1),
		"locked Motor rejects a otherwise valid bounce contact"
	)
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"Motor rejection leaves the seed BounceReady and retryable"
	)
	_expect(
		seed.can_consume_bounce(&"motor_locked_reject_probe"),
		"Motor rejection releases the seed reservation so the same token can retry"
	)
	_expect(
		motor.get_snapshot().velocity_snapshot.is_equal_approx(velocity_before_rejected_bounce),
		"Motor rejection does not apply a partial player impulse"
	)
	_expect(
		_bounce_rejection_reasons.has(&"motor_rejected"),
		"Motor rejection reports an explicit bounce rejection reason"
	)
	motor.set_motion_locked(false)
	_expect(
		bounce_surface.try_contact(player, &"motor_locked_reject_probe", -1),
		"the same contact token can retry successfully after Motor unlocks"
	)
	await _wait_frames(1)
	_expect(
		seed.get_state() == ResonanceSeed.State.COOLDOWN,
		"successful retry consumes the seed only after Motor accepts the impulse"
	)
	_expect(
		motor.get_snapshot().velocity_snapshot.y > velocity_before_rejected_bounce.y,
		"successful retry applies the previously rejected bounce impulse"
	)
	seed.force_reset()
	await _wait_frames(1)
	_expect(support_collision.disabled, "force_reset disables SupportBody collision")
	_expect(seed.restore_bounce_ready(), "test restores BounceReady after validating successful retry")
	await _wait_frames(2)
	_expect(not support_collision.disabled, "restore_bounce_ready re-enables SupportBody after transform synchronization")
	_expect(support_body.global_position.is_equal_approx(seed.global_position + Vector3(0.0, -0.06, 0.0)), "restored SupportBody transform follows the stable seed transform")
	_expect(seed.reserve_bounce_contact(&"restore_interrupted_reservation"),
		"BounceReady can reserve a contact before a simulated restore boundary")
	_expect(seed.restore_bounce_ready(), "restoring BounceReady invalidates any unfinished contact reservation")
	_expect(seed.can_consume_bounce(&"restore_interrupted_reservation"),
		"a pre-restore reservation cannot block a fresh post-restore contact transaction")
	_expect(seed.reserve_bounce_contact(&"restore_interrupted_reservation"),
		"the same token can acquire a new reservation after restore")
	_expect(seed.release_bounce_reservation(&"restore_interrupted_reservation"),
		"the fresh post-restore contact reservation can be released normally")
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)))
	await _wait_frames(3)
	_expect(
		not bounce_surface.try_contact(player, &"motor_locked_reject_probe", -1),
		"a successfully committed contact token cannot be replayed after seed restoration"
	)
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"replayed committed token leaves the restored seed untouched"
	)

	# Case 1: enter the gate while grounded, then jump and land on the wrong support.
	# This creates a genuine post-jump landing edge rather than using the suppressed
	# first landing event after reset_motion().
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.6, 1.4)))
	await _wait_frames(5)
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x >= -0.75:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(2)
	var wrong_support_baseline := motor.get_snapshot().landed_event_id
	_expect(
		motor.get_snapshot().grounded and player.global_position.x >= -0.75,
		"wrong-support probe enters ContactGate while grounded"
	)
	_expect(motor.request_jump(776), "wrong-support probe creates a genuine jump")
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(30):
		await physics_frame
		if player.global_position.x >= 0.1:
			break
	motor.stop_horizontal_motion()
	var wrong_floor_landed := false
	for _index in range(120):
		await physics_frame
		if motor.get_snapshot().grounded and motor.get_snapshot().landed_event_id > wrong_support_baseline:
			wrong_floor_landed = true
			break
	await _wait_frames(2)
	var landed_on_wrong_floor := false
	for collision_index in player.get_slide_collision_count():
		if player.get_slide_collision(collision_index).get_collider() == wrong_floor_body:
			landed_on_wrong_floor = true
	_expect(wrong_floor_landed, "wrong-support probe reaches a real post-jump landing")
	_expect(landed_on_wrong_floor, "wrong-support probe physically lands on WrongFloor")
	_expect(
		_bounce_rejection_reasons.has(&"wrong_floor_collider"),
		"landing on a different horizontal body inside ContactGate is rejected"
	)
	_expect(_contact_tokens.is_empty(), "wrong support never emits an accepted bounce contact")
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"wrong-support rejection leaves the seed BounceReady"
	)

	# Physically leave the enlarged Gate volume before beginning the independent side-entry case.
	motor.set_move_direction(Vector3.LEFT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x <= -2.0:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	_expect(
		not contact_gate._active_contacts.has(player.get_instance_id()),
		"wrong-support probe fully exits ContactGate before the next contact lifecycle"
	)

	# Re-enter the gate to establish a live contact before invalidating it.
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x >= -0.75:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	# Explicitly invalidate an active contact as a respawn would. The body remains
	# inside the Area, so no replacement token may be minted until a real exit/re-entry.
	var active_before_invalidation: Dictionary = contact_gate._active_contacts.get(player.get_instance_id(), {})
	var invalidated_token: StringName = active_before_invalidation.get("token", &"")
	_expect(not invalidated_token.is_empty(), "contact invalidation probe begins with an active contact token")
	contact_gate.invalidate_body_contact(player)
	await _wait_frames(2)
	_expect(
		not contact_gate._active_contacts.has(player.get_instance_id()),
		"invalidating a respawned body removes its active contact record"
	)
	_expect(
		contact_gate._suppressed_until_exit.has(player.get_instance_id()),
		"body still overlapping the gate is suppressed until a physical exit"
	)
	motor.set_move_direction(Vector3.LEFT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x <= -2.0:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	_expect(
		not contact_gate._suppressed_until_exit.has(player.get_instance_id()),
		"physical body exit clears contact suppression"
	)
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x >= -0.75:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	var post_invalidation_contact: Dictionary = contact_gate._active_contacts.get(player.get_instance_id(), {})
	_expect(
		not StringName(post_invalidation_contact.get("token", &"")).is_empty()
		and StringName(post_invalidation_contact.get("token", &"")) != invalidated_token,
		"fresh physical re-entry creates a new token after invalidation"
	)

	# Case 2: enter ContactGate from the side while already grounded. No new landing edge exists.
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.6, 0.0)))
	await _wait_frames(5)
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x >= -1.3:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	_expect(
		player.global_position.x > -1.5 and motor.get_snapshot().grounded,
		"player walks into ContactGate from the side while remaining grounded"
	)
	_expect(
		_contact_tokens.is_empty(),
		"side entry without a new landed event cannot trigger a bounce"
	)
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"side-entry rejection leaves the seed BounceReady"
	)

	print("SEED TEST: waiting for a genuine landing after side entry")
	_expect(motor.request_jump(777), "player can jump after entering ContactGate from the side")
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(24):
		await physics_frame
		if player.global_position.x >= -0.55:
			break
	motor.stop_horizontal_motion()
	var bounced := await _wait_for_player_bounce(motor, 120)
	_expect(bounced, "a new physical landing inside the gate produces a CharacterMotor bounce impulse")
	if not bounced:
		quit(1)
		return
	_expect(_contact_tokens.size() == 1, "one continuous valid contact produces exactly one ContactToken")
	_expect(
		seed.get_state() == ResonanceSeed.State.COOLDOWN,
		"successful bounce moves seed into Cooldown"
	)
	await _wait_frames(2)
	_expect(support_collision.disabled, "Cooldown disables SupportBody collision before return motion")
	_expect(support_body.collision_layer == 0, "Cooldown removes SupportBody from the player's floor collision layer")
	_expect(
		not _motor_floor_ids_at_contact.is_empty()
		and _motor_floor_ids_at_contact[0] == support_body.get_instance_id(),
		"Motor floor collider ID equals SupportBody instance ID at accepted contact"
	)
	_expect(
		not _seed_states_at_contact.is_empty()
		and _seed_states_at_contact[0] == ResonanceSeed.State.COOLDOWN,
		"accepted contact records the committed Cooldown state"
	)
	print(
		"BOUNCE EVIDENCE: support_id=%d motor_floor_id=%d seed_state=%d activation_token=%s contact_token=%s"
		% [
			support_body.get_instance_id(),
			_motor_floor_ids_at_contact[0] if not _motor_floor_ids_at_contact.is_empty() else -1,
			_seed_states_at_contact[0] if not _seed_states_at_contact.is_empty() else -1,
			String(_activation_tokens_at_contact[0]) if not _activation_tokens_at_contact.is_empty() else "<none>",
			String(_contact_tokens[0]) if not _contact_tokens.is_empty() else "<none>",
		]
	)
	var first_contact_token := _contact_tokens[0]
	_expect(
		not seed.consume_bounce(first_contact_token),
		"same contact token cannot consume the seed twice"
	)

	print("SEED TEST: player bounce wait complete velocity=%s seed_state=%d" % [str(motor.get_snapshot().velocity_snapshot), seed.get_state()])
	var returned := await _wait_for_seed_state(seed, ResonanceSeed.State.DORMANT, 120)
	_expect(returned, "seed returns from Cooldown to Dormant")
	_expect(support_collision.disabled, "finish_return leaves SupportBody collision disabled")
	_expect(support_body.collision_layer == 0, "finish_return leaves SupportBody collision layer disabled")
	_expect(not contact_gate.monitoring, "finish_return leaves ContactGate monitoring disabled")
	if not returned:
		quit(1)
		return

	# Leave the gate, restore a fresh seed cycle, and prove re-entry receives a new token.
	_expect(seed.restore_bounce_ready(), "test can restore a fresh BounceReady seed cycle")
	_expect(
		not seed.consume_bounce(first_contact_token),
		"an old ContactToken cannot consume a later BounceReady seed cycle"
	)
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.6, 0.0)))
	await _wait_frames(5)
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(60):
		await physics_frame
		if player.global_position.x >= -1.3:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(3)
	var active_contact: Dictionary = contact_gate._active_contacts.get(player.get_instance_id(), {})
	var second_contact_token: StringName = active_contact.get("token", &"")
	_expect(
		not second_contact_token.is_empty() and second_contact_token != first_contact_token,
		"leaving and re-entering ContactGate creates a new ContactToken"
	)
	_expect(motor.request_jump(778), "player can create a new landing after gate re-entry")
	motor.set_move_direction(Vector3.RIGHT)
	for _index in range(24):
		await physics_frame
		if player.global_position.x >= -0.55:
			break
	motor.stop_horizontal_motion()
	var bounced_again := await _wait_for_player_bounce(motor, 120)
	_expect(bounced_again, "new contact lifecycle can trigger the restored seed")
	_expect(
		_contact_tokens.size() == 2 and _contact_tokens[1] == second_contact_token,
		"re-entry settles exactly once with its new ContactToken"
	)
	var returned_again := await _wait_for_seed_state(seed, ResonanceSeed.State.DORMANT, 120)
	_expect(returned_again, "seed returns normally after the second contact lifecycle")
	if not returned_again:
		quit(1)
		return
	_expect(
		seed.global_position.distance_to(Vector3(-2.0, 0.22, 0.0)) < 0.05,
		"seed returns to its authored home transform"
	)

	_expect(
		seed.receive_expression(&"abort_test_token", &"laugh"),
		"returned seed can accept a new activation token"
	)
	await _wait_frames(1)
	seed.request_return(&"test_abort")
	_expect(support_collision.disabled, "request_return disables SupportBody before Returning")
	_expect(
		seed.get_state() == ResonanceSeed.State.RETURNING,
		"invalid/aborted flight enters Returning synchronously before the next physics frame"
	)
	await _wait_frames(2)
	_expect(not contact_gate.monitoring, "Returning disables ContactGate monitoring")
	contact_gate.invalidate_body_contact(player)
	_expect(
		not contact_gate._active_contacts.has(player.get_instance_id()),
		"disabled ContactGate safely invalidates contacts without querying overlaps"
	)
	print("SEED TEST: first return wait complete state=%d" % seed.get_state())
	var aborted_returned := await _wait_for_seed_state(seed, ResonanceSeed.State.DORMANT, 120)
	_expect(aborted_returned, "Returning path completes without a soft lock")
	if not aborted_returned:
		quit(1)
		return

	print("SEED TEST: abort return wait complete state=%d" % seed.get_state())

	# More than the former 128-entry cache capacity must not make old pulse IDs reusable.
	for index in range(140):
		_expect(
			not seed.receive_expression(StringName("activation_eviction_probe_%d" % index), &"unsupported"),
			"unsupported probe expression %d remains rejected" % index
		)
	_expect(
			seed.receive_expression(&"seed_activation_test", &"laugh"),
			"replaying an old accepted pulse returns its original result after more than 128 other tokens"
		)
	_expect(
			seed.get_state() == ResonanceSeed.State.DORMANT,
			"replaying an old accepted pulse cannot launch the seed a second time"
		)

	# Likewise, consumed ContactTokens must never become valid after cache pressure.
	for index in range(140):
		_expect(seed.restore_bounce_ready(), "seed can reconstruct BounceReady for token retention probe %d" % index)
		_expect(
			seed.consume_bounce(StringName("contact_eviction_probe_%d" % index)),
			"fresh contact token %d is consumed once" % index
		)
	_expect(seed.restore_bounce_ready(), "seed reconstructs one final BounceReady state for old-token replay")
	_expect(
		not seed.consume_bounce(first_contact_token),
		"an old consumed ContactToken remains rejected after more than 128 later contacts"
	)


	print("")
	print("Seed bounce integration tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_seed_activation(seed: ResonanceSeed) -> void:
	_expect(
		seed.receive_expression(&"seed_activation_test", &"laugh"),
		"seed accepts a valid laugh activation while Dormant"
	)
	_expect(
		seed.receive_expression(&"seed_activation_test", &"laugh"),
		"duplicate activation token returns its first accepted result"
	)
	_expect(
		not seed.receive_expression(&"different_token", &"laugh"),
		"seed rejects a second activation while already active"
	)
	_expect(
		seed.get_state() == ResonanceSeed.State.LAUNCHED,
		"accepted activation enters Launched exactly once"
	)


func _wait_for_seed_state(seed: ResonanceSeed, desired_state: int, max_frames: int) -> bool:
	for index in range(max_frames):
		if index % 30 == 0:
			print("SEED TEST: state wait %d/%d current=%d desired=%d" % [index, max_frames, seed.get_state(), desired_state])
		if seed.get_state() == desired_state:
			return true
		await physics_frame
	return seed.get_state() == desired_state


func _wait_for_player_bounce(motor: CharacterMotor, max_frames: int) -> bool:
	for _index in range(max_frames):
		if motor.get_snapshot().velocity_snapshot.y > 8.0:
			return true
		await physics_frame
	return motor.get_snapshot().velocity_snapshot.y > 8.0


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame



func _on_watchdog_timeout() -> void:
	push_error("Seed bounce integration test watchdog expired.")
	quit(2)


func _on_seed_landed_valid(activation_token: StringName) -> void:
	_landed_tokens.append(activation_token)


func _on_contact_accepted(contact_token: StringName, _body: Node3D) -> void:
	_contact_tokens.append(contact_token)
	if is_instance_valid(_test_motor) and is_instance_valid(_test_seed):
		_motor_floor_ids_at_contact.append(_test_motor.get_snapshot().floor_collider_id)
		_seed_states_at_contact.append(_test_seed.get_state())
		_activation_tokens_at_contact.append(_test_seed.get_activation_token())


func _on_bounce_rejected(_contact_token: StringName, reason: StringName) -> void:
	_bounce_rejection_reasons.append(reason)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
