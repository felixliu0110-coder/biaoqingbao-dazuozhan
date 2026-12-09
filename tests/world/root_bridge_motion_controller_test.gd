extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var encounter_scene := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(encounter_scene), "root-gorge encounter scene loads for bridge motion integration")
	if not is_instance_valid(encounter_scene):
		quit(1)
		return

	var encounter := encounter_scene.instantiate()
	root.add_child(encounter)
	await process_frame

	var bridge := encounter.get_node("Geometry/BridgeDeck") as AnimatableBody3D
	var motion := encounter.get_node("Mechanisms/BridgeMotion") as RootBridgeMotionController
	var bridge_rules := encounter.get_node("Mechanisms/RootBridge") as RootBridgeController
	var wind := encounter.get_node("Mechanisms/WindCycle") as WindCycleController
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(bridge) and is_instance_valid(motion), "scene wires BridgeMotion to the authored AnimatableBody3D deck")
	_expect(is_instance_valid(bridge_rules) and is_instance_valid(wind), "scene provides the bridge rule and encounter wind authorities")
	if not is_instance_valid(bridge) or not is_instance_valid(motion) or not is_instance_valid(bridge_rules) or not is_instance_valid(wind) or not is_instance_valid(companion):
		encounter.queue_free()
		await process_frame
		quit(1)
		return

	wind.set_process(false)
	wind.weak_duration = 0.1
	wind.building_duration = 0.1
	var rest_rotation := bridge.rotation
	for index in range(3):
		await physics_frame
	_expect(bridge.rotation.is_equal_approx(rest_rotation), "idle bridge remains at its authored rest rotation")
	_expect(motion.get_motion_amplitude_degrees() == 0.0, "bridge has no motion amplitude outside an active matching run")

	var run_id: StringName = &"root_bridge_motion_test:1"
	bridge_rules.bind_companion_authority(companion)
	bridge_rules.begin_run(run_id)
	wind.begin_run(run_id)
	bridge_rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	wind.advance_cycle(0.1)
	wind.advance_cycle(0.1)
	_expect(wind.get_phase_id() == &"GUST" and wind.get_normalized_pressure() >= 0.8, "wind cycle reaches a high-pressure gust deterministically")
	bridge_rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	for index in range(90):
		await physics_frame
	var unstable_amplitude := motion.get_motion_amplitude_degrees()
	var gust_lean := motion.get_wind_lean_degrees()
	_expect(unstable_amplitude > 2.4, "high wind pressure produces a visibly larger unstable bridge motion amplitude")
	_expect(gust_lean > 0.9, "bridge develops a readable one-direction lean as the gust pressure builds")
	_expect(absf(bridge.rotation.x - rest_rotation.x) > 0.001, "AnimatableBody3D bridge deck physically receives the driven pitch transform")

	wind.begin_run(run_id)
	bridge_rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	_expect(bridge_rules.set_companion_anchor_active(true, run_id, companion), "authorized companion fact can activate its anchor contribution")
	var tether_snapshot := TetherSnapshot.new(
		&"bridge_motion_test_tether",
		run_id,
		&"little_timid_far_vine",
		true,
		1,
		Vector3.ZERO,
		Vector3(0.0, 1.0, -2.0),
		2.0,
		0.5,
		Vector3.FORWARD,
		&"valid"
	)
	_expect(bridge_rules.consume_tether_snapshot(tether_snapshot), "same-run valid tether snapshot is accepted by bridge rule authority")
	_expect(bridge_rules.is_passage_stable(), "safe wind plus valid tether and companion anchor establish stable passage")
	for index in range(90):
		await physics_frame
	var stable_amplitude := motion.get_motion_amplitude_degrees()
	_expect(is_equal_approx(stable_amplitude, motion.stable_sway_degrees), "stable passage reduces motion to the authored stable sway amplitude")
	_expect(stable_amplitude < unstable_amplitude, "stable passage moves less than the high-pressure unstable bridge")
	_expect(motion.get_wind_lean_degrees() < 0.3, "the directional wind lean eases almost flat during the safe weak-wind window")

	wind.advance_cycle(0.2)
	bridge_rules.set_wind_state(wind.get_phase_id(), wind.get_normalized_pressure(), run_id)
	_expect(wind.get_phase_id() == &"GUST", "the same encounter wind cycle returns to a gust without restarting the run")
	_expect(not bridge_rules.is_passage_stable(), "high wind removes passage stability even while both contributions remain")
	for index in range(3):
		await physics_frame
	_expect(motion.get_motion_amplitude_degrees() > stable_amplitude, "bridge motion responds again when the same passage becomes unstable")
	_expect(motion.get_wind_lean_degrees() > 0.9, "a returning gust restores the directional lean without resetting the encounter")

	bridge_rules.end_run()
	wind.end_run(run_id)
	for index in range(90):
		await physics_frame
	_expect(motion.get_motion_amplitude_degrees() == 0.0, "ending the encounter run clears bridge motion amplitude")
	_expect(motion.get_wind_lean_degrees() == 0.0, "ending the encounter run clears the wind lean")
	_expect(bridge.rotation.is_equal_approx(rest_rotation), "bridge deck smoothly restores its exact authored rest rotation after run end")

	encounter.queue_free()
	await process_frame
	print("")
	print("RootBridgeMotionController tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
