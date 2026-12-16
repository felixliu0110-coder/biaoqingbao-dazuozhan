extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world: Node3D
var _body: CharacterBody3D
var _floor_body: StaticBody3D
var _motor: CharacterMotor
var _pulse_events: Array[Dictionary] = []
var _interaction_rejections: Array[StringName] = []
var _interaction_accepts: Array[int] = []
var _world_results: Array[Dictionary] = []
var _accepted_pulse_tokens: Array[StringName] = []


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
	_test_immediate_impulse_commit_is_atomic()
	_test_impulse_token_is_idempotent()
	_test_horizontal_impulse_limit()
	await _test_reset_motion_clears_velocity_and_input()
	await _test_fall_boundary_fact()
	await _test_formal_scene_wiring()

	print("")
	print("Player runtime tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _create_physics_fixture() -> void:
	_world = Node3D.new()
	_world.name = "PlayerRuntimeTestWorld"
	root.add_child(_world)

	_floor_body = StaticBody3D.new()
	_floor_body.name = "Floor"
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	_floor_body.add_child(floor_shape)
	_floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(_floor_body)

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
	), "player")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.CANCEL,
		2,
		31,
		Vector2.ZERO,
		InputIntent.CancelReason.TOUCH_CANCELLED
	), "player")
	_expect(_pulse_events.is_empty(), "expression CANCEL never creates a pulse token")
	_expect(expression._active_input_sequence == 0, "expression CANCEL clears the active gesture")

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 3, 32
	), "player")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 4, 32
	), "player")
	_expect(_pulse_events.size() == 1, "matching expression END releases exactly one pulse")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 5, 32
	), "player")
	_expect(_pulse_events.size() == 1, "duplicate expression END cannot release twice")

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 6, 33
	), "player")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 7, 34
	), "player")
	_expect(_pulse_events.size() == 1, "expression terminal from another pointer is ignored")
	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 8, 33
	), "player")
	_expect(_pulse_events.size() == 2, "matching pointer can complete its own expression")
	if _pulse_events.size() == 2:
		_expect(
			_pulse_events[0]["token"] != _pulse_events[1]["token"],
			"separate expression releases receive unique pulse tokens"
		)

	expression.handle_expression_intent(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 9, 35
	), "player")
	expression.cancel_input(InputIntent.CancelReason.APP_PAUSED)
	_expect(_pulse_events.size() == 2, "global expression cancellation does not emit a pulse")
	expression.queue_free()


func _test_initial_ground_contact() -> void:
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.grounded, "motor reports grounded after physical settling")
	_expect(snapshot.floor_collider_id == _floor_body.get_instance_id(), "Motor snapshot identifies the actual floor collision body")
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


func _test_immediate_impulse_commit_is_atomic() -> void:
	_motor.set_motion_locked(true)
	var locked_velocity := _body.velocity
	_expect(
		not _motor.try_apply_external_impulse(Vector3(0.0, 9.0, 0.0), &"immediate_locked_probe"),
		"immediate impulse commit rejects a locked Motor"
	)
	_expect(
		_body.velocity.is_equal_approx(locked_velocity),
		"rejected immediate impulse leaves velocity unchanged"
	)
	_motor.set_motion_locked(false)
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))
	await _wait_physics_frames(90)
	_expect(
		_motor.try_apply_external_impulse(Vector3(0.0, 9.0, 0.0), &"immediate_commit_probe"),
		"immediate impulse commit accepts a valid source token"
	)
	var committed_velocity := _body.velocity
	_expect(
		committed_velocity.y > 8.0,
		"successful immediate commit updates Motor velocity before returning"
	)
	_expect(
		not _motor.try_apply_external_impulse(Vector3(0.0, 9.0, 0.0), &"immediate_commit_probe"),
		"immediate impulse token cannot be committed twice"
	)
	_expect(
		_body.velocity.is_equal_approx(committed_velocity),
		"duplicate immediate commit cannot add a second impulse"
	)
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))
	_expect(
		not _motor.try_apply_external_impulse(Vector3(0.0, 9.0, 0.0), &"immediate_commit_probe"),
		"reset does not make a committed impulse token reusable"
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
	var landed_event_ids: Array[int] = []
	_motor.landed.connect(
		func(snapshot: MotorSnapshot): landed_event_ids.append(snapshot.landed_event_id)
	)
	var landed_event_id_before_reset := _motor.get_snapshot().landed_event_id
	_motor.set_move_direction(Vector3.RIGHT)
	_expect(_motor.request_jump(202), "reset probe queues a pending jump before respawn")
	_expect(
		_motor.request_external_impulse(Vector3(2.0, 4.0, 0.0), &"test_pending_reset_impulse"),
		"reset probe queues a pending external impulse before respawn"
	)
	var reset_signal_order: Array[String] = []
	_motor.motion_reset.connect(func(_value: MotorSnapshot): reset_signal_order.append("reset"))
	_motor.snapshot_updated.connect(func(_value: MotorSnapshot): reset_signal_order.append("snapshot"))
	_motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(2.0, 1.2, 0.0)))
	_expect(
		reset_signal_order.size() >= 2
		and reset_signal_order[0] == "reset"
		and reset_signal_order[1] == "snapshot",
		"Motor reset invalidates encounter consumers before publishing the reset snapshot"
	)
	var snapshot := _motor.get_snapshot()
	_expect(snapshot.velocity_snapshot.is_zero_approx(), "reset clears velocity immediately")
	_expect(_motor._move_direction.is_zero_approx(), "reset clears cached movement input")
	_expect(_motor._pending_jump_sequence == 0, "reset clears pending jump request")
	_expect(_motor._pending_impulses.is_empty(), "reset clears queued external impulses")
	_expect(_motor._pending_impulse_tokens.is_empty(), "reset clears pending impulse token ownership")
	_expect(
		_body.global_position.is_equal_approx(Vector3(2.0, 1.2, 0.0)),
		"reset moves body to requested checkpoint transform"
	)
	await _wait_physics_frames(30)
	_expect(_motor.get_snapshot().grounded, "reset body settles on the physical floor after a multi-frame fall")
	_expect(
		_motor.get_snapshot().landed_event_id == landed_event_id_before_reset,
		"first post-reset floor contact does not increment landed_event_id"
	)
	_expect(
		landed_event_ids.is_empty(),
		"first post-reset floor contact does not emit a synthetic landed signal"
	)
	_expect(
		_motor.get_snapshot().velocity_snapshot.is_zero_approx(),
		"cleared movement, jump and impulse inputs do not leak into the respawned body"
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
	var resolver := instance.get_node("TargetResolver") as TargetResolver
	var world_interaction := instance.get_node("WorldInteraction") as WorldInteraction
	_expect(is_instance_valid(scene_motor), "formal scene contains authoritative CharacterMotor")
	_expect(is_instance_valid(router), "formal scene connects InputAdapter and InputRouter")
	_expect(is_instance_valid(camera), "formal scene contains independent CameraController")
	_expect(is_instance_valid(scene_expression), "formal scene contains unified ExpressionSystem")
	_expect(is_instance_valid(interaction), "formal scene contains generic InteractionSystem")
	_expect(is_instance_valid(resolver), "formal scene contains one-shot TargetResolver")
	_expect(is_instance_valid(world_interaction), "formal scene contains idempotent WorldInteraction")
	if is_instance_valid(scene_expression):
		scene_expression.release_cooldown_seconds = 0.0

	var camera_yaw_before_move := camera.global_rotation.y if is_instance_valid(camera) else 0.0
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
		_expect(
			is_equal_approx(camera.global_rotation.y, camera_yaw_before_move),
			"camera yaw remains independent when CharacterMotor turns the player during MOVE"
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
			909,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		router._on_intent_emitted(InputIntent.new(
			InputIntent.Action.JUMP,
			InputIntent.Phase.CANCEL,
			Vector2.ZERO,
			910,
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

		if is_instance_valid(resolver) and is_instance_valid(world_interaction) and is_instance_valid(scene_expression):
			_world_results.clear()
			_accepted_pulse_tokens.clear()
			world_interaction.interaction_result.connect(_on_world_interaction_result)
			world_interaction.accepted_fact.connect(_on_world_accepted_fact)

			var expression_target := TestExpressionTarget.new()
			instance.add_child(expression_target)
			var player_node := instance.get_node("Player") as CharacterBody3D
			expression_target.global_position = player_node.global_position + Vector3(0.0, 1.2, -2.0)
			var generation := resolver.register_expression_target(expression_target, &"test_seed")
			_expect(generation > 0, "resolver registers an expression target with stable identity")

			_pulse_events.clear()
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.EXPRESSION,
				InputIntent.Phase.BEGIN,
				Vector2.ZERO,
				911,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			router._on_intent_emitted(InputIntent.new(
				InputIntent.Action.EXPRESSION,
				InputIntent.Phase.END,
				Vector2.ZERO,
				912,
				InputIntent.Source.SYSTEM,
				0,
				InputIntent.INVALID_POINTER_ID,
				Time.get_ticks_usec()
			))
			await _wait_physics_frames(2)
			_expect(expression_target.receive_count == 1, "pulse release resolves and activates the selected target once")
			_expect(
				not _world_results.is_empty()
				and _world_results[-1]["status"] == WorldInteraction.Status.ACCEPTED,
				"WorldInteraction reports an accepted target result"
			)
			_expect(
				not _accepted_pulse_tokens.is_empty(),
				"only accepted world effects emit an accepted fact"
			)

			if not _pulse_events.is_empty():
				var pulse_token: StringName = _pulse_events[-1]["token"]
				var cached_result := resolver.get_cached_result(pulse_token)
				_expect(cached_result.is_resolved(), "resolver caches the original resolved target handle")
				var duplicate_result := world_interaction.settle_resolution_result(
					pulse_token,
					&"laugh",
					cached_result
				)
				_expect(
					duplicate_result["status"] == WorldInteraction.Status.ACCEPTED
					and expression_target.receive_count == 1,
					"repeated WorldInteraction submission returns the first result without reapplying"
				)

				expression_target.global_position = player_node.global_position + Vector3(0.0, 1.2, -20.0)
				var repeated_resolution := resolver.resolve_request(
					pulse_token,
					&"laugh",
					player_node.global_position + Vector3.UP * 1.35,
					camera.get_aim_forward(),
					5.0,
					42.0,
					player_node
				)
				_expect(
					repeated_resolution.is_resolved(),
					"same PulseToken never re-runs target selection after the target moves"
				)
				var old_handle := cached_result.target_handle
				resolver.unregister_expression_target(&"test_seed")
				resolver.register_expression_target(expression_target, &"test_seed")
				_expect(
					not resolver.validate_handle(old_handle),
					"target generation invalidates a stale handle after re-registration"
				)

				expression_target.global_position = player_node.global_position + Vector3(0.0, 1.2, -2.0)
				var occluder := StaticBody3D.new()
				var occluder_shape := CollisionShape3D.new()
				var occluder_box := BoxShape3D.new()
				occluder_box.size = Vector3(1.0, 1.0, 0.25)
				occluder_shape.shape = occluder_box
				occluder.add_child(occluder_shape)
				var ray_origin := player_node.global_position + Vector3.UP * 1.35
				instance.add_child(occluder)
				occluder.global_position = ray_origin.lerp(expression_target.global_position, 0.5)
				await _wait_physics_frames(1)
				var occluded_result := resolver.resolve_request(
					&"occluded_test_token",
					&"laugh",
					ray_origin,
					camera.get_aim_forward(),
					5.0,
					42.0,
					player_node
				)
				_expect(
					occluded_result.failure_code == TargetResolveResult.FailureCode.OCCLUDED,
					"resolver rejects an otherwise valid target behind world geometry"
				)
				occluder.queue_free()
				resolver.unregister_expression_target(&"test_seed")

			var unsupported_target := TestExpressionTarget.new()
			unsupported_target.supported_expression = &"other"
			instance.add_child(unsupported_target)
			unsupported_target.global_position = player_node.global_position + Vector3(0.0, 1.2, -2.0)
			resolver.register_expression_target(unsupported_target, &"unsupported_seed")
			var unsupported_result := resolver.resolve_request(
				&"unsupported_test_token",
				&"laugh",
				player_node.global_position + Vector3.UP * 1.35,
				camera.get_aim_forward(),
				5.0,
				42.0,
				player_node
			)
			_expect(
				unsupported_result.failure_code == TargetResolveResult.FailureCode.UNSUPPORTED,
				"resolver distinguishes unsupported targets from missing targets"
			)
			resolver.unregister_expression_target(&"unsupported_seed")
			unsupported_target.queue_free()
			expression_target.queue_free()
			await process_frame

		var scene_state := instance.get_node("Player/PlayerState") as PlayerState
		var camera_forward := camera.get_flat_forward()
		scene_state.submit_move_intent(Vector2(0.0, 1.0), 920)
		_expect(
			scene_motor._move_direction.dot(camera_forward) > 0.9,
			"joystick UP maps to camera-forward world movement"
		)
		scene_state.submit_move_intent(Vector2(0.0, -1.0), 921)
		_expect(
			scene_motor._move_direction.dot(camera_forward) < -0.9,
			"joystick DOWN maps to camera-backward world movement"
		)

		var camera_right := camera.get_flat_right()
		scene_state.submit_move_intent(Vector2(1.0, 0.0), 922)
		_expect(
			scene_motor._move_direction.dot(camera_right) > 0.9,
			"joystick RIGHT maps to camera-right world movement"
		)
		scene_state.submit_move_intent(Vector2(-1.0, 0.0), 923)
		_expect(
			scene_motor._move_direction.dot(camera_right) < -0.9,
			"joystick LEFT maps to camera-left world movement"
		)
		var diagonal_forward_right := (camera_forward + camera_right).normalized()
		scene_state.submit_move_intent(Vector2(1.0, 1.0), 924)
		_expect(
			scene_motor._move_direction.dot(diagonal_forward_right) > 0.99
			and scene_motor._move_direction.length() <= 1.001,
			"diagonal forward-right movement is normalized and camera-relative"
		)
		var diagonal_forward_left := (camera_forward - camera_right).normalized()
		scene_state.submit_move_intent(Vector2(-1.0, 1.0), 925)
		_expect(
			scene_motor._move_direction.dot(diagonal_forward_left) > 0.99
			and scene_motor._move_direction.length() <= 1.001,
			"diagonal forward-left movement is normalized and camera-relative"
		)
		var diagonal_back_right := (-camera_forward + camera_right).normalized()
		scene_state.submit_move_intent(Vector2(1.0, -1.0), 926)
		_expect(
			scene_motor._move_direction.dot(diagonal_back_right) > 0.99
			and scene_motor._move_direction.length() <= 1.001,
			"diagonal backward-right movement is normalized and camera-relative"
		)
		var diagonal_back_left := (-camera_forward - camera_right).normalized()
		scene_state.submit_move_intent(Vector2(-1.0, -1.0), 927)
		_expect(
			scene_motor._move_direction.dot(diagonal_back_left) > 0.99
			and scene_motor._move_direction.length() <= 1.001,
			"diagonal backward-left movement is normalized and camera-relative"
		)
		router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)
		await _wait_physics_frames(2)
		_expect(
			scene_motor._move_direction.is_zero_approx(),
			"CancelAll clears motor movement through the bridge"
		)

		var bridge := instance.get_node("PlayerInputBridge") as PlayerInputBridge
		var adapter := instance.get_node("InputSystem/InputAdapter") as InputAdapter
		_expect(
			adapter.expression_selection_requested.is_connected(bridge._on_expression_selection_requested),
			"PlayerInputBridge binds the adapter selection request signal on scene wiring"
		)
		instance.remove_child(bridge)
		_expect(
			not router.move_intent_changed.is_connected(bridge._on_move_intent),
			"PlayerInputBridge disconnects router signals when leaving the scene tree"
		)
		_expect(
			not adapter.expression_selection_requested.is_connected(bridge._on_expression_selection_requested),
			"PlayerInputBridge disconnects the adapter selection signal when leaving the scene tree"
		)
		router._on_intent_emitted(InputIntent.new(
			InputIntent.Action.MOVE,
			InputIntent.Phase.UPDATE,
			Vector2(1.0, 0.0),
			930,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		_expect(
			scene_motor._move_direction.is_zero_approx(),
			"detached PlayerInputBridge cannot deliver stale movement input"
		)
		instance.add_child(bridge)
		await process_frame
		await process_frame
		_expect(
			router.move_intent_changed.is_connected(bridge._on_move_intent),
			"re-entered PlayerInputBridge restores its router signal subscription"
		)
		_expect(
			adapter.expression_selection_requested.is_connected(bridge._on_expression_selection_requested),
			"re-entered PlayerInputBridge restores its adapter selection signal subscription"
		)
		router._on_intent_emitted(InputIntent.new(
			InputIntent.Action.MOVE,
			InputIntent.Phase.UPDATE,
			Vector2(1.0, 0.0),
			931,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		await _wait_physics_frames(3)
		_expect(
			scene_motor._move_direction.x > 0.9,
			"re-entered PlayerInputBridge reconnects input routing exactly once"
		)
		var selection_connections := adapter.expression_selection_requested.get_connections()
		var selection_callables: Array = []
		for connection in selection_connections:
			selection_callables.append(connection.get("callable"))
		_expect(
			selection_callables.count(bridge._on_expression_selection_requested) == 1,
			"adapter selection signal connects to the bridge exactly once"
		)
		if is_instance_valid(scene_expression):
			var equipped_before := scene_expression.equipped_expression_id
			var requested := ExpressionIds.SKEPTIC if equipped_before == ExpressionIds.LAUGH else ExpressionIds.LAUGH
			adapter.expression_selection_requested.emit(requested)
			_expect(
				scene_expression.equipped_expression_id == requested,
				"adapter selection request reaches ExpressionSystem through the bridge"
			)
		router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)

		var input_system := instance.get_node("InputSystem")
		input_system.remove_child(router)
		_expect(
			not adapter.intent_emitted.is_connected(router._on_intent_emitted),
			"InputRouter disconnects its InputAdapter signal when leaving the scene tree"
		)
		adapter.intent_emitted.emit(InputIntent.new(
			InputIntent.Action.MOVE,
			InputIntent.Phase.UPDATE,
			Vector2(1.0, 0.0),
			932,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		_expect(
			router._last_received_sequence == 931,
			"detached InputRouter does not receive adapter intents"
		)
		input_system.add_child(router)
		await process_frame
		await process_frame
		_expect(
			adapter.intent_emitted.is_connected(router._on_intent_emitted),
			"re-entered InputRouter restores its InputAdapter subscription"
		)
		adapter.intent_emitted.emit(InputIntent.new(
			InputIntent.Action.MOVE,
			InputIntent.Phase.UPDATE,
			Vector2(1.0, 0.0),
			933,
			InputIntent.Source.SYSTEM,
			0,
			InputIntent.INVALID_POINTER_ID,
			Time.get_ticks_usec()
		))
		await _wait_physics_frames(3)
		_expect(
			scene_motor._move_direction.x > 0.9,
			"re-entered InputRouter routes fresh adapter input to the player"
		)

		var adapter_viewport := adapter.get_viewport()
		input_system.remove_child(adapter)
		_expect(
			not adapter_viewport.size_changed.is_connected(adapter._on_viewport_size_changed),
			"InputAdapter disconnects viewport resize notifications when leaving the scene tree"
		)
		input_system.add_child(adapter)
		await process_frame
		await process_frame
		_expect(
			adapter_viewport.size_changed.is_connected(adapter._on_viewport_size_changed),
			"re-entered InputAdapter restores viewport resize notifications"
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


func _on_world_interaction_result(
	pulse_token: StringName,
	status: int,
	reason: StringName,
	target: Node3D
) -> void:
	_world_results.append({
		"token": pulse_token,
		"status": status,
		"reason": reason,
		"target": target,
	})


func _on_world_accepted_fact(
	pulse_token: StringName,
	_expression_id: StringName,
	_target: Node3D
) -> void:
	_accepted_pulse_tokens.append(pulse_token)


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	input_sequence: int,
	actor_id: String
) -> void:
	_pulse_events.append({
		"token": pulse_token,
		"expression_id": expression_id,
		"sequence": input_sequence,
		"actor_id": actor_id,
	})


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
