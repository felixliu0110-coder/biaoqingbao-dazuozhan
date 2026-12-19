extends SceneTree

var _passed: int = 0
var _failed: int = 0

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(packed), "root gorge scene loads with companion behavior")
	if not is_instance_valid(packed):
		quit(1)
		return
	var encounter := packed.instantiate()
	root.add_child(encounter)
	await process_frame
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(companion), "little timid companion instance exists")
	_expect(companion is CharacterBody3D, "little timid is driven by CharacterBody3D physics")
	_expect(companion.get_node_or_null("CollisionShape3D") is CollisionShape3D, "little timid has a physical capsule collider")
	var left_hand := companion.get_node("VisualRoot/LeftArm/Hand") as Node3D
	var right_hand := companion.get_node("VisualRoot/RightArm/Hand") as Node3D
	var left_arm := companion.get_node("VisualRoot/LeftArm") as Node3D
	var right_arm := companion.get_node("VisualRoot/RightArm") as Node3D
	_expect(is_instance_valid(left_hand) and is_instance_valid(right_hand),
		"Little Timid has two independently attached hand assemblies")
	for hand in [left_hand, right_hand]:
		var digits := (hand as Node3D).get_children().filter(
			func(child: Node) -> bool: return child is MeshInstance3D and child.name != "Palm"
		)
		_expect(digits.size() == 5, "each Little Timid hand has four fingers and an opposing thumb")
	for i in range(3):
		await physics_frame
	_expect(companion.is_on_floor(), "little timid starts grounded on the observation platform")
	companion.approach_speed = 5.0
	var run_id := StringName("companion_behavior_test:1")
	_expect(companion.begin_run(run_id), "companion accepts a non-empty run")
	_expect(companion.get_state() == LittleTimidCompanion.State.OBSERVING, "new run begins in observing state")
	_expect(not companion.set_player_tether_active(true, &"stale_run"), "companion rejects stale run tether input")
	_expect(not companion.set_tether_tension(0.8, &"stale_run"), "companion rejects stale run load feedback")
	_expect(not companion.set_tether_tension(INF, run_id), "companion rejects non-finite tether load")
	_expect(not companion.is_anchor_fact_active(), "stale tether cannot create anchor fact")
	companion.set_wind_state(&"GUST", 0.9, run_id)
	companion.set_player_tether_active(true, run_id)
	companion.advance_behavior(0.1)
	_expect(companion.get_state() == LittleTimidCompanion.State.SIGNALING,
		"Little Timid enters a distinct signaling state before moving")
	await process_frame
	_expect(companion.get_social_state() == LittleTimidCompanion.SocialState.INACTIVE,
		"the isolated TETHER fixture does not activate the separate social encounter state")
	companion._update_visual_pose(0.1)
	_expect(absf(left_arm.rotation.z) > 0.18 and absf(right_arm.rotation.z) > 0.18,
		"Little Timid opens both arms to signal willingness before moving")
	companion.advance_behavior(0.1)
	_expect(companion.get_state() == LittleTimidCompanion.State.APPROACHING_ANCHOR, "little timid begins helping even during a gust instead of waiting for a timer")
	companion._update_approach_velocity()
	var gust_speed := Vector2(companion.velocity.x, companion.velocity.z).length()
	companion.set_wind_state(&"WEAK", 0.12, run_id)
	companion._update_approach_velocity()
	var calm_speed := Vector2(companion.velocity.x, companion.velocity.z).length()
	_expect(gust_speed < calm_speed, "strong wind slows the companion's approach without freezing its agency")
	for i in range(180):
		await physics_frame
		if companion.is_anchor_fact_active():
			break
	_expect(companion.get_waypoint_index() == companion.approach_waypoints.size(), "physics movement traverses both authored approach waypoints")
	_expect(companion.is_on_floor(), "companion remains grounded while traversing the connected root path")
	_expect(companion.is_anchor_fact_active(), "safe tethered behavior physically reaches and settles at fixed anchor")
	_expect(companion.get_state() == LittleTimidCompanion.State.FIXED_ANCHOR_ACTIVE, "fixed contribution has an explicit active state")
	await process_frame
	_expect(companion.get_anchor_ready_signal_strength() > 0.0,
		"Little Timid gives a visible two-beat arm signal after the anchor fact becomes active")
	# Advance the visual clock explicitly: headless process_frame cadence is
	# runner-dependent and must not decide whether this timed gesture has ended.
	for i in range(70):
		companion._update_visual_pose(0.02)
	_expect(is_zero_approx(companion.get_anchor_ready_signal_strength()),
		"the two-beat ready gesture resolves back to the holding pose")
	_expect(companion.is_anchor_fact_active(),
		"the visual ready gesture does not alter the fixed anchor fact")
	_expect(not companion.acknowledge_observation_route(&"stale_run", companion.global_position + Vector3(2.0, 0.0, 0.0)),
		"Little Timid rejects observation-route acknowledgement from a stale run")
	_expect(companion.acknowledge_observation_route(run_id, companion.global_position + Vector3(-2.0, 0.0, 0.0)),
		"Little Timid notices the player's confirmed choice of the observation route")
	_expect(not companion.acknowledge_observation_route(run_id, companion.global_position + Vector3(2.0, 0.0, 0.0)),
		"observation-route acknowledgement is one-shot and cannot be redirected by duplicate events")
	for i in range(5):
		companion._update_visual_pose(0.1)
	_expect(companion.get_observation_ack_strength() > 0.0,
		"Little Timid gives a brief attentive gesture after the player chooses the observation route")
	_expect(not companion.acknowledge_player_crossing(&"stale_run", companion.global_position + Vector3(2.0, 0.0, 0.0)),
		"Little Timid rejects a crossing acknowledgement from a stale run")
	_expect(companion.acknowledge_player_crossing(run_id, companion.global_position + Vector3(2.0, 0.0, 0.0)),
		"Little Timid acknowledges the player's physically confirmed bridge crossing")
	_expect(companion.acknowledge_player_crossing(run_id, companion.global_position + Vector3(-2.0, 0.0, 0.0)),
		"repeated crossing acknowledgement remains idempotent and keeps the first player direction")
	for i in range(6):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(companion.get_crossing_ack_strength() > 0.0,
		"Little Timid gives a brief shy relief gesture after the player crosses")
	_expect(absf(companion._visual_root.rotation.y) > 0.08,
		"Little Timid turns toward the actual player position before giving its shy relief wave")
	for i in range(12):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(is_zero_approx(companion.get_crossing_ack_strength()),
		"Little Timid's crossing acknowledgement resolves back to its support pose")
	_expect(companion.is_anchor_fact_active(),
		"acknowledging the player's crossing never releases the companion's anchor")
	_expect(companion.set_wind_state(&"GUST", 1.0, run_id), "companion accepts the current-run gust state")
	_expect(companion.get_wind_warning_strength() == 0.0, "wind warning begins as a timed visual response rather than an immediate state mutation")
	companion._update_visual_pose(0.12)
	var first_wind_warning := companion.get_wind_warning_strength()
	_expect(first_wind_warning > 0.0, "Little Timid gives a brief physical warning as wind pressure rises into a gust")
	var visual_root := companion.get_node("VisualRoot") as Node3D
	var anchor_direction := companion.to_local(companion._anchor_target.global_position)
	anchor_direction.y = 0.0
	var anchor_yaw := atan2(anchor_direction.x, anchor_direction.z)
	companion._update_visual_pose(0.18)
	var warning_facing := Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
	var anchor_facing := Vector3(sin(anchor_yaw), 0.0, cos(anchor_yaw))
	_expect(warning_facing.dot(anchor_facing) > 0.5,
		"Little Timid turns toward the actual far anchor during a gust warning instead of giving an undirected alarm")
	_expect(companion.set_wind_state(&"GUST", 0.95, run_id), "companion accepts a continuing gust update")
	for i in range(12):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(is_zero_approx(companion.get_wind_warning_strength()), "wind warning settles instead of looping throughout a sustained gust")
	_expect(companion.is_anchor_fact_active(), "the warning gesture leaves the actual anchor contribution untouched")
	_expect(companion.set_wind_state(&"WEAK", 0.12, run_id), "companion accepts the wind easing before another gust")
	companion._update_visual_pose(0.1)
	_expect(companion.set_wind_state(&"GUST", 1.0, run_id), "companion accepts a later gust transition")
	_expect(companion.get_wind_warning_strength() == 0.0, "a new gust starts a fresh warning pulse")
	for i in range(12):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(absf(visual_root.rotation.x) > 0.045,
		"Little Timid visibly braces its body under strong wind while holding the anchor")
	_expect(companion.set_wind_state(&"WEAK", 0.12, run_id), "companion accepts the easing weak-wind state")
	for i in range(18):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(absf(visual_root.rotation.x) < 0.045,
		"Little Timid releases the wind brace as the gust eases")
	_expect(companion.is_anchor_fact_active(),
		"wind-reactive body posing never changes the physical anchor fact")
	_expect(companion.set_player_tether_active(true, run_id), "current-run tether can resume for load feedback")
	_expect(companion.set_tether_tension(1.0, run_id), "companion accepts normalized tether load from the active run")
	for i in range(12):
		companion._update_visual_pose(0.1)
		await process_frame
	var high_load_left_arm_z := absf(left_arm.rotation.z)
	_expect(high_load_left_arm_z > 0.72,
		"Little Timid visibly deepens its support-arm brace when the live tether is heavily loaded")
	_expect(companion.set_tether_tension(0.0, run_id), "companion accepts a released tether load")
	for i in range(18):
		companion._update_visual_pose(0.1)
		await process_frame
	_expect(absf(left_arm.rotation.z) < high_load_left_arm_z,
		"Little Timid relaxes the extra arm brace when tether load falls")
	_expect(companion.is_anchor_fact_active(), "tether-load posing does not alter the physical anchor fact")
	_expect(companion.set_player_tether_active(false, run_id), "player may release tether after companion has fixed the anchor")
	_expect(companion.is_anchor_fact_active(), "completed companion contribution persists independently of player tether")
	companion.set_wind_state(&"GUST", 0.95, run_id)
	_expect(companion.is_anchor_fact_active(), "wind changes do not falsify the companion's physical holding fact")
	companion.end_run(run_id)
	_expect(not companion.is_anchor_fact_active(), "run end revokes temporary companion contribution")
	_expect(not companion.set_player_tether_active(true, run_id), "ended run rejects late tether input")
	_expect(is_zero_approx(companion.get_wind_warning_strength()), "ending a run clears any wind warning state")
	encounter.queue_free()
	await process_frame

	var runtime_host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	var runtime_host := runtime_host_scene.instantiate()
	root.add_child(runtime_host)
	await process_frame
	runtime_host.get_node("World/TetherAnchor").queue_free()
	await process_frame
	var resolver := runtime_host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := runtime_host.get_node("TetherSessionController") as TetherSessionController
	var player := runtime_host.get_node("Player") as Node3D
	var motor := runtime_host.get_node("Player/CharacterMotor") as CharacterMotor
	var encounter2 := packed.instantiate()
	root.add_child(encounter2)
	await process_frame
	await physics_frame
	var controller2 := encounter2.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var companion2 := encounter2.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var bridge2 := encounter2.get_node("Mechanisms/RootBridge") as RootBridgeController
	_expect(controller2.bind_runtime(tether, resolver, player, motor), "encounter controller binds parent-owned runtime services")
	companion2.approach_speed = 5.0
	var integrated_run := controller2.begin_run()
	_expect(controller2._route_sequence.consume_gate(&"observation_entry", integrated_run), "route-sequence event can select the observation detour in the integration harness")
	_expect(companion2.get_observation_ack_strength() == 0.0, "observation response begins on its visual clock rather than mutating route evidence")
	companion2._update_visual_pose(0.2)
	_expect(companion2.get_observation_ack_strength() > 0.0, "encounter relays confirmed observation-route selection to Little Timid")
	_expect(controller2._route_sequence.consume_gate(&"observation_stand", integrated_run), "player's physically confirmed observation stand advances the chosen route")
	_expect(companion2.get_observation_clue_strength() == 0.0, "route clue waits for the companion's own visual response clock")
	companion2._update_visual_pose(0.25)
	_expect(companion2.get_observation_clue_strength() > 0.0, "Little Timid points attention toward the next low-root feature only after the observation stand is reached")
	_expect(not companion2.acknowledge_observation_stand(integrated_run, player.global_position, player.global_position + Vector3(2.0, 0.0, 0.0)), "Little Timid cannot be redirected by a duplicate observation-stand cue")
	var validated_snapshot := TetherSnapshot.new(
		&"companion_behavior_test_session",
		integrated_run,
		&"little_timid_near_vine",
		true,
		1000,
		player.global_position,
		Vector3(0.0, 1.35, -4.0),
		4.0,
		0.5,
		Vector3(0.0, 0.0, -1.0),
		&"valid"
	)
	tether.tether_snapshot_updated.emit(validated_snapshot)
	_expect(companion2.get_state() == LittleTimidCompanion.State.ALERTED, "encounter forwards a validated current-run TETHER snapshot to the companion")
	_expect(is_equal_approx(companion2.get_tether_tension(), 0.5), "encounter forwards live normalized tether load into companion behavior")
	validated_snapshot.normalized_tension = 0.9
	tether.tether_snapshot_updated.emit(validated_snapshot)
	_expect(is_equal_approx(companion2.get_tether_tension(), 0.9), "newer tether snapshots update the companion's live load")
	for i in range(180):
		await physics_frame
	_expect(companion2.get_waypoint_index() == companion2.approach_waypoints.size(), "integrated companion physically traverses the encounter path")
	_expect(companion2.is_on_floor(), "integrated companion remains grounded on the root path")
	_expect(companion2.is_anchor_fact_active(), "valid TETHER snapshots drive companion to its anchor through encounter authority")
	_expect(bridge2.get_state() == RootBridgeController.State.PASSAGE_STABLE, "bridge opens only after behavior-confirmed companion fact")
	validated_snapshot.active = false
	validated_snapshot.validity = &"inactive"
	validated_snapshot.normalized_tension = 0.0
	tether.tether_snapshot_updated.emit(validated_snapshot)
	_expect(is_zero_approx(companion2.get_tether_tension()), "released tether snapshots clear stale companion load feedback")
	_expect(companion2.is_anchor_fact_active(), "releasing live tether feedback does not undo the completed anchor fact")
	controller2.abort_run(&"integration_cleanup")
	_expect(not companion2.is_anchor_fact_active(), "encounter abort revokes integrated companion fact")
	_expect(bridge2.get_state() == RootBridgeController.State.UNSTABLE, "encounter abort closes bridge state")
	encounter2.free()
	runtime_host.free()
	print("")
	print("Little Timid companion behavior tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
