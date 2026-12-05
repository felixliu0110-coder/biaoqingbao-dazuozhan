extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed), "player runtime lab scene loads")
	if not is_instance_valid(packed):
		quit(1)
		return
	var host := packed.instantiate()
	root.add_child(host)
	await process_frame
	await physics_frame

	var resolver := host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := host.get_node("TetherSessionController") as TetherSessionController
	var player := host.get_node("Player") as Node3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	host.get_node("World/TetherAnchor").queue_free()
	await process_frame

	var encounter_packed := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(encounter_packed), "root gorge encounter scene loads")
	if not is_instance_valid(encounter_packed):
		host.free()
		quit(1)
		return
	var encounter := encounter_packed.instantiate()
	host.add_child(encounter)
	await process_frame
	var controller := encounter.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var near_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	var far_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	var bridge := encounter.get_node("Mechanisms/RootBridge") as RootBridgeController
	var wind := encounter.get_node("Mechanisms/WindCycle") as WindCycleController
	var bridge_motion := encounter.get_node("Mechanisms/BridgeMotion") as RootBridgeMotionController
	var bridge_body := encounter.get_node("Geometry/BridgeDeck") as AnimatableBody3D
	var bridge_rest_rotation_x := bridge_body.rotation.x
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(controller), "encounter controller exists")
	_expect(is_instance_valid(bridge), "root bridge rule controller exists")
	_expect(is_instance_valid(wind), "wind cycle controller exists")
	_expect(is_instance_valid(bridge_motion), "bridge motion controller exists")
	_expect(is_instance_valid(bridge_body) and bridge_body.sync_to_physics, "bridge is an AnimatableBody3D synchronized with physics")
	_expect(bridge_motion.get_bridge_body() == bridge_body, "bridge motion controller owns the authored collision platform")
	_expect(is_instance_valid(companion), "little timid behavior controller exists")
	_expect(encounter.get_node_or_null("RouteEvidence/Gates/DirectEntry") is DirectedRouteGate, "direct route gate is authored in the encounter scene")
	_expect(controller.bind_runtime(tether, resolver, player, motor), "encounter accepts parent-owned player services")
	_expect(near_anchor.supports_tether() and far_anchor.supports_tether(), "both encounter vine anchors register through injected resolver")

	wind.weak_duration = 0.1
	wind.building_duration = 0.1
	wind.gust_duration = 0.1
	wind.easing_duration = 0.1
	var first_run := controller.begin_run()
	wind.set_process(false) # Keep this integration test deterministic; wind transitions are advanced explicitly below.
	companion.approach_speed = 5.0
	_expect(not first_run.is_empty() and controller.is_run_active(), "begin_run creates an active encounter context")
	_expect(not wind.is_active(), "wind timing does not burn while the player is only entering and aiming")
	_expect(first_run == tether_context(tether), "encounter run context is installed in tether authority")
	_expect(bridge.get_run_id() == first_run, "root bridge receives the same encounter run identity")
	_expect(controller.get_selected_route_id().is_empty(), "route remains unselected before physical gate evidence")

	# A valid active link remains a connection even when geometric slack makes tension zero.
	tether.slack_distance = 6.5
	var intent := InputIntent.new(
		InputIntent.Action.TETHER,
		InputIntent.Phase.BEGIN,
		Vector2.ZERO,
		1,
		InputIntent.Source.TOUCH,
		0,
		51,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)
	tether.handle_tether_intent(intent)
	_expect(wind.is_active(), "first successful player tether starts the encounter wind cycle")
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "active encounter allows tether BEGIN against its anchor")
	_expect(companion.get_state() == LittleTimidCompanion.State.ALERTED, "valid player tether makes little timid alert")
	for frame_unstable_index in range(2):
		await physics_frame
	_expect(bridge_motion.get_motion_amplitude_degrees() > bridge_motion.stable_sway_degrees, "unstable passage gives the physical bridge a larger wind-driven motion envelope")
	_expect(not is_equal_approx(bridge_body.rotation.x, bridge_rest_rotation_x), "wind-driven motion changes the AnimatableBody3D collision transform")
	_expect(tether.get_last_snapshot().normalized_tension == 0.0, "test link is active while geometric tension is below the former threshold")
	_expect(bridge.get_state() == RootBridgeController.State.PLAYER_TENSIONED, "bridge consumes a valid active player connection even with zero geometric tension")
	var fake_source := Node.new()
	_expect(not bridge.set_companion_anchor_active(true, first_run, fake_source), "bridge rejects companion facts from unregistered sources")
	fake_source.free()
	_expect(wind.get_phase_id() == &"WEAK", "new encounter starts in weak wind phase")
	for i in range(180):
		await physics_frame
	_expect(companion.get_waypoint_index() == companion.approach_waypoints.size(), "little timid physically traverses the authored approach waypoints")
	_expect(companion.is_on_floor(), "little timid remains grounded across the connected root platforms")
	_expect(companion.is_anchor_fact_active(), "little timid reaches the authored anchor and confirms a settled fixed state")
	_expect(bridge.is_passage_stable(), "player tension + behavior-confirmed companion anchor + safe weak wind opens passage")
	for frame_stable_index in range(2):
		await physics_frame
	_expect(bridge_motion.get_motion_amplitude_degrees() == bridge_motion.stable_sway_degrees, "stable passage damps bridge motion to its low residual sway")
	wind.advance_cycle(0.2)
	_expect(wind.get_phase_id() == &"GUST", "wind cycle advances weak → building → gust")
	_expect(bridge.get_state() == RootBridgeController.State.RECOVERING, "unsafe gust closes stable passage")
	for frame_gust_index in range(2):
		await physics_frame
	_expect(bridge_motion.get_motion_amplitude_degrees() > bridge_motion.stable_sway_degrees, "gust increases physical bridge motion after passage stability is lost")
	_expect(not companion.set_player_tether_active(false, &"stale_run"), "companion rejects player tether facts from stale run")
	wind.advance_cycle(0.2)
	_expect(wind.get_phase_id() == &"WEAK", "wind cycle completes easing and returns to weak")
	_expect(bridge.is_passage_stable(), "safe weak phase restores passage when both contributions remain valid")
	var end_intent := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.END, Vector2.ZERO, 2, InputIntent.Source.TOUCH, 0, 51, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(end_intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "releasing the touch finger does not break the established world connection")
	_expect(bridge.is_passage_stable(), "active tether connection, companion anchor and safe wind keep the passage stable after finger release")
	var toggle_off_intent := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 3, InputIntent.Source.TOUCH, 0, 52, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(toggle_off_intent)
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "a second tap explicitly disconnects the tether")
	_expect(bridge.get_state() == RootBridgeController.State.COMPANION_ANCHORED, "explicit disconnect clears only the player link while the companion remains anchored")
	var restart_intent := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 4, InputIntent.Source.TOUCH, 0, 53, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(restart_intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "new tap can establish a fresh tether connection")
	controller.abort_run(&"test_reset")
	_expect(not companion.is_anchor_fact_active(), "aborting run revokes the companion contribution")
	_expect(not controller.is_run_active(), "abort_run closes encounter run")
	_expect(bridge.get_state() == RootBridgeController.State.UNSTABLE, "aborting run resets bridge rule state")
	for frame_reset_index in range(2):
		await physics_frame
	_expect(bridge_motion.get_motion_amplitude_degrees() == 0.0, "ending the encounter restores the bridge motion envelope")
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "aborting encounter immediately cancels active tether session")
	_expect(tether.get_last_snapshot().active == false, "aborting encounter publishes inactive tether snapshot")

	var second_run := controller.begin_run()
	_expect(companion.get_run_id() == second_run and companion.get_state() == LittleTimidCompanion.State.OBSERVING, "retry resets companion behavior under a fresh run")
	_expect(not second_run.is_empty() and second_run != first_run, "retry creates a fresh non-reused run context")
	tether.handle_tether_intent(intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "fresh run can establish a new tether session")
	var reset_run := controller.get_run_id()
	motor.reset_motion((player as Node3D).global_transform)
	_expect(not controller.is_run_active(), "authoritative Motor reset aborts the active encounter run")
	_expect(controller.get_run_id().is_empty(), "Motor reset clears the encounter run identity")
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "Motor reset cancels the run-owned tether session")
	_expect(not companion.is_anchor_fact_active(), "Motor reset revokes the previous run companion contribution")
	_expect(reset_run != controller.get_run_id(), "reset cannot preserve the invalidated run identity")
	var third_run := controller.begin_run()
	_expect(not third_run.is_empty() and third_run != reset_run, "encounter can restart only under a fresh run after Motor reset")
	controller.finish_run()
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "finishing encounter closes any active tether session")

	host.free()
	print("")
	print("Little Timid encounter runtime tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func tether_context(controller: TetherSessionController) -> StringName:
	return controller._context_id


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
