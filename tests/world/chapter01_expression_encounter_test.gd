extends SceneTree
var _passed: int = 0
var _failed: int = 0
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first chapter scene loads for social encounter test")
	if not is_instance_valid(packed):
		_finish()
		return
	var misread_world := packed.instantiate()
	root.add_child(misread_world)
	await process_frame
	await physics_frame
	var misread_gorge := misread_world.get_node("World/Encounters/LittleTimidRootGorge")
	var misread_event := misread_gorge.get_node("Chapter01ExpressionEncounter") as Chapter01ExpressionEncounter
	var misread_companion := misread_gorge.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var misread_bell := misread_gorge.get_node("Mechanisms/RollingBell") as RollingBell
	var misread_axiao := misread_world.get_node("AXiao") as AXiaoCompanion
	var misread_interaction := misread_world.get_node("WorldInteraction") as WorldInteraction
	var misread_resolver := misread_world.get_node("TargetResolver") as TargetResolver
	var misread_player := misread_world.get_node("Player") as CharacterBody3D
	misread_player.global_position = misread_companion.global_position + Vector3(0.0, 0.0, 3.0)
	var initial_position := misread_companion.global_position
	var initial_bell_position := misread_bell.global_position
	await process_frame
	if misread_event.get_phase() == Chapter01ExpressionEncounter.Phase.WAITING:
		_expect(misread_event.start_event(), "social encounter starts once the player reaches the small companion")
	_expect(misread_companion.get_social_state() == LittleTimidCompanion.SocialState.TENSE, "the companion begins visibly tense")
	_expect(misread_axiao.get_social_demo_count() == 1 and misread_axiao.get_social_demo_time_left() > 0.0,
		"A-Xiao visibly reaches for the bell and laughs before the player copies the expression")
	_expect(misread_resolver._registered.has(&"chapter01_little_timid_social"), "the real companion is registered as an expression target")
	var misread_origin := misread_player.global_position + Vector3.UP * 1.35
	var misread_direction := (misread_companion.get_expression_point() - misread_origin).normalized()
	var misread_resolution := misread_resolver.resolve_request(&"test_misread_laugh", ExpressionIds.LAUGH, misread_origin, misread_direction, 5.0, 42.0, misread_player)
	_expect(misread_resolution.outcome == TargetResolveResult.Outcome.RESOLVED, "aiming at the tense companion resolves the real contextual target")
	var misread_settlement := misread_interaction.settle_resolution_result(&"test_misread_laugh", ExpressionIds.LAUGH, misread_resolution)
	_expect(misread_settlement.get("status", WorldInteraction.Status.REJECTED) == WorldInteraction.Status.ACCEPTED, "WorldInteraction accepts and settles the contextual laugh")
	for i in range(60):
		await physics_frame
	_expect(misread_event.get_phase() == Chapter01ExpressionEncounter.Phase.MISREAD, "laughing during tension selects the misread outcome")
	_expect(misread_companion.get_social_state() == LittleTimidCompanion.SocialState.WITHDRAWN, "the companion withdraws instead of displaying a text-only failure")
	_expect(misread_companion.global_position.distance_to(initial_position) > 0.12, "the companion's body physically retreats from the player")
	_expect(misread_bell.get_chime_count() > 0, "the bell produces a real chime in the misread branch")
	_expect(misread_bell.global_position.distance_to(initial_bell_position) > 0.12,
		"the bell's rigid body physically rolls away after the misunderstanding")
	_expect(misread_axiao.get_social_memory_record().get("outcome", "") == "misread", "A-Xiao records the concrete misread event")
	_expect(is_zero_approx(misread_axiao.get_social_demo_time_left()) and is_zero_approx(misread_axiao._reaction_time_left) and misread_axiao._listening_reaction_time_left > 0.0,
		"A-Xiao visibly stops laughing and turns to attend to the companion's withdrawal")
	misread_world.queue_free()
	await process_frame

	var shared_world := packed.instantiate()
	root.add_child(shared_world)
	await process_frame
	await physics_frame
	var shared_gorge := shared_world.get_node("World/Encounters/LittleTimidRootGorge")
	var shared_event := shared_gorge.get_node("Chapter01ExpressionEncounter") as Chapter01ExpressionEncounter
	var shared_companion := shared_gorge.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var shared_bell := shared_gorge.get_node("Mechanisms/RollingBell") as RollingBell
	var shared_axiao := shared_world.get_node("AXiao") as AXiaoCompanion
	var shared_interaction := shared_world.get_node("WorldInteraction") as WorldInteraction
	var shared_resolver := shared_world.get_node("TargetResolver") as TargetResolver
	var shared_player := shared_world.get_node("Player") as CharacterBody3D
	var perch := shared_gorge.get_node("Geometry/BellPerch") as Node3D
	shared_player.global_position = shared_companion.global_position + Vector3(0.0, 0.0, 3.0)
	await process_frame
	if shared_event.get_phase() == Chapter01ExpressionEncounter.Phase.WAITING:
		_expect(shared_event.start_event(), "a fresh encounter can begin independently")
	_expect(shared_axiao.get_social_demo_count() == 1, "A-Xiao demonstrates the source laugh once in the shared branch fixture")
	shared_companion.set_social_open()
	var shared_origin := shared_player.global_position + Vector3.UP * 1.35
	var shared_direction := (shared_companion.get_expression_point() - shared_origin).normalized()
	var shared_resolution := shared_resolver.resolve_request(&"test_shared_laugh", ExpressionIds.LAUGH, shared_origin, shared_direction, 5.0, 42.0, shared_player)
	_expect(shared_resolution.outcome == TargetResolveResult.Outcome.RESOLVED, "the relaxed companion remains a valid contextual expression target")
	var shared_settlement := shared_interaction.settle_resolution_result(&"test_shared_laugh", ExpressionIds.LAUGH, shared_resolution)
	_expect(shared_settlement.get("status", WorldInteraction.Status.REJECTED) == WorldInteraction.Status.ACCEPTED, "WorldInteraction settles the same laugh against the relaxed companion")
	for i in range(180):
		await physics_frame
	_expect(shared_event.get_phase() == Chapter01ExpressionEncounter.Phase.SHARED, "laughing after the companion relaxes selects the shared outcome")
	_expect(shared_companion.get_social_state() == LittleTimidCompanion.SocialState.SHARED, "the companion enters a distinct shared state")
	_expect(shared_bell.is_placed_on_perch(), "the companion's shared response physically retrieves and hangs the bell")
	_expect(shared_bell.global_position.distance_to(perch.global_position) <= 0.04, "the bell ends at the visible branch perch")
	_expect(shared_axiao.get_social_memory_record().get("outcome", "") == "shared", "A-Xiao records the concrete shared event")
	shared_axiao._player.global_position = shared_axiao.global_position + Vector3(0.0, 0.0, 2.0)
	shared_axiao._on_player_expression(&"later_shared_laugh", ExpressionIds.LAUGH, 999, "player")
	_expect(not shared_axiao.get_social_memory_replay_pending(), "A-Xiao consumes the remembered fact on a later laugh")
	_expect(shared_axiao._sharing_reaction_time_left > 0.0 and is_zero_approx(shared_axiao._reaction_time_left), "A-Xiao's later response uses the remembered shared gesture instead of automatically laughing along")
	shared_world.queue_free()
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
	print("Chapter one expression encounter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
