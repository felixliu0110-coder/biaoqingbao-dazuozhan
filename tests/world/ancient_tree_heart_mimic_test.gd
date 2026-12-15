extends SceneTree

var _passed := 0
var _failed := 0
var _observed_targets: Array[Vector3] = []
var _prepared_targets: Array[Vector3] = []
var _completed_targets: Array[Vector3] = []
var _missed_conditions: Array[Vector3] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	world.add_child(player)
	var mimic_body := Node3D.new()
	mimic_body.name = "MimicBody"
	mimic_body.position = Vector3(4.0, 0.0, 0.0)
	world.add_child(mimic_body)
	var root_landing_pad := Node3D.new()
	root_landing_pad.name = "RootLandingPad"
	root_landing_pad.position = Vector3(1.0, 0.0, 0.0)
	world.add_child(root_landing_pad)
	var mimic := AncientTreeHeartMimic.new()
	mimic.name = "MimicController"
	mimic.player_path = NodePath("../Player")
	mimic.mimic_body_path = NodePath("../MimicBody")
	mimic.safe_landing_reference_path = NodePath("../RootLandingPad")
	mimic.preparation_duration = 0.65
	mimic.copy_speed = 5.0
	world.add_child(mimic)
	mimic.copy_missed_condition.connect(func(target: Vector3, _remembered: Vector3, current: Vector3): _missed_conditions.append(current))
	mimic.action_observed.connect(func(target: Vector3): _observed_targets.append(target))
	mimic.copy_prepared.connect(func(target: Vector3): _prepared_targets.append(target))
	mimic.copy_completed.connect(func(target: Vector3): _completed_targets.append(target))
	await process_frame

	player.global_position = Vector3(30.0, 0.0, 0.0)
	await process_frame
	_expect(mimic.state == AncientTreeHeartMimic.State.OBSERVING and mimic.get_observed_action_count() == 0,
		"the mimic ignores player movement outside its local observation radius")
	var expected_first_target := root_landing_pad.global_position
	player.global_position = expected_first_target
	await process_frame
	_expect(mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"the mimic enters a readable preparation state after observing a clear player movement")
	_expect(_observed_targets.size() == 1 and _observed_targets[0].distance_to(expected_first_target) < 0.01,
		"the mimic snapshots the visible destination instead of continuously reading player input")
	var remembered_target := mimic.get_pending_target_position()

	# The player changes direction and the safe landing pad moves while
	# the mimic is preparing. The copy remains committed to the old location.
	root_landing_pad.position = Vector3(0.0, 0.0, 2.0)
	player.global_position = root_landing_pad.global_position
	await create_timer(0.72).timeout
	_expect(_prepared_targets.size() == 1,
		"the mimic visibly completes its preparation delay before executing")
	_expect(_prepared_targets[0].is_equal_approx(remembered_target),
		"the mimic executes the old observed destination after the player and root condition have changed")
	await create_timer(0.9).timeout
	_expect(_completed_targets.size() == 1,
		"the copied action reaches a deterministic completion rather than snapping or teleporting")
	_expect(mimic_body.global_position.is_equal_approx(remembered_target),
		"the mimic ends at the stale destination, not the player's new position")
	_expect(not mimic_body.global_position.is_equal_approx(player.global_position),
		"the visible result proves copied motion does not imply copied current intent")
	_expect(not mimic_body.global_position.is_equal_approx(root_landing_pad.global_position),
		"the copied landing misses the platform after its real safe condition moves")
	_expect(_missed_conditions.size() == 1 and mimic.get_condition_mismatch_count() == 1,
		"the mimic recognizes that its copied action no longer matches the changed landing condition")
	_expect(mimic.state == AncientTreeHeartMimic.State.RECOVERING or mimic.state == AncientTreeHeartMimic.State.OBSERVING,
		"the mimic enters a bounded recovery state after its copied action")

	# Wait for the explicit recovery boundary instead of assuming a frame count.
	var recovery_wait := 0.0
	while mimic.state != AncientTreeHeartMimic.State.OBSERVING and recovery_wait < 1.0:
		await create_timer(0.05).timeout
		recovery_wait += 0.05
	_expect(mimic.state == AncientTreeHeartMimic.State.OBSERVING,
		"the mimic exits its bounded recovery state and resumes observation")
	player.global_position = Vector3(0.0, 0.0, 3.0)
	var observe_wait := 0.0
	while mimic.state != AncientTreeHeartMimic.State.PREPARING and observe_wait < 0.5:
		await create_timer(0.05).timeout
		observe_wait += 0.05
	_expect(mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"the mimic can observe a new action after recovery without replaying an old queue")
	_expect(mimic.get_observed_action_count() == 2,
		"each observed movement is recorded once and the controller remains bounded")
	world.queue_free()
	await process_frame

	# Earlier understanding from the forest + camp can now be applied as a
	# player action: laugh during the false-copy telegraph to interrupt it.
	var learned_world := Node3D.new()
	root.add_child(learned_world)
	var learned_player := Node3D.new()
	learned_player.name = "Player"
	learned_world.add_child(learned_player)
	var learned_body := Node3D.new()
	learned_body.name = "MimicBody"
	learned_body.position = Vector3(4.0, 0.0, 0.0)
	learned_world.add_child(learned_body)
	var learned_pad := Node3D.new()
	learned_pad.name = "RootLandingPad"
	learned_pad.position = Vector3(1.0, 0.0, 0.0)
	learned_world.add_child(learned_pad)
	var learned_flow := LevelFlow.new()
	learned_flow.name = "LevelFlow"
	learned_world.add_child(learned_flow)
	var learned_expression := ExpressionSystem.new()
	learned_expression.name = "ExpressionSystem"
	learned_world.add_child(learned_expression)
	await process_frame
	learned_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	learned_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
	_expect(learned_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN),
		"the two earlier observations establish the learned misread pattern before the mimic encounter")
	var learned_mimic := AncientTreeHeartMimic.new()
	learned_mimic.player_path = NodePath("../Player")
	learned_mimic.mimic_body_path = NodePath("../MimicBody")
	learned_mimic.safe_landing_reference_path = NodePath("../RootLandingPad")
	learned_mimic.level_flow_path = NodePath("../LevelFlow")
	learned_mimic.expression_system_path = NodePath("../ExpressionSystem")
	learned_mimic.preparation_duration = 1.0
	learned_mimic.recovery_duration = 0.2
	learned_world.add_child(learned_mimic)
	var interrupted_targets: Array[Vector3] = []
	learned_mimic.copy_interrupted.connect(func(target: Vector3, _condition: Vector3): interrupted_targets.append(target))
	await process_frame
	learned_player.global_position = Vector3(1.2, 0.0, 0.0)
	await process_frame
	_expect(learned_mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"the mimic still telegraphs a real observed movement before the player can counter it")
	var learned_stale_target := learned_mimic.get_pending_target_position()
	learned_pad.global_position = Vector3(0.0, 0.0, 2.0)
	learned_expression.pulse_released.emit(&"learned_counter_laugh", &"laugh", 1, "player")
	await process_frame
	_expect(learned_mimic.state == AncientTreeHeartMimic.State.DISARMED,
		"the learned laugh interrupts the stale replay and leaves the mimic disarmed")
	_expect(interrupted_targets.size() == 1 and interrupted_targets[0].is_equal_approx(learned_stale_target),
		"the interruption reports the exact stale destination the mimic was about to copy")
	_expect(learned_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY),
		"the player still earns stale-copy observation only after the real landing condition has changed")
	_expect(learned_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY),
		"successful learned counterplay is recorded as its own durable encounter fact")
	_expect(learned_mimic.get_condition_mismatch_count() == 1,
		"the counterplay records one witnessed mismatch and cannot double-count the same cue")
	_expect(learned_body.global_position.is_equal_approx(Vector3(4.0, 0.0, 0.0)),
		"interrupting the replay prevents the mimic from executing or teleporting to its stale target")
	_expect(learned_pad.global_position.is_equal_approx(Vector3(0.0, 0.0, 2.0)),
		"the counterplay does not move the physical root or grant a false landing")
	var saved_aftermath := learned_flow.get_progress_snapshot()
	learned_mimic.state = AncientTreeHeartMimic.State.OBSERVING
	learned_flow.restore_from_snapshot(saved_aftermath)
	_expect(learned_mimic.state == AncientTreeHeartMimic.State.DISARMED,
		"restoring the interruption milestone reconstructs the mimic's persistent disarmed aftermath")
	var observed_before_reload_probe := learned_mimic.get_observed_action_count()
	learned_player.global_position = Vector3(2.8, 0.0, 0.0)
	await create_timer(0.25).timeout
	_expect(learned_mimic.state == AncientTreeHeartMimic.State.DISARMED and learned_mimic.get_observed_action_count() == observed_before_reload_probe,
		"the mimic no longer mechanically repeats the same observation puzzle after its saved counterplay")
	learned_world.queue_free()
	await process_frame

	# Neither learned fact is sufficient on its own. Both negative probes
	# release skepticism during the real pause window against a changed root.
	for fact_case in [
		{"name": "shared correction alone", "milestone": LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION},
		{"name": "canopy pause alone", "milestone": LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL},
	]:
		var single_fact_world := Node3D.new()
		root.add_child(single_fact_world)
		var single_fact_player := Node3D.new()
		single_fact_player.name = "Player"
		single_fact_world.add_child(single_fact_player)
		var single_fact_body := Node3D.new()
		single_fact_body.name = "MimicBody"
		single_fact_body.position = Vector3(4.0, 0.0, 0.0)
		var single_left_arm := Node3D.new()
		single_left_arm.name = "LeftArm"
		single_fact_body.add_child(single_left_arm)
		var single_right_arm := Node3D.new()
		single_right_arm.name = "RightArm"
		single_fact_body.add_child(single_right_arm)
		single_fact_world.add_child(single_fact_body)
		var single_fact_pad := Node3D.new()
		single_fact_pad.name = "RootLandingPad"
		single_fact_pad.position = Vector3(1.0, 0.0, 0.0)
		single_fact_world.add_child(single_fact_pad)
		var single_fact_flow := LevelFlow.new()
		single_fact_flow.name = "LevelFlow"
		single_fact_world.add_child(single_fact_flow)
		var single_fact_expression := ExpressionSystem.new()
		single_fact_expression.name = "ExpressionSystem"
		single_fact_world.add_child(single_fact_expression)
		await process_frame
		single_fact_flow.confirm_milestone(fact_case["milestone"])
		var single_fact_mimic := AncientTreeHeartMimic.new()
		single_fact_mimic.player_path = NodePath("../Player")
		single_fact_mimic.mimic_body_path = NodePath("../MimicBody")
		single_fact_mimic.left_arm_path = NodePath("../MimicBody/LeftArm")
		single_fact_mimic.right_arm_path = NodePath("../MimicBody/RightArm")
		single_fact_mimic.safe_landing_reference_path = NodePath("../RootLandingPad")
		single_fact_mimic.level_flow_path = NodePath("../LevelFlow")
		single_fact_mimic.expression_system_path = NodePath("../ExpressionSystem")
		single_fact_mimic.preparation_duration = 1.0
		single_fact_world.add_child(single_fact_mimic)
		await process_frame
		single_fact_player.global_position = Vector3(1.2, 0.0, 0.0)
		await process_frame
		single_fact_pad.global_position = Vector3(0.0, 0.0, 2.0)
		await create_timer(0.62).timeout
		_expect(single_fact_mimic._is_counterplay_pause_window(), "the single-fact negative probe reaches the actual hesitation window")
		single_fact_expression.pulse_released.emit(&"single_fact_skeptic", &"skeptic", 10, "player")
		await process_frame
		_expect(single_fact_mimic.state == AncientTreeHeartMimic.State.PREPARING, "" + fact_case["name"] + " cannot interrupt the mimic even during its real pause")
		_expect(not single_fact_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY), "" + fact_case["name"] + " does not award the interruption milestone")
		single_fact_world.queue_free()
		await process_frame

	# A second route uses the village's shared correction and the canopy's
	# observed pause: skepticism is only effective against a real changed cue.
	var fact_world := Node3D.new()
	root.add_child(fact_world)
	var fact_player := Node3D.new()
	fact_player.name = "Player"
	fact_world.add_child(fact_player)
	var fact_body := Node3D.new()
	fact_body.name = "MimicBody"
	fact_body.position = Vector3(4.0, 0.0, 0.0)
	var fact_left_arm_node := Node3D.new()
	fact_left_arm_node.name = "LeftArm"
	fact_body.add_child(fact_left_arm_node)
	var fact_right_arm_node := Node3D.new()
	fact_right_arm_node.name = "RightArm"
	fact_body.add_child(fact_right_arm_node)
	fact_world.add_child(fact_body)
	var fact_pad := Node3D.new()
	fact_pad.name = "RootLandingPad"
	fact_pad.position = Vector3(1.0, 0.0, 0.0)
	fact_world.add_child(fact_pad)
	var fact_flow := LevelFlow.new()
	fact_flow.name = "LevelFlow"
	fact_world.add_child(fact_flow)
	var fact_expression := ExpressionSystem.new()
	fact_expression.name = "ExpressionSystem"
	fact_world.add_child(fact_expression)
	await process_frame
	fact_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	fact_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	var fact_mimic := AncientTreeHeartMimic.new()
	fact_mimic.player_path = NodePath("../Player")
	fact_mimic.mimic_body_path = NodePath("../MimicBody")
	fact_mimic.left_arm_path = NodePath("../MimicBody/LeftArm")
	fact_mimic.right_arm_path = NodePath("../MimicBody/RightArm")
	fact_mimic.safe_landing_reference_path = NodePath("../RootLandingPad")
	fact_mimic.level_flow_path = NodePath("../LevelFlow")
	fact_mimic.expression_system_path = NodePath("../ExpressionSystem")
	fact_mimic.preparation_duration = 1.0
	fact_world.add_child(fact_mimic)
	await process_frame
	fact_player.global_position = Vector3(1.2, 0.0, 0.0)
	await process_frame
	_expect(fact_mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"the fact-check route also requires the mimic to expose a real stale-copy telegraph")
	fact_pad.global_position = Vector3(0.0, 0.0, 2.0)
	await create_timer(0.18).timeout
	var fact_left_arm := fact_mimic.get_node("../MimicBody/LeftArm") as Node3D
	var fact_right_arm := fact_mimic.get_node("../MimicBody/RightArm") as Node3D
	_expect(not fact_mimic._is_counterplay_pause_window(),
		"the mimic's first reaching motion is visibly distinct from its later hesitation window")
	_expect(fact_left_arm.rotation.distance_to(fact_mimic._left_arm_base_rotation) > 0.05 and fact_right_arm.rotation.distance_to(fact_mimic._right_arm_base_rotation) > 0.05,
		"both attached hands move into the mimic's preparatory reaching gesture")
	fact_expression.pulse_released.emit(&"too_early_skeptic", &"skeptic", 2, "player")
	await process_frame
	_expect(fact_mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"knowing both lessons is not enough: skepticism before the mimic's hesitation window is ineffective")
	await create_timer(0.43).timeout
	_expect(fact_mimic._is_counterplay_pause_window(),
		"the mimic visibly settles into the learned pause before committing to the copied movement")
	fact_expression.pulse_released.emit(&"learned_skeptic", &"skeptic", 3, "player")
	await process_frame
	_expect(fact_mimic.state == AncientTreeHeartMimic.State.DISARMED,
		"shared correction plus the canopy pause let skepticism interrupt the changed stale cue only during its real hesitation window")
	_expect(fact_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY),
		"the new route records the same durable interruption fact without duplicating progress schema")
	_expect(fact_body.global_position.is_equal_approx(Vector3(4.0, 0.0, 0.0)),
		"skepticism stops the copied movement without moving the mimic or the real landing pad")
	fact_world.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Ancient tree heart mimic tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
