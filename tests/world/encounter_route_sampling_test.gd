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

	var challenge_events: Array[Dictionary] = []
	var rejected_events: Array[Dictionary] = []
	controller.challenge_completed.connect(func(route_id: StringName, completed_run: StringName, contribution_ids: Array[StringName]): challenge_events.append({"route": route_id, "run": completed_run, "contributions": contribution_ids}))
	controller.challenge_completion_rejected.connect(func(route_id: StringName, rejected_run: StringName, reason: StringName): rejected_events.append({"route": route_id, "run": rejected_run, "reason": reason}))
	var run_id := controller.begin_run()
	_expect(not run_id.is_empty(), "route sampling run begins")
	var tick := motor.get_snapshot().physics_tick + 10
	var direct_floor := _floor_id(encounter, "GorgeApproachGround")
	var wrong_floor := (host.get_node("World/Floor") as CollisionObject3D).get_instance_id()
	# Crossing the direct gate while supported by the unrelated chapter floor is not route evidence.
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick + 1, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick + 2, wrong_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -5.5), tick + 3, wrong_floor)
	_expect(controller.get_selected_route_id().is_empty(), "unrelated floor collider cannot select the direct route")
	# Re-establish a stable baseline on the authored direct approach before crossing.
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick + 4, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -5.5), tick + 5, direct_floor)
	_expect(controller.get_selected_route_id().is_empty(), "changing floor collider resets grounded stability and cannot immediately cross a gate")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick + 6, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), tick + 7, direct_floor)
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -5.5), tick + 8, direct_floor)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "direct route requires stable contact with the unified gorge approach body")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -5.0), tick + 8, direct_floor)
	_expect(controller.get_selected_route_id() == &"direct_bridge", "duplicate Motor physics tick cannot change route evidence")

	# An unstable bridge cannot accept the commit crossing. The gate remains
	# available to retry after the live same-run contribution becomes valid.
	var bridge_floor := _floor_id(encounter, "BridgeDeck")
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -12.0), Vector3(0.0, 1.2, -13.0), tick + 9, bridge_floor)
	_expect(controller._route_sequence.get_next_gate_id() == &"bridge_commit", "unstable bridge_commit remains unconsumed and retryable")
	_expect(controller.get_completed_route_id().is_empty(), "unstable bridge crossing cannot complete the route")
	# The companion must reach its anchor through its own physics behavior; no test-side fact injection.
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var wind_cycle := encounter.get_node("Mechanisms/WindCycle") as WindCycleController
	wind_cycle.set_process(false)
	_expect(await _activate_companion_bridge(controller, tether, companion, run_id, 1000), "real companion behavior and tether snapshots establish a stable bridge in the current run")
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -12.0), Vector3(0.0, 1.2, -13.0), tick + 13, bridge_floor)
	_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "bridge_commit can be retried after the same-run passage becomes stable")
	var east_floor := _floor_id(encounter, "EastLanding")
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -22.0), Vector3(0.0, 1.2, -23.0), tick + 17, east_floor)
	_expect(controller.get_completed_route_id() == &"direct_bridge", "direct route completes only after EastLanding-supported exit crossing")
	_expect(challenge_events.size() == 1, "route evidence becomes a challenge completion only while RootBridge is stable")
	_expect(challenge_events.size() == 1 and challenge_events[0]["contributions"] == [&"little_timid_fixed_anchor"], "challenge completion records the verified companion contribution separately from route ID")
	controller.abort_run(&"test_direct_route")

	var gap_run := controller.begin_run()
	_expect(not gap_run.is_empty() and gap_run != run_id, "sampling restart receives a fresh run identity")
	var gap_tick := tick + 20
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), gap_tick, _floor_id(encounter, "GorgeApproachGround"))
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), gap_tick + 1, _floor_id(encounter, "GorgeApproachGround"))
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -5.5), gap_tick + 3, _floor_id(encounter, "GorgeApproachGround"))
	_expect(controller.get_selected_route_id().is_empty(), "missing physics tick resets the segment baseline instead of joining distant samples")
	_emit_snapshot(motor, player, Vector3(0.0, 1.2, -4.6), gap_tick + 4, _floor_id(encounter, "GorgeApproachGround"))
	_expect(controller.get_selected_route_id().is_empty(), "reverse crossing cannot select the direct route")
	controller.abort_run(&"test_gap_and_reverse")

	var observation_run := controller.begin_run()
	var observation_tick := tick + 30
	var observation_floor := _floor_id(encounter, "ObservationSlope")
	_emit_gate_crossing(motor, player, Vector3(-5.0, 1.2, -4.0), Vector3(-4.0, 1.2, -4.0), observation_tick, observation_floor)
	_expect(controller.get_selected_route_id() == &"observation_detour", "rotated observation entry requires ObservationSlope contact")
	_emit_gate_crossing(motor, player, Vector3(-5.0, 1.2, -4.0), Vector3(-5.0, 1.2, -5.0), observation_tick + 4, observation_floor)
	_expect(controller._route_sequence.get_next_gate_id() == &"root_branch_pass", "observation stand gate is required after observation entry")
	_emit_gate_crossing(motor, player, Vector3(-4.0, 1.2, -6.5), Vector3(-4.0, 1.2, -8.0), observation_tick + 8, _floor_id(encounter, "LowRootBranch"))
	_expect(controller._route_sequence.get_next_gate_id() == &"anchor_side_arrival", "low root branch requires its own grounded collider evidence")
	_emit_gate_crossing(motor, player, Vector3(-3.0, 1.2, -10.0), Vector3(-3.0, 1.2, -11.0), observation_tick + 12, _floor_id(encounter, "AnchorSidePlatform"))
	_expect(controller._route_sequence.get_next_gate_id() == &"bridge_commit", "anchor side arrival requires the authored side platform")
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -12.0), Vector3(0.0, 1.2, -13.0), observation_tick + 16, _floor_id(encounter, "BridgeDeck"))
	_expect(controller._route_sequence.get_next_gate_id() == &"bridge_commit", "observation route cannot commit an unstable shared bridge")
	_expect(await _activate_companion_bridge(controller, tether, companion, observation_run, 2000), "observation route also requires the real companion behavior and live tether");
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -12.0), Vector3(0.0, 1.2, -13.0), observation_tick + 20, _floor_id(encounter, "BridgeDeck"))
	_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "observation route retries the shared bridge gate after stable contribution")
	_emit_gate_crossing(motor, player, Vector3(0.0, 1.2, -22.0), Vector3(0.0, 1.2, -23.0), observation_tick + 24, _floor_id(encounter, "EastLanding"))
	_expect(controller.get_completed_route_id() == &"observation_detour", "observation route completes after its ordered path and shared bridge exit")
	_expect(challenge_events.size() == 2 and challenge_events[1]["route"] == &"observation_detour", "observation route and companion contribution are preserved as independent completion dimensions")
	controller.abort_run(&"test_observation_route")
	var rejected_run := controller.begin_run()
	controller._on_route_sequence_completed(&"direct_bridge", rejected_run)
	_expect(rejected_events.size() == 1 and rejected_events[0]["reason"] == &"bridge_passage_not_stable", "a completed route without stable bridge facts is rejected")
	_expect(not controller.is_run_active(), "rejected challenge completion aborts and clears the temporary run")
	_expect(not controller.is_run_active(), "aborting route run clears its temporary context")

	host.free()
	print("")
	print("Encounter route sampling tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _activate_companion_bridge(controller: LittleTimidEncounterController, tether: TetherSessionController, companion: LittleTimidCompanion, run_id: StringName, physics_tick: int) -> bool:
	companion.approach_speed = 5.0
	var snapshot := TetherSnapshot.new(
		StringName("route_test_tether:%s" % run_id),
		run_id,
		&"little_timid_near_vine",
		true,
		physics_tick,
		Vector3.ZERO,
		Vector3(0.0, 1.35, -4.0),
		4.0,
		0.5,
		Vector3.RIGHT,
		&"valid"
	)
	tether.tether_snapshot_updated.emit(snapshot)
	for index in range(180):
		await physics_frame
	return companion.is_anchor_fact_active() and controller._root_bridge.is_passage_stable()


func _emit_gate_crossing(motor: CharacterMotor, player: CharacterBody3D, start_position: Vector3, end_position: Vector3, start_tick: int, floor_collider_id: int) -> void:
	_emit_snapshot(motor, player, start_position, start_tick, floor_collider_id)
	_emit_snapshot(motor, player, start_position, start_tick + 1, floor_collider_id)
	_emit_snapshot(motor, player, start_position, start_tick + 2, floor_collider_id)
	_emit_snapshot(motor, player, end_position, start_tick + 3, floor_collider_id)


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
