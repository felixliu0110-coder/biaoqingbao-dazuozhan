extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(host_scene), "player runtime lab loads")
	if not is_instance_valid(host_scene):
		quit(1)
		return
	var host := host_scene.instantiate()
	root.add_child(host)
	await process_frame
	await physics_frame
	var player := host.get_node("Player") as CharacterBody3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	var resolver := host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := host.get_node("TetherSessionController") as TetherSessionController

	var encounter_scene := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(encounter_scene), "root gorge scene loads")
	if not is_instance_valid(encounter_scene):
		host.free()
		quit(1)
		return
	var encounter := encounter_scene.instantiate()
	host.add_child(encounter)
	await process_frame
	var controller := encounter.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	_expect(controller.bind_runtime(tether, resolver, player, motor), "encounter binds parent-owned Motor and player")
	motor.set_physics_process(false)

	var run_id := controller.begin_run()
	_expect(not run_id.is_empty(), "route sampling run begins")
	var tick := motor.get_snapshot().physics_tick + 10
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), tick)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), tick + 1)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), tick + 2)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 3)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "consecutive grounded Motor snapshots select the direct route")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.0), tick + 3)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "duplicate Motor physics tick cannot change route evidence")

	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -21.0), tick + 4)
	_expect(controller.get_completed_route_id().is_empty(), "one large movement segment cannot chain bridge and exit gates")
	_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "only the next ordered gate is sampled after route selection")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -22.0), tick + 5)
	_expect(controller.get_completed_route_id().is_empty(), "remaining beyond the exit plane does not retroactively cross it")
	controller.abort_run(&"test_direct_route")

	var gap_run := controller.begin_run()
	_expect(not gap_run.is_empty() and gap_run != run_id, "sampling restart receives a fresh run identity")
	var gap_tick := tick + 20
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), gap_tick)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), gap_tick + 1)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), gap_tick + 3)
	_expect(controller.get_selected_route_id().is_empty(), "missing physics tick resets the segment baseline instead of joining distant samples")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -2.5), gap_tick + 4)
	_expect(controller.get_selected_route_id().is_empty(), "reverse crossing cannot select the direct route")
	controller.abort_run(&"test_gap_and_reverse")

	var observation_run := controller.begin_run()
	var observation_tick := gap_tick + 10
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), observation_tick)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), observation_tick + 1)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), observation_tick + 2)
	_emit_snapshot(motor, player, Vector3(-3.0, 1.2, -4.5), observation_tick + 3)
	_expect(controller.get_selected_route_id() == &"observation_detour", "rotated observation entry gate selects the observation route")
	controller.abort_run(&"test_observation_route")
	_expect(not controller.is_run_active(), "aborting route run clears its temporary context")

	host.free()
	print("")
	print("Encounter route sampling tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _emit_snapshot(motor: CharacterMotor, player: CharacterBody3D, position: Vector3, physics_tick: int) -> void:
	player.global_position = position
	player.force_update_transform()
	var snapshot := MotorSnapshot.new(
		true,
		MotorSnapshot.VerticalPhase.GROUNDED,
		false,
		false,
		Vector3.ZERO,
		Vector3.UP,
		false,
		physics_tick,
		0
	)
	motor.snapshot_updated.emit(snapshot)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
