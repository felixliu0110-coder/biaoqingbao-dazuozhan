extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(host_scene), "player runtime lab loads for physical route test")
	if not is_instance_valid(host_scene):
		quit(1)
		return
	var host := host_scene.instantiate()
	root.add_child(host)
	await process_frame
	await physics_frame

	# Remove the lab floor so the encounter's authored platform is the only possible support.
	host.get_node("World/Floor").queue_free()
	host.get_node("World/TetherAnchor").queue_free()
	await process_frame

	var encounter_scene := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	var encounter := encounter_scene.instantiate()
	host.add_child(encounter)
	await process_frame
	var player := host.get_node("Player") as CharacterBody3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	var resolver := host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := host.get_node("TetherSessionController") as TetherSessionController
	var controller := encounter.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var direct_platform := encounter.get_node("Geometry/DirectApproach") as StaticBody3D

	player.global_position = Vector3(0.0, 0.6, -4.6)
	player.force_update_transform()
	for index in range(12):
		await physics_frame
	var grounded_snapshot := motor.get_snapshot()
	print("Physical route floor collider actual=%d expected=%d position=%s" % [grounded_snapshot.floor_collider_id, direct_platform.get_instance_id(), player.global_position])
	_expect(grounded_snapshot.grounded, "player physically settles on the encounter's direct approach")
	_expect(grounded_snapshot.floor_collider_id == direct_platform.get_instance_id(), "Motor reports DirectApproach as the actual initial support")

	_expect(controller.bind_runtime(tether, resolver, player, motor), "encounter binds the real player Motor for physical route sampling")
	var rejected_challenges: Array[Dictionary] = []
	var completed_challenges: Array[Dictionary] = []
	controller.challenge_completion_rejected.connect(func(route_id: StringName, rejected_run_id: StringName, reason: StringName): rejected_challenges.append({"route": route_id, "run": rejected_run_id, "reason": reason}))
	controller.challenge_completed.connect(func(route_id: StringName, completed_run_id: StringName, contributions: Array[StringName]): completed_challenges.append({"route": route_id, "run": completed_run_id, "contributions": contributions}))
	var run_id := controller.begin_run()
	_expect(not run_id.is_empty(), "physical route run begins")
	var wind := encounter.get_node("Mechanisms/WindCycle") as WindCycleController
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var near_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	wind.set_process(false)
	companion.approach_speed = 5.0
	near_anchor.set_tether_enabled(false)
	tether.target_acquisition_range = 12.0
	tether.max_tether_distance = 14.0
	tether.slack_distance = 0.0
	var tether_rejections: Array[StringName] = []
	tether.session_rejected.connect(func(reason: StringName, _sequence: int): tether_rejections.append(reason))
	var tether_begin := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 1, InputIntent.Source.TOUCH, 0, 71, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(tether_begin)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "real TETHER input establishes the physical route contribution; rejected=%s" % [tether_rejections])
	var companion_anchored := false
	for index in range(240):
		await physics_frame
		if companion.is_anchor_fact_active():
			companion_anchored = true
			break
	_expect(companion_anchored and bridge_stable(controller), "little timid physically establishes the same-run fixed contribution before bridge traversal")
	for index in range(4):
		await physics_frame
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(30):
		await physics_frame
		if controller.get_selected_route_id() == &"direct_bridge":
			break
	_expect(controller.get_selected_route_id() == &"direct_bridge", "real CharacterMotor movement crosses direct_entry and selects direct_bridge")
	_expect(motor.get_snapshot().floor_collider_id == direct_platform.get_instance_id(), "route selection remains supported by the authored direct platform")

	# Reach the authored edge, jump the physical gap, and land on BridgeDeck.
	for index in range(40):
		await physics_frame
		if player.global_position.z <= -7.3:
			break
	_expect(player.global_position.z <= -7.3 and motor.get_snapshot().grounded, "player reaches the direct platform's bridge approach while grounded")
	_expect(motor.request_jump(901), "Motor accepts the physical bridge-gap jump request")
	var bridge_platform := encounter.get_node("Geometry/BridgeDeck") as AnimatableBody3D
	var landed_on_bridge := false
	for index in range(90):
		await physics_frame
		var snapshot := motor.get_snapshot()
		if snapshot.grounded and snapshot.floor_collider_id == bridge_platform.get_instance_id():
			landed_on_bridge = true
			break
	_expect(landed_on_bridge, "real CharacterMotor jumps the gap and lands on the authored BridgeDeck collider")
	if landed_on_bridge:
		for index in range(100):
			await physics_frame
			if player.global_position.z <= -13.2:
				break
		_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "real physical bridge crossing consumes bridge_commit while same-run contributions keep passage stable")
		var east_platform := encounter.get_node("Geometry/EastLanding") as StaticBody3D
		var landed_on_east := false
		for index in range(100):
			await physics_frame
			var snapshot := motor.get_snapshot()
			if snapshot.grounded and snapshot.floor_collider_id == east_platform.get_instance_id():
				landed_on_east = true
				break
		_expect(landed_on_east, "player physically transfers from the moving BridgeDeck onto EastLanding")
		motor.stop_horizontal_motion()
		for index in range(4):
			await physics_frame
		_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "EastLanding contact stabilizes before the final route gate")
		motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
		for index in range(100):
			await physics_frame
			if controller.get_completed_route_id() == &"direct_bridge":
				break
		motor.stop_horizontal_motion()
		_expect(controller.get_completed_route_id() == &"direct_bridge", "real physical direct route completes after the EastLanding-supported exit gate")
		_expect(completed_challenges.size() == 1 and completed_challenges[0]["route"] == &"direct_bridge" and completed_challenges[0]["contributions"].has(&"little_timid_fixed_anchor"), "physical challenge completion records the verified same-run companion contribution")
		_expect(rejected_challenges.is_empty(), "valid moving-bridge traversal is not rejected")
	motor.stop_horizontal_motion()
	controller.abort_run(&"physical_route_test_cleanup")

	# Repeat the route from ObservationSlope using only real Motor displacement.
	motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(-5.8, 1.65, -3.0)))
	for index in range(12):
		await physics_frame
	var observation_platform := encounter.get_node("Geometry/ObservationSlope") as StaticBody3D
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == observation_platform.get_instance_id(), "player physically settles on ObservationSlope before observation route")
	var observation_run := controller.begin_run()
	_expect(not observation_run.is_empty(), "physical observation route run begins")
	var observation_tether_rejections: Array[StringName] = []
	var observation_rejection_callable := func(reason: StringName, _sequence: int): observation_tether_rejections.append(reason)
	tether.session_rejected.connect(observation_rejection_callable)
	var observation_camera := host.get_node("Player/CameraRig/CameraController") as CameraController
	var far_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	near_anchor.set_tether_enabled(true)
	var near_anchor_offset: Vector3 = near_anchor.global_position - player.global_position
	near_anchor_offset.y = 0.0
	var desired_camera_yaw := atan2(-near_anchor_offset.x, -near_anchor_offset.z)
	var look_delta_x := -desired_camera_yaw / deg_to_rad(observation_camera.look_sensitivity_degrees)
	observation_camera.add_look_delta(Vector2(look_delta_x, 0.0), 73)
	await process_frame
	await process_frame
	var observation_origin := player.global_position + Vector3.UP * tether.eye_height
	var observation_probe := resolver.resolve_target(observation_origin, observation_camera.get_aim_forward(), tether.target_acquisition_range, tether.target_max_angle_degrees, player)
	var probe_handle: TetherTargetHandle = observation_probe.get("handle")
	print("Observation tether probe origin=%s aim=%s near_anchor=%s selected=%s probe=%s" % [observation_origin, observation_camera.get_aim_forward(), near_anchor.global_position, probe_handle.stable_target_id if is_instance_valid(probe_handle) else &"none", observation_probe])
	var observation_tether_begin := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 1, InputIntent.Source.TOUCH, 0, 72, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(observation_tether_begin)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE and tether.get_last_snapshot().target_id == &"little_timid_near_vine", "real LOOK + TETHER input starts the observation run through the visible near vine; rejected=%s" % [observation_tether_rejections])
	var observation_companion_anchored := false
	for index in range(240):
		await physics_frame
		if companion.is_anchor_fact_active():
			observation_companion_anchored = true
			break
	_expect(observation_companion_anchored and bridge_stable(controller), "little timid establishes a fresh same-run fixed contribution for observation route")
	motor.set_move_direction(Vector3.RIGHT)
	for index in range(50):
		await physics_frame
		if controller.get_selected_route_id() == &"observation_detour":
			break
	motor.stop_horizontal_motion()
	_expect(controller.get_selected_route_id() == &"observation_detour", "real CharacterMotor movement crosses observation_entry on ObservationSlope")

	# Brake the lateral entry motion before progressing down the narrow connected platforms.
	motor.set_move_direction(Vector3.LEFT)
	for index in range(14):
		await physics_frame
	motor.stop_horizontal_motion()
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(45):
		await physics_frame
		if controller._route_sequence.get_next_gate_id() == &"root_branch_pass":
			break
	motor.stop_horizontal_motion()
	_expect(controller._route_sequence.get_next_gate_id() == &"root_branch_pass" and motor.get_snapshot().floor_collider_id == observation_platform.get_instance_id(), "real movement crosses observation_stand while ObservationSlope supports the player")

	var root_branch := encounter.get_node("Geometry/LowRootBranch") as StaticBody3D
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(45):
		await physics_frame
		if controller._route_sequence.get_next_gate_id() == &"anchor_side_arrival":
			break
	motor.stop_horizontal_motion()
	_expect(controller._route_sequence.get_next_gate_id() == &"anchor_side_arrival" and motor.get_snapshot().floor_collider_id == root_branch.get_instance_id(), "real movement crosses root_branch_pass while LowRootBranch supports the player")

	var anchor_platform := encounter.get_node("Geometry/AnchorSidePlatform") as StaticBody3D
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(45):
		await physics_frame
		if controller._route_sequence.get_next_gate_id() == &"bridge_commit":
			break
	motor.stop_horizontal_motion()
	_expect(controller._route_sequence.get_next_gate_id() == &"bridge_commit" and motor.get_snapshot().floor_collider_id == anchor_platform.get_instance_id(), "real movement crosses anchor_side_arrival on its authored platform")

	# The side platform and bridge overlap in Z but not X: jump sideways to BridgeDeck.
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(12):
		await physics_frame
	motor.set_move_direction(Vector3.RIGHT)
	_expect(motor.request_jump(902), "Motor accepts the physical observation-to-bridge jump")
	var observation_bridge := encounter.get_node("Geometry/BridgeDeck") as StaticBody3D
	var observation_landed_bridge := false
	for index in range(90):
		await physics_frame
		var snapshot := motor.get_snapshot()
		if snapshot.grounded and snapshot.floor_collider_id == observation_bridge.get_instance_id():
			observation_landed_bridge = true
			break
	motor.stop_horizontal_motion()
	_expect(observation_landed_bridge, "real CharacterMotor jumps from AnchorSidePlatform and lands on BridgeDeck")
	if observation_landed_bridge:
		# The near vine gets Little Timid to the fixed anchor. Once fixed, hand
		# the live player tension to the far vine so it remains in range across
		# the full bridge and exit; the companion's fixed fact is run-scoped.
		var far_offset_from_bridge: Vector3 = far_anchor.global_position - player.global_position
		far_offset_from_bridge.y = 0.0
		if far_offset_from_bridge.length() < 3.0:
			motor.set_move_direction(Vector3.RIGHT)
			for index in range(12):
				await physics_frame
			motor.stop_horizontal_motion()
			for index in range(3):
				await physics_frame
		far_offset_from_bridge = far_anchor.global_position - player.global_position
		far_offset_from_bridge.y = 0.0
		var far_yaw := atan2(-far_offset_from_bridge.x, -far_offset_from_bridge.z)
		var yaw_delta := wrapf(far_yaw - observation_camera.global_rotation.y, -PI, PI)
		observation_camera.add_look_delta(Vector2(-yaw_delta / deg_to_rad(observation_camera.look_sensitivity_degrees), 0.0), 74)
		await process_frame
		await process_frame
		var far_probe_origin := player.global_position + Vector3.UP * tether.eye_height
		var far_probe := resolver.resolve_target(far_probe_origin, observation_camera.get_aim_forward(), tether.target_acquisition_range, tether.target_max_angle_degrees, player)
		var far_probe_handle: TetherTargetHandle = far_probe.get("handle")
		print("Bridge retarget probe position=%s aim=%s far_anchor=%s selected=%s result=%s" % [player.global_position, observation_camera.get_aim_forward(), far_anchor.global_position, far_probe_handle.stable_target_id if is_instance_valid(far_probe_handle) else &"none", far_probe])
		var observation_tether_end := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.END, Vector2.ZERO, 1, InputIntent.Source.TOUCH, 0, 75, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
		tether.handle_tether_intent(observation_tether_end)
		_expect(tether.get_state() == TetherSessionController.State.IDLE, "near-vine tether session ends before selecting the far vine")
		var far_tether_begin := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 1, InputIntent.Source.TOUCH, 0, 76, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
		tether.handle_tether_intent(far_tether_begin)
		print("Bridge retarget session state=%d target=%s tension=%s rejected=%s camera_yaw=%s desired_yaw=%s" % [tether.get_state(), tether.get_last_snapshot().target_id, tether.get_last_snapshot().normalized_tension, observation_tether_rejections, observation_camera.global_rotation.y, far_yaw])
		_expect(tether.get_state() == TetherSessionController.State.ACTIVE and tether.get_last_snapshot().target_id == &"little_timid_far_vine", "player retargets the far vine from BridgeDeck after Little Timid is fixed")
		for index in range(2):
			await physics_frame
		_expect(bridge_stable(controller) and companion.is_anchor_fact_active(), "far-vine tension and the same-run companion anchor jointly restabilize the bridge")
		motor.set_move_direction(Vector3(0.0, 0.0, 1.0))
		for index in range(10):
			await physics_frame
		motor.stop_horizontal_motion()
		motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
		for index in range(100):
			await physics_frame
			if player.global_position.z <= -13.2:
				break
		_expect(controller._route_sequence.get_next_gate_id() == &"east_exit", "physical observation bridge crossing consumes bridge_commit while same-run contributions keep passage stable")
		var observation_east := encounter.get_node("Geometry/EastLanding") as StaticBody3D
		var observation_landed_east := false
		for index in range(100):
			await physics_frame
			var snapshot := motor.get_snapshot()
			if snapshot.grounded and snapshot.floor_collider_id == observation_east.get_instance_id():
				observation_landed_east = true
				break
		_expect(observation_landed_east, "observation route physically transfers from BridgeDeck onto EastLanding")
		motor.stop_horizontal_motion()
		for index in range(4):
			await physics_frame
		# The gap transfer can carry the player past the exit plane before EastLanding
		# contact is confirmed. Reposition by real grounded movement, never teleport.
		if player.global_position.z <= -22.5:
			motor.set_move_direction(Vector3(0.0, 0.0, 1.0))
			for index in range(60):
				await physics_frame
				var snapshot := motor.get_snapshot()
				if player.global_position.z > -21.5 and snapshot.grounded and snapshot.floor_collider_id == observation_east.get_instance_id():
					break
			motor.stop_horizontal_motion()
			for index in range(4):
				await physics_frame
		_expect(player.global_position.z > -22.5 and motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == observation_east.get_instance_id(), "player is stably grounded on the entry side of EastExit before crossing")
		motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
		for index in range(100):
			await physics_frame
			if controller.get_completed_route_id() == &"observation_detour":
				break
		motor.stop_horizontal_motion()
		var east_exit_gate := encounter.get_node("RouteEvidence/Gates/EastExit") as DirectedRouteGate
		print("Observation exit diagnostic position=%s local=%s floor=%d expected_floor=%d grounded=%s next=%s completed=%s tick=%d" % [player.global_position, east_exit_gate.to_local(player.global_position), motor.get_snapshot().floor_collider_id, observation_east.get_instance_id(), motor.get_snapshot().grounded, controller._route_sequence.get_next_gate_id(), controller.get_completed_route_id(), motor.get_snapshot().physics_tick])
		_expect(controller.get_completed_route_id() == &"observation_detour", "real physical observation route completes after the EastLanding-supported exit gate")
		_expect(completed_challenges.size() == 2 and completed_challenges[1]["route"] == &"observation_detour" and completed_challenges[1]["run"] == observation_run and completed_challenges[1]["contributions"].has(&"little_timid_fixed_anchor"), "observation completion records its own same-run companion contribution")
		_expect(rejected_challenges.is_empty(), "valid observation bridge traversal is not rejected")
		_expect(controller.is_run_active(), "observation encounter remains active after successful route completion")
	motor.stop_horizontal_motion()
	controller.abort_run(&"physical_observation_test_cleanup")

	host.free()
	print("")
	print("Encounter route physical tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func bridge_stable(controller: LittleTimidEncounterController) -> bool:
	var bridge := controller.get_parent().get_parent().get_node("Mechanisms/RootBridge") as RootBridgeController
	return is_instance_valid(bridge) and bridge.is_passage_stable()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
