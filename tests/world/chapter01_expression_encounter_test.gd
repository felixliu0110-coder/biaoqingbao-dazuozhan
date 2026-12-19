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
	var initial_position := misread_companion.global_position
	_expect(misread_event.start_event(), "social encounter starts once the player reaches the small companion")
	_expect(misread_companion.get_social_state() == LittleTimidCompanion.SocialState.TENSE, "the companion begins visibly tense")
	_expect(misread_companion.receive_expression(&"test_misread_laugh", ExpressionIds.LAUGH), "the tense companion accepts one contextual laugh")
	misread_interaction.accepted_fact.emit(&"test_misread_laugh", ExpressionIds.LAUGH, misread_companion)
	for i in range(60):
		await physics_frame
	_expect(misread_event.get_phase() == Chapter01ExpressionEncounter.Phase.MISREAD, "laughing during tension selects the misread outcome")
	_expect(misread_companion.get_social_state() == LittleTimidCompanion.SocialState.WITHDRAWN, "the companion withdraws instead of displaying a text-only failure")
	_expect(misread_companion.global_position.distance_to(initial_position) > 0.12, "the companion's body physically retreats from the player")
	_expect(misread_bell.get_chime_count() > 0, "the bell physically moves and produces a chime in the misread branch")
	_expect(misread_axiao.get_social_memory_record().get("outcome", "") == "misread", "A-Xiao records the concrete misread event")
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
	var perch := shared_gorge.get_node("Geometry/BellPerch") as Node3D
	_expect(shared_event.start_event(), "a fresh encounter can begin independently")
	shared_companion.set_social_open()
	_expect(shared_companion.receive_expression(&"test_shared_laugh", ExpressionIds.LAUGH), "the relaxed companion accepts the same laugh")
	shared_interaction.accepted_fact.emit(&"test_shared_laugh", ExpressionIds.LAUGH, shared_companion)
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
