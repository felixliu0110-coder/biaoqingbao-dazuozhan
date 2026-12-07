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
	player.global_position = Vector3.ZERO
	await process_frame

	player.global_position = root_landing_pad.global_position
	await process_frame
	_expect(mimic.state == AncientTreeHeartMimic.State.PREPARING,
		"the mimic enters a readable preparation state after observing a clear player movement")
	_expect(_observed_targets.size() == 1 and _observed_targets[0].is_equal_approx(Vector3(1.0, 0.0, 0.0)),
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
