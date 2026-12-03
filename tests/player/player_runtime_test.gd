extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world: Node3D
var _body: CharacterBody3D
var _motor: CharacterMotor
var _pulse_events: Array[Dictionary] = []
var _interaction_rejections: Array[StringName] = []
var _interaction_accepts: Array[int] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_create_physics_fixture()
	await _wait_physics_frames(90)

	_test_expression_lifecycle()
	_test_initial_ground_contact()
	await _test_horizontal_motor_motion()
	await _test_jump_request()
	await _test_motion_lock_keeps_snapshot_fresh()
	await _test_vertical_impulse_is_not_rejected_by_horizontal_limit()
	_test_impulse_token_is_idempotent()
	_test_horizontal_impulse_limit()
	_test_reset_motion_clears_velocity_and_input()
	await _test_fall_boundary_fact()
	await _test_formal_scene_wiring()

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


func _test_expression_lifecycle() -> void:
	_pulse_events.clear()
	var expression := ExpressionSystem.new()
	expression.release_cooldown_seconds = 0.0
	root.add_child(expression)
	expression.pulse_released.connect(_on_pulse_released)

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 1, 31
	))
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.CANCEL,
		2,
		31,
		Vector2.ZERO,
		InputIntent.CancelReason.TOUCH_CANCELLED
	))
	_expect(_pulse_events.is_empty(), "expression CANCEL never creates a pulse token")
	_expect(expression._active_input_sequence == 0, "expression CANCEL clears the active gesture")

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 3, 32
	))
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 4, 32
	))
	_expect(_pulse_events.size() == 1, "matching expression END releases exactly one pulse")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 5, 32
	))
	_expect(_pulse_events.size() == 1, "duplicate expression END cannot release twice")

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 6, 33
	))
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 7, 34
	))
	_expect(_pulse_events.size() == 1, "expression terminal from another pointer is ignored")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 8, 33
	))
	_expect(_pulse_events.size() == 2, "matching pointer can complete its own expression")
	if _pulse_events.size() == 2:
		_expect(
			_pulse_events[0]["token"] != _pulse_events[1]["token"],
			"separate expression releases receive unique pulse tokens"
		)

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 9, 35
	))
	expression.cancel_input(InputIntent.CancelReason.APP_PAUSED)
	_expect(_pulse_events.size() == 2, "global expression cancellation does not emit a pulse")
	expression.queue_free()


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
	_expect(not _motor.request_jump(101), "consumed jump sequence cannot be replayed")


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
	_expect(
		not _motor.request_external_impulse(Vector3(0.0, 18.0, 0.0), &"test_vertical_bounce"),
		"duplicate pending impulse token is rejected before physics consumption"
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


func _test_formal_scene_wiring() -> void:
	var packed_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed_scene), "formal player runtime scene resource loads")
	if not is_instance_valid(packed_scene):
		return

	var instance := packed_scene.instantiate()
	root.add_child(instance)
	await _wait_physics_frames(3)

	var scene_motor := instance.get_node("Player/CharacterMotor") as CharacterMotor
	var router := instance.get_node("InputSystem/InputRouter") as InputRouter
	var camera := instance.get_node("Player/CameraRig/CameraController") as CameraController
	var scene_expression := instance.get_node("ExpressionSystem") as ExpressionSystem
	var interaction := instance.get_node("InteractionSystem") as InteractionSystem
	_expect(is_instance_valid(scene_motor), "formal scene contains authoritative CharacterMotor")
	_expect(is_instance_valid(router), "formal scene connects InputAdapter and InputRouter")
	_expect(is_instance_valid(camera), "formal scene contains independent CameraController")
	_expect(is_instance_valid(scene_expression), "formal scene contains unified ExpressionSystem")
	_expect(is_instance_valid(interaction), "formal scene contains generic InteractionSystem")

	if is_instance_valid(scene_motor) and is_instance_valid(router):
		var move_intent := InputIntent.new(
			InputIntent.Action.MOVE,
			InputIntent.Phase.UPDATE,
			Vector2(1.0, 0.0),
			900,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		)
		router._on_intent_emitted(move_intent)
		await _wait_physics_frames(20)
		_expect(
			scene_motor._move_direction.x > 0.9,
			"PlayerInputBridge converts camera-relative MOVE into world direction"
		)
		_expect(
			(instance.get_node("Player") as CharacterBody3D).rotation.y < -0.5,
			"CharacterMotor owns player facing rotation while moving"
		)
		for _index in range(2):
			await process_frame
		var previous_yaw := camera.global_rotation.y
		var look_intent := InputIntent.new(
			InputIntent.Action.LOOK,
			InputIntent.Phase.UPDATE,
			Vector2(0.05, 0.0),
			901,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		)
		router._on_intent_emitted(look_intent)
		for _index in range(3):
			await process_frame
		_expect(
			not is_equal_approx(camera.global_rotation.y, previous_yaw),
			"PlayerInputBridge routes sequenced LOOK delta into CameraController"
		)
		if is_instance_valid(scene_expression):
			_pulse_events.clear()
			scene_expression.pulse_released.connect(_on_pulse_released)
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.EXPRESSION,
				InputIntent.Phase.BEGIN,
				Vector2.ZERO,
				902,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.EXPRESSION,
				InputIntent.Phase.END,
				Vector2.ZERO,
				903,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			await _wait_physics_frames(2)
			_expect(_pulse_events.size() == 1, "PlayerInputBridge routes expression END to pulse release")

		if is_instance_valid(interaction):
			_interaction_rejections.clear()
			_interaction_accepts.clear()
			interaction.interaction_rejected.connect(_on_interaction_rejected)
			interaction.interaction_accepted.connect(_on_interaction_accepted)
			var target_a := TestInteractable.new()
			var target_b := TestInteractable.new()
			target_b.accept_requests = false
			instance.add_child(target_a)
			instance.add_child(target_b)
			var player_node := instance.get_node("Player") as CharacterBody3D
			target_a.global_position = player_node.global_position + Vector3(0.0, 0.0, -2.0)
			target_b.global_position = player_node.global_position + Vector3(0.0, 0.0, -2.0)
			interaction.register_interactable(target_a, 0, &"目标A")
			interaction.register_interactable(target_b, 10, &"目标B")
			_expect(interaction.set_explicit_focus(target_b), "explicit focus selects the intended interactable")
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.INTERACT,
				InputIntent.Phase.BEGIN,
				Vector2.ZERO,
				906,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			await _wait_physics_frames(2)
			_expect(target_b.request_count == 1, "bridge sends interaction request to focused target")
			_expect(target_a.request_count == 0, "higher-ranked nearby target is not substituted after rejection")
			_expect(
				not _interaction_rejections.is_empty()
				and _interaction_rejections[-1] == &"target_rejected",
				"target rejection is explicitly reported"
			)

			target_b.global_position = player_node.global_position + Vector3(0.0, 0.0, -20.0)
			interaction.request_interaction(907)
			_expect(target_a.request_count == 0, "invalid focused target does not silently transfer the same request")
			_expect(
				_interaction_rejections[-1] == &"target_out_of_range_or_occluded",
				"out-of-range focused target reports a clear rejection"
			)

			interaction.set_explicit_focus(target_a)
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.INTERACT,
				InputIntent.Phase.BEGIN,
				Vector2.ZERO,
				908,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			await _wait_physics_frames(2)
			_expect(target_a.request_count == 1, "new explicit target can receive a later independent request")
			_expect(_interaction_accepts.has(908), "accepted interaction reports its original request sequence")
			target_a.queue_free()
			target_b.queue_free()
			await process_frame

		router._on_intent_emitted(InputIntent.new(
			InputIntent.Action.JUMP,
			InputIntent.Phase.BEGIN,
			Vector2.ZERO,
			904,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		router._on_intent_emitted(InputIntent.new(
			InputIntent.Action.JUMP,
			InputIntent.Phase.CANCEL,
			Vector2.ZERO,
			905,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec(),
			InputIntent.CancelReason.FOCUS_LOST
		))
		await _wait_physics_frames(2)
		_expect(
			scene_motor._pending_jump_sequence == 0,
			"jump CANCEL matches the original pointer owner, not its later event sequence"
		)

		router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)
		await _wait_physics_frames(2)
		_expect(
			scene_motor._move_direction.is_zero_approx(),
			"CancelAll clears motor movement through the bridge"
		)

	instance.queue_free()
	await process_frame


func _make_intent(
	action: int,
	phase: int,
	sequence: int,
	pointer_id: int,
	vector: Vector2 = Vector2.ZERO,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> InputIntent:
	var resolved_cancel_reason := cancel_reason
	if phase == InputIntent.Phase.CANCEL and resolved_cancel_reason == InputIntent.CancelReason.NONE:
		resolved_cancel_reason = InputIntent.CancelReason.TOUCH_CANCELLED
	return InputIntent.new(
		action,
		phase,
		vector,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		resolved_cancel_reason
	)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _on_interaction_rejected(code: StringName, _sequence: int) -> void:
	_interaction_rejections.append(code)


func _on_interaction_accepted(_target: Node3D, sequence: int) -> void:
	_interaction_accepts.append(sequence)


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	input_sequence: int
) -> void:
	_pulse_events.append({
		"token": pulse_token,
		"expression_id": expression_id,
		"sequence": input_sequence,
	})


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
