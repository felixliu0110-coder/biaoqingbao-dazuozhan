extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter scene loads for seed-reacting tests")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	var companion := scene.get_node("AXiao") as AXiaoCompanion
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var landing_zone := scene.get_node("World/SeedLandingZone") as SeedLandingZone
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://a_xiao_seed_reacting_validation.json"
	save_repository.delete_snapshot()
	companion.set_process(false)
	companion.set_physics_process(false)
	seed.set_physics_process(false)
	await physics_frame

	_expect(is_instance_valid(companion) and is_instance_valid(seed) and is_instance_valid(landing_zone),
		"scene provides the companion, authoritative seed and landing zone")
	if not is_instance_valid(companion) or not is_instance_valid(seed) or not is_instance_valid(landing_zone):
		_finish()
		return

	# LAUNCHED: four valid physical samples at 3m/s move the seed >1m away
	# from the launch-time companion anchor. The companion then moves; the
	# captured anchor must remain fixed.
	_expect(_prepare_launch(companion, seed, &"reacting_launch_probe"),
		"fresh seed activation enters FollowingSeed")
	var launch_position := seed.global_position
	var fixed_anchor := companion.global_position
	var away := (launch_position - fixed_anchor).normalized()
	if away.length_squared() < 0.5:
		away = Vector3.RIGHT
	companion._on_seed_state_changed(
		ResonanceSeed.State.DORMANT,
		ResonanceSeed.State.LAUNCHED,
		&"reacting_launch_probe"
	)
	_expect(companion.current_state == AXiaoCompanion.CompanionState.FollowingSeed,
		"duplicate launch event for one activation is idempotent")
	for index in range(4):
		seed.global_position = launch_position + away * (0.3 * float(index + 1))
		companion.global_position += Vector3(0.0, 0.0, 0.4)
		companion._physics_process(0.1)
	_expect(companion.current_state == AXiaoCompanion.CompanionState.Reacting,
		"LAUNCHED seed crosses both strict spatial and smoothed-speed thresholds")
	_expect(companion._seed_launch_anchor_position.is_equal_approx(fixed_anchor),
		"launch-time companion anchor does not follow later companion movement")
	var reacting_event_key := StringName("seed_reacting|reacting_launch_probe")
	_expect(companion._handled_fsm_transition_keys.has(reacting_event_key),
		"Reacting transition records an activation-scoped idempotency event key")
	_expect(not companion._try_enter_seed_reacting(&"reacting_launch_probe"),
		"the same activation cannot enter Reacting a second time")
	_expect(companion.current_state == AXiaoCompanion.CompanionState.Reacting,
		"duplicate Reacting attempt leaves the state unchanged")

	# Presentation is consumed once and cannot be replayed by calm frames.
	_expect(companion._seed_reacting_presentation_pending,
		"entering Reacting arms exactly one pending presentation")
	companion._consume_seed_reacting_presentation()
	var consumed_startle_time := companion._startle_reaction_time_left
	_expect(not companion._seed_reacting_presentation_pending and consumed_startle_time > 0.0,
		"presentation consumption clears its marker and starts the one-shot startle")
	companion._process(0.1)
	_expect(companion._startle_reaction_time_left < consumed_startle_time,
		"calm processing does not replay or refresh the consumed startle")

	# Reacting has no route back to FollowingSeed or any earlier state. The
	# high-platform milestone remains its sole legal exit.
	_expect(not companion.transition_state(
		AXiaoCompanion.CompanionState.FollowingSeed, &"test_forbidden_regression",
		&"reacting_launch_probe", &"test:reacting_to_following"
	), "Reacting cannot regress to FollowingSeed")
	_expect(not companion.transition_state(
		AXiaoCompanion.CompanionState.Curious, &"test_forbidden_regression",
		&"", &"test:reacting_to_curious"
	), "Reacting cannot regress to Curious")
	level_flow.restore_from_snapshot(ProgressSnapshot.new())
	_expect(level_flow.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
		"test confirms the authoritative high-platform milestone")
	_expect(companion.current_state == AXiaoCompanion.CompanionState.Remembering,
		"high-platform milestone is the unique Reacting exit into Remembering")

	# Curious must not have a shortcut into Reacting.
	companion.reset_companion_fsm()
	_expect(companion.transition_state(
		AXiaoCompanion.CompanionState.Curious, &"test_enter_curious", &"",
		&"test:observing_to_curious"
	), "test can establish Curious from Observing")
	_expect(not companion.transition_state(
		AXiaoCompanion.CompanionState.Reacting, &"test_curiosity_shortcut", &"",
		&"test:curious_to_reacting"
	), "Curious cannot bypass FollowingSeed to enter Reacting")

	# SETTLING and RETURNING never sample residual motion.
	_expect(_prepare_launch(companion, seed, &"reacting_settling_probe"),
		"settling probe starts from a fresh LAUNCHED activation")
	launch_position = seed.global_position
	fixed_anchor = companion.global_position
	away = (launch_position - fixed_anchor).normalized()
	if away.length_squared() < 0.5:
		away = Vector3.RIGHT
	for index in range(2):
		seed.global_position = launch_position + away * (0.4 * float(index + 1))
		companion._physics_process(0.1)
	seed.notify_landing_zone_entered(landing_zone)
	_expect(seed.get_state() == ResonanceSeed.State.SETTLING,
		"landing-zone event moves the seed into SETTLING")
	for index in range(4):
		seed.global_position = launch_position + away * (2.0 + float(index))
		companion._physics_process(0.1)
	_expect(companion.current_state == AXiaoCompanion.CompanionState.FollowingSeed,
		"SETTLING movement and residual speed cannot trigger Reacting")
	_expect(companion._seed_recent_speeds.is_empty(),
		"SETTLING clears the recent LAUNCHED speed window")
	seed.seed_landed_valid.emit(&"reacting_settling_probe")
	_expect(companion._seed_reacting_activation_token.is_empty(),
		"landing confirmation clears the active sampling token")

	_expect(_prepare_launch(companion, seed, &"reacting_return_probe"),
		"return probe starts from a fresh LAUNCHED activation")
	_expect(companion._seed_reacting_activation_token == &"reacting_return_probe",
		"LAUNCHED activation token is retained only for its sampling lifecycle")
	seed.request_return(&"reacting_test_return")
	_expect(seed.get_state() == ResonanceSeed.State.RETURNING,
		"return request enters the authoritative RETURNING phase")
	_expect(companion._seed_reacting_activation_token.is_empty()
		and companion._seed_recent_speeds.is_empty()
		and not companion._seed_reacting_presentation_pending,
		"return start clears sampling and any unconsumed presentation marker")

	# Strict threshold boundaries: exactly equal is not greater-than.
	_expect(_prepare_launch(companion, seed, &"reacting_distance_boundary"),
		"distance boundary probe starts from LAUNCHED")
	companion.seed_reacting_distance_threshold = 1.25
	companion.seed_reacting_speed_threshold = 2.5
	launch_position = seed.global_position
	fixed_anchor = companion.global_position
	away = (launch_position - fixed_anchor).normalized()
	if away.length_squared() < 0.5:
		away = Vector3.RIGHT
	for index in range(5):
		seed.global_position = launch_position + away * (0.25 * float(index + 1))
		companion._physics_process(0.05)
	_expect(companion.current_state == AXiaoCompanion.CompanionState.FollowingSeed,
		"distance exactly equal to its threshold does not trigger Reacting")

	_expect(_prepare_launch(companion, seed, &"reacting_speed_boundary"),
		"speed boundary probe starts from LAUNCHED")
	companion.seed_reacting_distance_threshold = 1.0
	companion.seed_reacting_speed_threshold = 2.5
	launch_position = seed.global_position
	fixed_anchor = companion.global_position
	away = (launch_position - fixed_anchor).normalized()
	if away.length_squared() < 0.5:
		away = Vector3.RIGHT
	for index in range(5):
		seed.global_position = launch_position + away * (0.25 * float(index + 1))
		companion._physics_process(0.1)
	_expect(companion.current_state == AXiaoCompanion.CompanionState.FollowingSeed,
		"smoothed speed exactly equal to its threshold does not trigger Reacting")

	# Reset and return both discard a pending presentation without serializing it.
	_expect(_prepare_launch(companion, seed, &"reacting_reset_probe"),
		"reset probe starts from LAUNCHED")
	companion._seed_reacting_presentation_pending = true
	companion.reset_companion_fsm()
	_expect(not companion._seed_reacting_presentation_pending
		and companion._seed_reacting_activation_token.is_empty()
		and companion._seed_recent_speeds.is_empty(),
		"companion reset clears the transient marker, token and sample window")
	_expect(not ProgressSnapshot.new().has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
		"Reacting presentation state is not written into progress snapshots")

	save_repository.delete_snapshot()
	scene.queue_free()
	await process_frame
	_finish()


func _prepare_launch(
	companion: AXiaoCompanion,
	seed: ResonanceSeed,
	token: StringName
) -> bool:
	if seed.get_state() != ResonanceSeed.State.DORMANT:
		seed.force_reset()
	companion.reset_companion_fsm()
	companion.global_position = seed.global_position - Vector3(2.0, 0.0, 0.0)
	return (
		seed.receive_expression(token, &"laugh")
		and seed.get_state() == ResonanceSeed.State.LAUNCHED
		and companion.current_state == AXiaoCompanion.CompanionState.FollowingSeed
	)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("")
	print("A-Xiao seed Reacting tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
