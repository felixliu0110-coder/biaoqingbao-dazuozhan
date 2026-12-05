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
	var direct_floor := _floor_id(encounter, "DirectApproach")
	var wrong_floor := _floor_id(encounter, "StartSafeGround")
	# Crossing the direct gate while supported by the start platform is not route evidence.
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 1, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 2, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), tick + 3, wrong_floor)
	_expect(controller.get_selected_route_id().is_empty(), "wrong platform collider cannot select the direct route")
	# Re-establish a stable baseline on the authored direct approach before crossing.
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 4, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 5, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), tick + 6, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), tick + 7, direct_floor)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "direct route requires stable contact with DirectApproach")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.0), tick + 7, direct_floor)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "duplicate Motor physics tick cannot change route evidence")

	# Commit the bridge gate with two stable samples on BridgeDeck.
	var bridge_floor := _floor_id(encounter, "BridgeDeck")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -12.0), tick + 8, bridge_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -12.0), tick + 9, bridge_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -12.0), tick + 10, bridge_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -13.0), tick + 11, bridge_floor)
	_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "bridge_commit advances only after BridgeDeck contact evidence")
	_expect(controller.get_completed_route_id().is_empty(), "crossing bridge_commit alone cannot complete the route")
	# East exit is crossed only after landing on the authored EastLanding platform.
	var east_floor := _floor_id(encounter, "EastLanding")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -20.5), tick + 12, east_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -20.5), tick + 13, east_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -20.5), tick + 14, east_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -21.5), tick + 15, east_floor)
	_expect(controller.get_completed_route_id() == &"direct_bridge", "direct route completes only after EastLanding-supported exit crossing")
	controller.abort_run(&"test_direct_route")

	var gap_run := controller.begin_run()
	_expect(not gap_run.is_empty() and gap_run != run_id, "sampling restart receives a fresh run identity")
	var gap_tick := tick + 20
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), gap_tick, _floor_id(encounter, "DirectApproach"))
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), gap_tick + 1, _floor_id(encounter, "DirectApproach"))
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.5), gap_tick + 3, _floor_id(encounter, "DirectApproach"))
	_expect(controller.get_selected_route_id().is_empty(), "missing physics tick resets the segment baseline instead of joining distant samples")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -3.5), gap_tick + 4, _floor_id(encounter, "DirectApproach"))
	_expect(controller.get_selected_route_id().is_empty(), "reverse crossing cannot select the direct route")
	controller.abort_run(&"test_gap_and_reverse")

	var observation_run := controller.begin_run()
	var observation_tick := tick + 30
	var observation_floor := _floor_id(encounter, "ObservationSlope")
	_emit_snapshot(motor, player, Vector3(-5.0, 1.2, -4.0), observation_tick, observation_floor)
	_emit_snapshot(motor, player, Vector3(-5.0, 1.2, -4.0), observation_tick + 1, observation_floor)
	_emit_snapshot(motor, player, Vector3(-5.0, 1.2, -4.0), observation_tick + 2, observation_floor)
	_emit_snapshot(motor, player, Vector3(-4.0, 1.2, -4.0), observation_tick + 3, observation_floor)
	_expect(controller.get_selected_route_id() == &"observation_detour", "rotated observation entry requires ObservationSlope contact")
	controller.abort_run(&"test_observation_route")
	_expect(not controller.is_run_active(), "aborting route run clears its temporary context")

	host.free()
	print("")
	print("Encounter route sampling tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _floor_id(encounter: Node, node_name: String) -> int:
	return (encounter.get_node("Geometry/" + node_name) as CollisionObject3D).get_instance_id()


func _emit_snapshot(motor: CharacterMotor, player: CharacterBody3D, position: Vector3, physics_tick: int, floor_collider_id: int = 0) -> void:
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
		0,
		floor_collider_id
	)
	motor.snapshot_updated.emit(snapshot)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
