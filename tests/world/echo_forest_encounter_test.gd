extends SceneTree

var _passed := 0
var _failed := 0
var _real_events: Array[StringName] = []
var _echo_events: Array[StringName] = []
var _quiet_seed_found_events := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/echo_forest_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "echo forest graybox scene loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3.ZERO
	world.add_child(player)
	var expression := ExpressionSystem.new()
	expression.name = "ExpressionSystem"
	world.add_child(expression)
	var camera := CameraController.new()
	camera.name = "CameraController"
	world.add_child(camera)
	var level_flow := LevelFlow.new()
	level_flow.name = "LevelFlow"
	world.add_child(level_flow)
	var encounter := packed.instantiate() as EchoForestEncounter
	encounter.player_path = NodePath("../Player")
	encounter.expression_system_path = NodePath("../ExpressionSystem")
	encounter.camera_controller_path = NodePath("../CameraController")
	encounter.level_flow_path = NodePath("../LevelFlow")
	world.add_child(encounter)
	encounter.real_event_triggered.connect(func(token: StringName): _real_events.append(token))
	encounter.echo_replayed.connect(func(token: StringName): _echo_events.append(token))
	encounter.quiet_echo_seed_found.connect(func(): _quiet_seed_found_events += 1)
	await process_frame

	var real_branch := encounter.get_node("RealEvent/BranchPivot") as Node3D
	var echo_branch := encounter.get_node("EchoEvent/BranchPivot") as Node3D
	var false_leaf := encounter.get_node("WindlessLeaves/FalseLeafPivot") as Node3D
	var real_leaf := encounter.get_node("WindlessLeaves/RealLeafPivot") as Node3D
	var echo_leaf := encounter.get_node("WindlessLeaves/EchoLeafPivot") as Node3D
	var false_leaf_start := false_leaf.rotation.z
	var fixed_viewpoint := encounter.get_node("ObservationPoints/FixedRhythmViewpoint") as Node3D
	var echo_viewpoint := encounter.get_node("ObservationPoints/EchoViewpoint") as Node3D
	var false_leaf_target := encounter.get_node("WindlessLeaves/FalseLeafPivot") as Node3D
	var echo_leaf_target := encounter.get_node("WindlessLeaves/EchoLeafPivot") as Node3D
	var observation_path := encounter.get_node("ObservationPath") as Node3D
	var route_stones := observation_path.get_children()
	_expect(route_stones.size() == 4,
		"four graybox stepping stones connect the two observation positions as a readable walkable route")
	var first_pad := fixed_viewpoint.get_node("Pad") as MeshInstance3D
	var second_pad := echo_viewpoint.get_node("Pad") as MeshInstance3D
	_expect(first_pad.global_position.distance_to((route_stones[0] as Node3D).global_position) < 2.0,
		"the stepping route begins beside the fixed-rhythm observation pad")
	_expect(second_pad.global_position.distance_to((route_stones[3] as Node3D).global_position) < 1.5,
		"the stepping route ends beside the delayed-echo observation pad")
	var ground_marker := encounter.get_node("GroundMarker") as StaticBody3D
	var ground_patch_names := ["West", "East", "North", "South"]
	var ground_patches_match := true
	for patch_name in ground_patch_names:
		var collision_name := "CollisionShape3D" if patch_name == "West" else "%sGroundCollision" % patch_name
		var mesh_name := "MeshInstance3D" if patch_name == "West" else "%sGroundMesh" % patch_name
		var collision := ground_marker.get_node(collision_name) as CollisionShape3D
		var mesh_instance := ground_marker.get_node(mesh_name) as MeshInstance3D
		if not is_instance_valid(collision) or not is_instance_valid(mesh_instance):
			ground_patches_match = false
			continue
		var shape := collision.shape as BoxShape3D
		var mesh := mesh_instance.mesh as BoxMesh
		print("GROUND_PATCH_DEBUG: %s collision=%s/%s mesh=%s/%s" % [patch_name, collision.position, shape.size, mesh_instance.position, mesh.size])
		if shape.size != mesh.size or collision.position != mesh_instance.position:
			ground_patches_match = false
	_expect(ground_patches_match and ground_marker.get_child_count() >= 8,
		"the echo forest's split ground keeps all four visible patches aligned with their collision")
	_expect(absf(ground_marker.position.y + 0.04) < 0.001,
		"the split ground remains flush with the chapter ground plane")
	var fissure_query := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.0, -5.15), Vector3(0.0, -0.2, -5.15))
	var fissure_hit := encounter.get_world_3d().direct_space_state.intersect_ray(fissure_query)
	_expect(fissure_hit.is_empty(),
		"the quiet return route crosses a real uncollided fissure while it remains hidden")
	await create_timer(0.35).timeout
	_expect(absf(false_leaf.rotation.z - false_leaf_start) > 0.03,
		"the abnormal leaves keep repeating a fixed rhythm even without a new event")
	_expect(absf(real_leaf.rotation.z) < 0.02,
		"the real leaf cluster remains still until a genuine laugh pulse")
	player.position = fixed_viewpoint.position
	camera.global_position = player.global_position + Vector3(0, 1.4, 0)
	camera.look_at(Vector3(-40, 1.4, 0), Vector3.UP)
	await create_timer(1.25).timeout
	_expect(not encounter.has_observed_fixed_rhythm(),
		"standing at the first viewpoint without looking at the abnormal leaves does not count as observation")
	camera.look_at(false_leaf_target.global_position, Vector3.UP)
	await create_timer(1.25).timeout
	_expect(encounter.has_observed_fixed_rhythm(),
		"the player must move to and hold the first viewpoint to identify the leaves repeating without an event")
	var token := StringName("laugh:1:1")
	expression.pulse_released.emit(token, &"laugh", 1, "player")
	_expect(_real_events == [token], "a nearby laugh pulse triggers one immediate real event")
	_expect(encounter.is_echo_pending(), "the delayed echo is scheduled separately")
	_expect(not encounter.is_echo_active(), "the echo does not move at the same time as the real event")
	await create_timer(0.25).timeout
	_expect(absf(real_branch.rotation.z) > 0.08, "the real branch visibly responds before the echo")
	_expect(absf(real_leaf.rotation.z) > 0.08, "the real leaf cluster responds immediately to the genuine pulse")
	_expect(absf(echo_branch.rotation.z) < 0.02, "the echo branch remains still during the delay")
	_expect(absf(echo_leaf.rotation.z) < 0.02, "the echo leaf cluster remains still during the delay")
	player.position = echo_viewpoint.position
	camera.global_position = player.global_position + Vector3(0, 1.4, 0)
	camera.look_at(echo_leaf_target.global_position, Vector3.UP)
	await create_timer(encounter.echo_delay + 0.15).timeout
	_expect(_echo_events == [token], "the echo replays the original event token after a stable delay")
	_expect(encounter.is_echo_active(), "the delayed branch animation is active after replay begins")
	_expect(absf(echo_leaf.rotation.z) > 0.08,
		"the delayed leaf echo still replays the earlier pulse while the player has moved to the second observation point")
	_expect(encounter.has_observed_delayed_echo(),
		"the player at the second viewpoint witnesses the delayed echo after first observing the fixed rhythm")
	_expect(encounter.get_investigation_clue_count() == 2,
		"both spatial observations are recorded as a two-clue investigation without an answer UI")

	var synthesis_viewpoint := encounter.get_node("ObservationPoints/SynthesisViewpoint") as Node3D
	var quiet_seed_left := encounter.get_node("QuietSeedPod/LeftShellPivot") as Node3D
	var quiet_seed_right := encounter.get_node("QuietSeedPod/RightShellPivot") as Node3D
	var quiet_seed_inner := encounter.get_node("QuietSeedPod/InnerSeed") as MeshInstance3D
	player.position = Vector3.ZERO
	encounter._ambient_elapsed = 0.0
	expression.pulse_released.emit(&"laugh:insight-away", &"laugh", 10, "player")
	_expect(not encounter.has_found_quiet_echo_seed(),
		"the optional seed does not reveal merely because both clues were collected elsewhere")
	player.position = synthesis_viewpoint.position
	encounter._ambient_elapsed = 0.0
	expression.pulse_released.emit(&"laugh:insight-wrong-beat", &"laugh", 11, "player")
	_expect(not encounter.has_found_quiet_echo_seed(),
		"the optional seed stays closed when the player laughs during the false rhythm active swing")
	encounter._ambient_elapsed = PI / (2.0 * 2.3)
	expression.pulse_released.emit(&"laugh:insight-right-beat", &"laugh", 12, "player")
	_expect(encounter.has_revealed_quiet_echo_seed(),
		"after learning both patterns, the player can reveal the quiet seed by laughing from the synthesis stone during the false rhythm pause")
	_expect(not encounter.has_found_quiet_echo_seed(),
		"revealing the pod is not falsely counted as collecting the seed before the player approaches it")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_SEED),
		"revealing the optional seed records a durable discovery state")
	await create_timer(0.45).timeout
	_expect(quiet_seed_left.rotation.z < -0.2 and quiet_seed_right.rotation.z > 0.2,
		"the optional seed pod visibly opens from its two shell halves")
	_expect(quiet_seed_inner.scale.x > 0.3,
		"the golden seed becomes visibly present after the pod opens")
	player.global_position = quiet_seed_inner.global_position
	encounter._update_quiet_seed_collection()
	await process_frame
	_expect(encounter.has_found_quiet_echo_seed(),
		"the seed is collected only when the player physically approaches the revealed inner seed")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED),
		"physical collection writes the durable collectible milestone")
	_expect(_quiet_seed_found_events == 1,
		"physical collection emits one distinct pickup event for presentation feedback")
	await create_timer(0.7).timeout
	_expect(quiet_seed_inner.scale.length() < 0.01,
		"the collected seed rises and fades from the open shell instead of remaining as a misleading collectible")
	encounter._quiet_seed_open_amount = 0.0
	encounter._quiet_seed_target_open = 0.0
	quiet_seed_left.rotation.z = 0.0
	quiet_seed_right.rotation.z = 0.0
	quiet_seed_inner.scale = Vector3.ONE * 0.04
	encounter._restore_quiet_seed_state()
	_expect(encounter.has_revealed_quiet_echo_seed() and encounter.has_found_quiet_echo_seed(),
		"the opened pod and collected state are reconstructed from saved milestones when the encounter restores")
	_expect(quiet_seed_left.rotation.z < -0.8 and quiet_seed_inner.scale.length() < 0.01,
		"the restore path keeps the pod open but does not respawn an already collected seed")

	_expect(encounter.has_wrong_hollow_memory(),
		"the wrong hollow remembers the direction of the first real event")
	var first_remembered_yaw := encounter.get_remembered_hollow_yaw()
	var hollow_viewpoint := encounter.get_node("ObservationPoints/HollowViewpoint") as Node3D
	var hollow_approach_end := encounter.get_node("HollowApproachPath/Stone05") as Node3D
	_expect(hollow_viewpoint.position.x > 1.2,
		"the hollow's opposite-side observation point remains on the accessible east bank before the optional bridge is found")
	_expect(hollow_approach_end.global_position.distance_to(hollow_viewpoint.global_position) < 1.5,
		"the visible hollow approach still leads to its reachable observation point")
	var hollow_pivot := encounter.get_node("WrongHollow/HollowPivot") as Node3D
	var root_gate_pivot := encounter.get_node("RootGate/GatePivot") as Node3D
	var root_gate_collision := encounter.get_node("RootGate/GatePivot/GateBody/CollisionShape3D") as CollisionShape3D
	var root_gate := encounter.get_node("RootGate") as Node3D
	_expect(root_gate.position.z > 6.0,
		"the root gate guards the far-side exit while leaving the southern forest entrance open")
	player.position = hollow_viewpoint.position
	var second_source_direction: Vector3 = player.global_position - hollow_pivot.global_position
	second_source_direction.y = 0.0
	var second_source_yaw := atan2(second_source_direction.x, second_source_direction.z)
	camera.global_position = player.global_position + Vector3(0, 1.4, 0)
	camera.look_at(Vector3(40, 1.4, 0), Vector3.UP)
	expression.pulse_released.emit(&"laugh:2:2", &"laugh", 2, "player")
	await create_timer(encounter.echo_delay + encounter.response_duration + 0.15).timeout
	_expect(absf(wrapf(encounter.get_wrong_hollow_yaw() - first_remembered_yaw, -PI, PI)) < 0.08,
		"after a laugh from the opposite side, the hollow still repeats its first remembered direction")
	_expect(absf(wrapf(encounter.get_wrong_hollow_yaw() - second_source_yaw, -PI, PI)) > 1.0,
		"the hollow response visibly disagrees with the player's new event position")
	_expect(not encounter.has_exposed_wrong_hollow() and not encounter.is_root_gate_open(),
		"the stale response does not open the route when the player refuses to observe it")
	camera.look_at(hollow_pivot.global_position, Vector3.UP)
	expression.pulse_released.emit(&"laugh:3:3", &"laugh", 3, "player")
	await create_timer(encounter.echo_delay + encounter.hollow_observation_hold_time + encounter.gate_open_duration + 0.2).timeout
	_expect(encounter.has_exposed_wrong_hollow(),
		"the player exposes the hollow only by watching its stale response from the marked opposite-side viewpoint")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO),
		"observing the stale hollow response records a durable chapter milestone for later character reactions")
	_expect(encounter.is_root_gate_open(),
		"the root gate opens after the player observes the hollow repeating the old direction")
	_expect(root_gate_collision.disabled,
		"opening the route disables the physical gate collision so the passage is genuinely traversable")
	_expect(absf(root_gate_pivot.rotation.y) > 1.4,
		"the root gate visibly swings aside instead of merely changing an invisible flag")
	var accepted_before := encounter.get_accepted_event_count()
	player.position = Vector3(40, 0, 0)
	expression.pulse_released.emit(&"laugh:4:4", &"laugh", 4, "player")
	_expect(encounter.get_accepted_event_count() == accepted_before,
		"laugh pulses outside the local experiment radius do not trigger the encounter")
	expression.pulse_released.emit(&"skeptic:5:5", &"skeptic", 5, "player")
	_expect(encounter.get_accepted_event_count() == accepted_before,
		"unsupported expressions do not trigger a laugh echo")
	# A lesson learned in the village changes a distant forest response.
	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	_expect(encounter.has_learned_non_mimic_echo(),
		"the echo forest receives the village's shared-correction milestone immediately")
	player.position = echo_viewpoint.position
	camera.global_position = player.global_position + Vector3(0, 1.4, 0)
	camera.look_at((encounter.get_node("EchoEvent/BranchPivot") as Node3D).global_position, Vector3.UP)
	expression.pulse_released.emit(&"laugh:learned-echo", &"laugh", 6, "player")
	await create_timer(encounter.echo_delay + 0.52).timeout
	_expect(encounter.is_echo_active(),
		"the forest still produces a delayed response after the shared lesson is learned")
	_expect((encounter.get_node("EchoEvent/BranchPivot") as Node3D).rotation.z > 0.02,
		"after the village lesson, the distant branch opens in a new direction instead of copying the old downward motion")
	_expect(encounter.has_observed_reciprocal_echo(),
		"the player must look at the changed echo during its movement to record the reciprocal response")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO),
		"observing the changed echo writes a persistent chapter milestone for a later encounter")
	var restored_snapshot := level_flow.get_progress_snapshot()
	encounter._on_progress_restored(restored_snapshot)
	_expect(encounter.has_learned_non_mimic_echo(),
		"the changed forest response is restored from durable chapter progress")

	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	_expect(encounter.has_learned_canopy_pause_signal(),
		"the forest receives the far-canopy pause lesson immediately")
	player.position = hollow_viewpoint.position
	camera.global_position = player.global_position + Vector3(0, 1.4, 0)
	camera.look_at(hollow_pivot.global_position, Vector3.UP)
	encounter._hollow_contradiction_observed = false
	encounter._hollow_contradiction_pending = true
	encounter._hollow_response_active = true
	encounter._hollow_observation_hold = 0.0
	encounter._root_gate_opening = false
	encounter._gate_open_time = 0.0
	root_gate_pivot.rotation.y = 0.0
	root_gate_collision.set_deferred("disabled", false)
	encounter._ambient_elapsed = 0.0
	encounter._update_observation(encounter.hollow_observation_hold_time + 0.1)
	_expect(not encounter.has_exposed_wrong_hollow() and not encounter.is_root_gate_open(),
		"after learning the canopy signal, watching the stale hollow during the active leaf swing is insufficient")
	encounter._ambient_elapsed = PI / (2.0 * 2.3)
	encounter._update_observation(encounter.hollow_observation_hold_time + 0.1)
	_expect(encounter.has_exposed_wrong_hollow() and encounter.is_root_gate_open(),
		"the canopy lesson makes the player wait for the forest's own pause before exposing the stale hollow")
	var restored_with_canopy_lesson := level_flow.get_progress_snapshot()
	encounter._on_progress_restored(restored_with_canopy_lesson)
	_expect(encounter.has_learned_canopy_pause_signal(),
		"the canopy pause lesson remains active after progress restoration")
	world.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Echo forest encounter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
