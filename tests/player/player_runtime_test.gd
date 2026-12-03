extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world: Node3D
var _body: CharacterBody3D
var _motor: CharacterMotor


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_create_physics_fixture()
	await _wait_physics_frames(90)

	_test_initial_ground_contact()
	await _test_horizontal_motor_motion()
	await _test_jump_request()
	await _test_motion_lock_keeps_snapshot_fresh()
	await _test_vertical_impulse_is_not_rejected_by_horizontal_limit()
	_test_impulse_token_is_idempotent()
	_test_horizontal_impulse_limit()
	_test_reset_motion_clears_velocity_and_input()
	await _test_fall_boundary_fact()

	print("")
	print("Player runtime tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _create_physics_fixture() -> void:
	_world = Node3D.new()
	_world.name = "PlayerRuntimeTestWorld"
	root.add_child(_world)

	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)

	_body = CharacterBody3D.new()
	_body.name = "PlayerBody"
	var player_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_shape.shape = capsule
	_body.add_child(player_shape)
	_body.position = Vector3(0.0, 1.2, 0.0)
	_world.add_child(_body)

	_motor = CharacterMotor.new()
	_motor.name = "CharacterMotor"
	_body.add_child(_motor)


func _test_initial_ground_contact() -> void:
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.grounded, "motor reports grounded after physical settling")
	_expect(
		snapshot.vertical_phase == MotorSnapshot.VerticalPhase.GROUNDED,
		"grounded snapshot reports GROUNDED vertical phase"
	)


func _test_horizontal_motor_motion() -> void:
	_motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	await _wait_physics_frames(12)
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.velocity_snapshot.z < -0.5, "motor integrates requested horizontal movement")
	_motor.stop_horizontal_motion()
	await _wait_physics_frames(12)


func _test_jump_request() -> void:
	_expect(_motor.get_snapshot().grounded, "player returns to ground before jump test")
	_expect(_motor.request_jump(101), "motor accepts a positive jump sequence")
	await _wait_physics_frames(1)
	_expect(
		_motor.get_snapshot().velocity_snapshot.y > 0.0,
		"jump request is consumed by the physics motor"
	)


func _test_motion_lock_keeps_snapshot_fresh() -> void:
	_motor.set_motion_locked(true)
	await _wait_physics_frames(1)
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.motion_locked, "snapshot reflects motion lock")
	_expect(snapshot.velocity_snapshot.is_zero_approx(), "locked motor clears velocity")
	_expect(snapshot.physics_tick > 0, "locked motor continues advancing physical snapshots")
	_motor.set_motion_locked(false)


func _test_vertical_impulse_is_not_rejected_by_horizontal_limit() -> void:
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))
	await _wait_physics_frames(90)
	_expect(
		_motor.request_external_impulse(Vector3(0.0, 18.0, 0.0), &"test_vertical_bounce"),
		"strong vertical bounce impulse passes independent vertical limit"
	)
	await _wait_physics_frames(1)
	_expect(
		_motor.get_snapshot().velocity_snapshot.y > 15.0,
		"accepted vertical bounce impulse reaches motor velocity"
	)


func _test_impulse_token_is_idempotent() -> void:
	_expect(
		not _motor.request_external_impulse(Vector3(0.0, 4.0, 0.0), &"test_vertical_bounce"),
		"already consumed impulse token cannot be queued twice"
	)


func _test_horizontal_impulse_limit() -> void:
	_expect(
		not _motor.request_external_impulse(Vector3(17.0, 0.0, 0.0), &"test_horizontal_over_limit"),
		"horizontal impulse above configured limit is rejected"
	)


func _test_reset_motion_clears_velocity_and_input() -> void:
	_motor.set_move_direction(Vector3.RIGHT)
	_motor.request_jump(202)
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(2.0, 1.2, 0.0)))
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.velocity_snapshot.is_zero_approx(), "reset clears velocity immediately")
	_expect(_motor._move_direction.is_zero_approx(), "reset clears cached movement input")
	_expect(_motor._pending_jump_sequence == 0, "reset clears pending jump request")
	_expect(
		_body.global_position.is_equal_approx(Vector3(2.0, 1.2, 0.0)),
		"reset moves body to requested checkpoint transform"
	)


func _test_fall_boundary_fact() -> void:
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, -40.0, 0.0)))
	await _wait_physics_frames(1)
	_expect(
		_motor.get_snapshot().falling_out_of_bounds,
		"motor snapshot reports falling below configured world boundary"
	)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
