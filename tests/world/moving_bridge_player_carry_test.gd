extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(host_scene), "player runtime host scene loads")
	if not is_instance_valid(host_scene):
		quit(1)
		return


	var host := host_scene.instantiate()
	root.add_child(host)
	await process_frame
	host.get_node("World/Floor").queue_free()
	host.get_node("World/TetherAnchor").queue_free()
	await process_frame


	var encounter_scene := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(encounter_scene), "root-gorge scene loads for moving-platform carry test")
	if not is_instance_valid(encounter_scene):
		host.free()
		quit(1)
		return
	var encounter := encounter_scene.instantiate()
	host.add_child(encounter)
	await process_frame
	await physics_frame


	var player := host.get_node("Player") as CharacterBody3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	var bridge := encounter.get_node("Geometry/BridgeDeck") as AnimatableBody3D
	var motion := encounter.get_node("Mechanisms/BridgeMotion") as RootBridgeMotionController
	var rules := encounter.get_node("Mechanisms/RootBridge") as RootBridgeController
	var wind := encounter.get_node("Mechanisms/WindCycle") as WindCycleController
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(player) and is_instance_valid(motor), "test uses the real Player CharacterBody3D and CharacterMotor")
	_expect(is_instance_valid(bridge) and is_instance_valid(motion), "test uses the authored AnimatableBody3D bridge and motion controller")
	if not is_instance_valid(player) or not is_instance_valid(motor) or not is_instance_valid(bridge) or not is_instance_valid(motion) or not is_instance_valid(rules) or not is_instance_valid(wind) or not is_instance_valid(companion):
		host.free()
		quit(1)
		return


	wind.set_process(false)
	wind.weak_duration = 0.1
	wind.building_duration = 0.1
	_expect((player.platform_floor_layers & bridge.collision_layer) != 0 and player.platform_on_leave == CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY, "Motor explicitly follows bridge floor layers and inherits platform velocity on leave")


	player.global_position = Vector3(0.0, 0.7, -15.5)
	player.velocity = Vector3.ZERO
	player.force_update_transform()
	await _wait_physics_frames(12)
	var initial_snapshot := motor.get_snapshot()
	_expect(initial_snapshot.grounded and initial_snapshot.floor_collider_id == bridge.get_instance_id(), "real CharacterMotor settles on BridgeDeck and reports its collider identity")


	var run_id: StringName = &"moving_bridge_carry_test:stable"
	rules.bind_companion_authority(companion)
	rules.begin_run(run_id)
	wind.begin_run(run_id)
	rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	_expect(rules.set_companion_anchor_active(true, run_id, companion), "authorized companion contribution is accepted for the carry test")
	var tether := TetherSnapshot.new(&"moving_bridge_carry_tether", run_id, &"little_timid_far_vine", true, 1, Vector3.ZERO, Vector3(0.0, 1.0, -2.0), 2.0, 0.5, Vector3.FORWARD, &"valid")
	_expect(rules.consume_tether_snapshot(tether) and rules.is_passage_stable(), "same-run tether and companion facts establish stable bridge passage")


	var stable_sample := await _sample_carry(player, motor, bridge, 180)
	_expect(stable_sample["grounded"] >= 160 and stable_sample["bridge_floor"] >= 160, "player remains physically supported during stable sway (%d/%d)" % [stable_sample["grounded"], stable_sample["bridge_floor"]])
	_expect(stable_sample["max_local_drift"] < 0.45, "stable-sway carry bounds bridge-local drift (%.3f m)" % stable_sample["max_local_drift"])


	wind.advance_cycle(0.1)
	wind.advance_cycle(0.1)
	rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	_expect(wind.get_phase_id() == &"GUST" and not rules.is_passage_stable(), "real wind cycle creates an unstable high-pressure bridge phase")
	var gust_sample := await _sample_carry(player, motor, bridge, 180)
	_expect(gust_sample["grounded"] >= 150 and gust_sample["bridge_floor"] >= 150, "player remains supported through unstable bridge motion (%d/%d)" % [gust_sample["grounded"], gust_sample["bridge_floor"]])
	_expect(gust_sample["max_local_drift"] < 0.65, "gust motion bounds stationary-player bridge-local drift (%.3f m)" % gust_sample["max_local_drift"])


	rules.end_run()
	wind.end_run(run_id)
	var reset_sample := await _sample_carry(player, motor, bridge, 120)
	_expect(bridge.rotation.is_equal_approx(Vector3.ZERO), "run end restores the authored bridge rest rotation")
	_expect(reset_sample["grounded"] >= 100 and reset_sample["bridge_floor"] >= 100, "player remains supported while bridge returns to rest")


	var jump_run: StringName = &"moving_bridge_carry_test:jump"
	rules.begin_run(jump_run)
	wind.begin_run(jump_run)
	wind.advance_cycle(0.1)
	wind.advance_cycle(0.1)
	rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), jump_run)
	await _wait_physics_frames(24)
	var jump_origin := player.global_position
	var platform_velocity_before_jump := player.get_platform_velocity()
	_expect(platform_velocity_before_jump.length() > 0.05, "moving bridge exposes measurable velocity at the player's contact point")
	_expect(motor.request_jump(7701), "Motor accepts a jump request while supported by moving bridge")
	var became_airborne := false
	for index in range(12):
		await physics_frame
		if not motor.get_snapshot().grounded:
			became_airborne = true
			break
	_expect(became_airborne, "player leaves moving platform through normal Motor jump path")
	var expected_leave_velocity := platform_velocity_before_jump + Vector3(0.0, motor.jump_velocity - motor.gravity / float(Engine.get_physics_ticks_per_second()), 0.0)
	print("Moving bridge jump velocity trace: platform=%s angular=%s actual=%s expected=%s" % [platform_velocity_before_jump, player.get_platform_angular_velocity(), player.velocity, expected_leave_velocity])
	_expect(player.global_position.y > jump_origin.y + 0.08 and is_finite(player.velocity.x) and is_finite(player.velocity.y) and is_finite(player.velocity.z), "moving-platform jump has upward displacement and finite inherited velocity")
	_expect(player.velocity.distance_to(expected_leave_velocity) < 0.2, "jump velocity includes the moving platform's measured contact-point velocity")


	motor.stop_horizontal_motion()
	rules.end_run()
	wind.end_run(jump_run)
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))
	_expect(player.global_position.distance_to(Vector3(0.0, 1.2, 0.0)) < 0.05 and motor.get_snapshot().velocity_snapshot.is_zero_approx(), "Motor reset clears platform carry and restores checkpoint transform")


	host.free()
	print("")
	print("Moving bridge player carry tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _sample_carry(player: CharacterBody3D, motor: CharacterMotor, bridge: AnimatableBody3D, frames: int) -> Dictionary:
	var initial_local := bridge.to_local(player.global_position)
	var max_local_drift := 0.0
	var grounded_count := 0
	var bridge_floor_count := 0
	for index in range(frames):
		await physics_frame
		var snapshot := motor.get_snapshot()
		if snapshot.grounded:
			grounded_count += 1
		if snapshot.grounded and snapshot.floor_collider_id == bridge.get_instance_id():
			bridge_floor_count += 1
		var local_position := bridge.to_local(player.global_position)
		var horizontal_drift := Vector2(local_position.x - initial_local.x, local_position.z - initial_local.z).length()
		max_local_drift = maxf(max_local_drift, horizontal_drift)
	return {"grounded": grounded_count, "bridge_floor": bridge_floor_count, "max_local_drift": max_local_drift}


func _wait_physics_frames(count: int) -> void:
	for index in range(count):
		await physics_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)