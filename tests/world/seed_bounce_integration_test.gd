extends SceneTree
# CI validation branch: execute current support-collider guard and companion-memory changes.

var _passed: int = 0
var _failed: int = 0
var _contact_tokens: Array[StringName] = []
var _landed_tokens: Array[StringName] = []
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

	var landing_zone := SeedLandingZone.new()
	landing_zone.name = "LandingZone"
	landing_zone.collision_mask = 2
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

	var bounce_surface := BounceSurface.new()
	bounce_surface.name = "BounceSurface"
	bounce_surface.seed_path = NodePath("../Seed")
	bounce_surface.motor_path = NodePath("../Player/CharacterMotor")
	bounce_surface.valid_floor_body_path = NodePath("../Floor")
	bounce_surface.bounce_impulse = Vector3(0.0, 13.0, 0.0)
	world.add_child(bounce_surface)

	var contact_gate := ContactGate.new()
	contact_gate.name = "ContactGate"
	contact_gate.bounce_surface_path = NodePath("..")
	contact_gate.gate_id = &"seed_top_gate_test"
	contact_gate.collision_mask = 1
	var gate_shape := CollisionShape3D.new()
	var gate_box := BoxShape3D.new()
	gate_box.size = Vector3(2.0, 1.5, 2.0)
	gate_shape.shape = gate_box
	gate_shape.position = Vector3(0.0, 0.75, 0.0)
	contact_gate.add_child(gate_shape)
	bounce_surface.add_child(contact_gate)
	contact_gate.contact_accepted.connect(_on_contact_accepted)

	print("SEED TEST: fixture ready")
	await _wait_frames(3)
	motor.set_motion_locked(true)

	_test_seed_activation(seed)
	print("SEED TEST: waiting for BounceReady")
	var reached_bounce_ready := await _wait_for_seed_state(
		seed,
		ResonanceSeed.State.BOUNCE_READY,
		180
	)
	_expect(reached_bounce_ready, "seed reaches BounceReady only after a stable landing")
	_expect(seed.is_on_floor(), "BounceReady seed is physically supported by the landing floor")
	_expect(_landed_tokens.size() == 1, "valid seed landing emits one confirmed fact")
	_expect(
		seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
		"seed exposes the authoritative BounceReady state"
	)

	print("SEED TEST: BounceReady wait complete state=%d" % seed.get_state())
	motor.set_motion_locked(false)
	print("SEED TEST: waiting for player bounce")
	var bounced := await _wait_for_player_bounce(motor, 120)
	_expect(bounced, "top contact produces a CharacterMotor vertical impulse")
	if not bounced:
		quit(1)
		return
	_expect(_contact_tokens.size() == 1, "one continuous top contact produces one ContactToken")
	_expect(
		seed.get_state() == ResonanceSeed.State.COOLDOWN,
		"successful bounce moves seed into Cooldown"
	)
	if not _contact_tokens.is_empty():
		_expect(
			not seed.consume_bounce(_contact_tokens[0]),
			"same contact token cannot consume the seed twice"
		)

	print("SEED TEST: player bounce wait complete velocity=%s seed_state=%d" % [str(motor.get_snapshot().velocity_snapshot), seed.get_state()])
	var returned := await _wait_for_seed_state(seed, ResonanceSeed.State.DORMANT, 120)
	_expect(returned, "seed returns from Cooldown to Dormant")
	if not returned:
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
	seed.request_return(&"test_abort")
	_expect(
		seed.get_state() == ResonanceSeed.State.RETURNING,
		"invalid/aborted flight enters Returning"
	)
	print("SEED TEST: first return wait complete state=%d" % seed.get_state())
	var aborted_returned := await _wait_for_seed_state(seed, ResonanceSeed.State.DORMANT, 120)
	_expect(aborted_returned, "Returning path completes without a soft lock")
	if not aborted_returned:
		quit(1)
		return

	print("SEED TEST: abort return wait complete state=%d" % seed.get_state())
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


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
