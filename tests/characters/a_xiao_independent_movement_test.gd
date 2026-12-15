extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter loads for A-Xiao independent movement")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://a_xiao_independent_movement_validation.json"
	save_repository.delete_snapshot()
	root.add_child(scene)
	await process_frame
	var companion := scene.get_node("AXiao") as AXiaoCompanion
	var player := scene.get_node("Player") as CharacterBody3D
	var player_motor := player.get_node("CharacterMotor") as CharacterMotor
	var home := companion.get_wander_home_position()
	companion.set_process(false)
	_expect(
		player is CharacterBody3D and is_instance_valid(player_motor) and player_motor._body == player,
		"T07: the real player fixture is a CharacterBody3D owned by its CharacterMotor"
	)
	var companion_has_motor := false
	for descendant in companion.find_children("*", "", true, false):
		if descendant is CharacterMotor:
			companion_has_motor = true
	_expect(
		not ((companion as Node) is CharacterBody3D) and not companion_has_motor,
		"T08: A-Xiao is not a physics body and owns no CharacterMotor in its subtree"
	)
	_expect(
		companion != player and player_motor._body != companion,
		"T08: the companion and player do not share the same body reference"
	)
	var initial_patrol_radius := companion._wander_offset(0).length()
	player.global_position = home + Vector3(20.0, 0.0, 20.0)
	var player_start := player.global_position
	companion._update_wander(0.9)
	for _index in range(24):
		companion._update_wander(0.25)
	var displacement := Vector2(
		companion.global_position.x - home.x,
		companion.global_position.z - home.z
	).length()
	_expect(displacement > 0.2, "A-Xiao leaves the exact spawn spot and walks between nearby idle waypoints")
	_expect(displacement <= 1.05, "A-Xiao's independent wandering stays inside the small authored home radius")
	_expect(is_equal_approx(companion.global_position.y, home.y), "A-Xiao wandering does not drift vertically off the ground plane")
	_expect(player.global_position.is_equal_approx(player_start), "T01: A-Xiao movement does not move or steer the player")
	_expect(companion.get_node("VisualRoot") is Node3D, "A-Xiao keeps the existing body, arms and hands under its moving companion root")
	var companion_before_player_move := companion.global_position
	player.global_position = player_start + Vector3(0.0, 0.0, 0.75)
	companion._update_wander(0.25)
	_expect(
		companion.global_position.distance_to(companion_before_player_move)
			<= companion.wander_speed * 0.25 + 0.001,
		"T01: moving the player does not directly write or teleport A-Xiao's world position"
	)
	player.global_position = player_start
	# The player capsule origin sits above the floor-level companion root.
	# Social attention must use horizontal distance, not full 3D distance.
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 2.9)
	var social_pause_position := companion.global_position
	companion._wander_target = social_pause_position + Vector3(0.0, 0.0, 2.0)
	companion._wander_pause_left = 0.0
	companion._wander_moving = true
	var social_pause_positions: Array[Vector3] = []
	for _index in range(6):
		companion._update_wander(0.1)
		social_pause_positions.append(companion.global_position)
	var stayed_still := true
	for sample_position in social_pause_positions:
		if not sample_position.is_equal_approx(social_pause_position):
			stayed_still = false
	_expect(
		stayed_still,
		"T04: A-Xiao remains stopped across multiple updates inside the horizontal social radius"
	)
	player.global_position = social_pause_position + Vector3(20.0, 0.0, 20.0)
	companion._update_wander(0.8)
	var resumed_distance := companion.global_position.distance_to(social_pause_position)
	for _index in range(7):
		companion._update_wander(0.2)
		resumed_distance = maxf(
			resumed_distance,
			companion.global_position.distance_to(social_pause_position)
		)
	_expect(
		resumed_distance > 0.1,
		"T05: A-Xiao resumes measurable independent patrol movement over multiple updates after the player leaves"
	)
	player.global_position = companion.global_position + Vector3(1.0, 0.0, 0.0)
	var companion_before_facing := companion.global_position
	var player_before_facing := player.global_position
	companion.global_rotation.y = 0.0
	for _index in range(4):
		companion._process(0.12)
	var player_facing_direction := player.global_position - companion.global_position
	player_facing_direction.y = 0.0
	var expected_facing_yaw := atan2(-player_facing_direction.x, -player_facing_direction.z)
	_expect(
		absf(wrapf(companion.global_rotation.y - expected_facing_yaw, -PI, PI)) < 0.2,
		"T06: A-Xiao can turn toward the nearby player without receiving player movement control"
	)
	_expect(
		companion.global_position.is_equal_approx(companion_before_facing)
			and player.global_position.is_equal_approx(player_before_facing),
		"T06: facing response does not synchronize either actor's world position"
	)
	player.global_position = companion.global_position + Vector3(0.0, 0.0, 1.0)
	_expect(companion.can_interact(player), "A-Xiao remains within normal contextual interaction range around the spawn")

	var left_hand := companion.get_node("VisualRoot/AxiaoModel/LeftArm/Hand") as Node3D
	var right_hand := companion.get_node("VisualRoot/AxiaoModel/RightArm/Hand") as Node3D
	_expect(is_instance_valid(left_hand) and is_instance_valid(right_hand), "A-Xiao exposes two independently mounted hand meshes")
	var left_fingers := left_hand.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
	var right_fingers := right_hand.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
	_expect(left_fingers.size() == 5 and right_fingers.size() == 5, "Both hands retain four fingers and an opposing thumb")
	for finger in left_fingers + right_fingers:
		var finger_mesh := (finger as MeshInstance3D).mesh as CapsuleMesh
		_expect(finger_mesh != null and finger_mesh.radius <= 0.04,
			"each A-Xiao finger stays narrow enough to remain visually distinct from its neighbours")
	var left_hand_before := left_hand.global_position
	var right_hand_before := right_hand.global_position
	companion._on_player_expression(&"test_laugh_hand_motion", &"laugh", 1, "player")
	companion._process(0.12)
	_expect(left_hand.global_position.distance_to(left_hand_before) > 0.04, "A-Xiao's left hand visibly follows the laugh gesture in world space")
	_expect(right_hand.global_position.distance_to(right_hand_before) > 0.04, "A-Xiao's right hand visibly follows the laugh gesture in world space")
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	# This test may run after another process has written chapter progress to user://.
	# Start from a clean snapshot so the dialogue assertions test only facts authored below.
	level_flow.restore_from_snapshot(ProgressSnapshot.new())
	level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 5.0)
	companion._on_player_expression(&"share_quiet_seed_from_afar", &"laugh", 2, "player")
	_expect(not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED), "a distant laugh cannot silently count as sharing a discovery with A-Xiao")
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	companion._on_player_expression(&"share_quiet_seed_up_close", &"laugh", 3, "player")
	_expect(companion._speech_label.text.contains("静息回声种"), "A-Xiao acknowledges the optional quiet echo seed when the player deliberately returns nearby")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED), "sharing the optional discovery nearby is retained as a durable one-time companion response")
	_expect(companion.request_interaction(player, 4), "A-Xiao can respond to a later ordinary conversation after the player shares the discovery")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_MET_A_XIAO), "the first accepted special conversation still records that the player met A-Xiao")
	_expect(companion._speech_label.text.contains("愿意把它带回来告诉我"), "the follow-up conversation acknowledges the player's choice to share rather than repeating the initial discovery line")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED), "the follow-up reflection is recorded as a one-time persistent companion memory")
	_expect(companion.request_interaction(player, 5), "A-Xiao remains interactable after the one-time follow-up")
	_expect(not companion._speech_label.text.contains("愿意把它带回来告诉我"), "the follow-up reflection does not repeat after its memory is recorded")
	# The root echo seed is a distinct shared discovery, gated by its actual pickup milestone.
	level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED)
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 5.0)
	companion._on_player_expression(&"share_root_seed_from_afar", &"laugh", 7, "player")
	_expect(not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_ROOT_ECHO_SEED), "a distant laugh cannot count as sharing the root echo seed")
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	companion._on_player_expression(&"share_root_seed_up_close", &"laugh", 8, "player")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_ROOT_ECHO_SEED), "sharing the root echo seed nearby records a durable companion memory")
	_expect(companion._speech_label.text.contains("树根高处"), "A-Xiao acknowledges the actual overlook journey")
	_expect(companion.request_interaction(player, 9), "A-Xiao can reflect on the root echo seed in a later conversation")
	_expect(companion._speech_label.text.contains("真正来到这里的人"), "the reflection connects physical exploration with understanding")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED), "the root-seed reflection is recorded as a one-time milestone")
	var root_seed_saved := level_flow.get_progress_snapshot()
	level_flow.restore_from_snapshot(root_seed_saved)
	companion._interaction_count = 0
	var root_revision_before_revisit := level_flow.get_progress_snapshot().revision
	_expect(companion.request_interaction(player, 10), "A-Xiao remains interactable after restoring the root-seed memory")
	_expect(not companion._speech_label.text.contains("真正来到这里的人"), "the one-time root-seed reflection does not replay after restoration")
	_expect(level_flow.get_progress_snapshot().revision == root_revision_before_revisit, "revisiting the root-seed memory does not create another progress revision")
	var saved_companion_progress := level_flow.get_progress_snapshot()
	level_flow.restore_from_snapshot(saved_companion_progress)
	companion._interaction_count = 0
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	var revision_before_revisit := level_flow.get_progress_snapshot().revision
	_expect(companion.request_interaction(player, 6), "A-Xiao remains interactable after restoring the saved companion progress")
	_expect(companion._speech_label.text.contains("我还记得你带回来的那颗静息回声种"), "A-Xiao recalls the shared discovery in a fresh interaction after progress restoration")
	_expect(
		level_flow.get_progress_snapshot().revision == revision_before_revisit,
		"revisiting the remembered discovery does not grant the one-time reflection milestone again"
	)
	var left_arm := companion.get_node("VisualRoot/AxiaoModel/LeftArm") as Node3D
	var right_arm := companion.get_node("VisualRoot/AxiaoModel/RightArm") as Node3D
	_expect(companion._sharing_reaction_time_left > 0.0, "A-Xiao begins a distinct receiving gesture when the player shares the quiet echo seed")
	(companion.get_node("VisualRoot") as Node3D).rotation.x = 0.0
	left_arm.rotation = Vector3.ZERO
	right_arm.rotation = Vector3.ZERO
	companion._process(0.12)
	_expect(companion.get_node("VisualRoot").rotation.x > 0.08, "A-Xiao visibly inclines his body in a small appreciative bow instead of reusing the laugh animation")
	_expect(left_arm.rotation.z > 0.04 and right_arm.rotation.z < -0.04,
		"A-Xiao gathers both hands inward while receiving the player's shared discovery")
	_expect(left_arm.rotation.x < -0.04 and right_arm.rotation.x < -0.04,
		"the receiving gesture lowers both hands toward the chest rather than repeating the raised laugh pose")
	if not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO):
		level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO), "the chapter retains the discovered stale-echo fact")
	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
	companion._on_player_expression(&"return_laugh_after_echo", &"laugh", 2, "player")
	_expect(companion._speech_label.text.contains("营地的人却把你的笑当成喝彩"), "A-Xiao connects the forest echo and camp misunderstanding after both have actually happened")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN), "the shared misread is derived when both source experiences exist")
	var home_after_discovery := companion.get_wander_home_position()
	var local_loop_radius := initial_patrol_radius
	companion.global_position = home_after_discovery
	companion._wander_moving = false
	companion._wander_pause_left = 0.0
	companion._wander_index = 0
	var position_before_expanded_patrol := companion.global_position
	companion._update_wander(0.25)
	_expect(
		companion.global_position.distance_to(position_before_expanded_patrol) <= companion.wander_speed * 0.25 + 0.001,
		"A-Xiao begins the expanded patrol by walking rather than teleporting after the player connects the two encounters"
	)
	var expanded_loop_radius := companion._wander_offset(0).length()
	_expect(expanded_loop_radius > local_loop_radius * 1.5, "the cross-encounter discovery gives A-Xiao a visibly wider exploratory patrol")
	player.global_position = companion.global_position + Vector3(20.0, 0.0, 20.0)
	var maximum_expanded_displacement := 0.0
	for _index in range(48):
		companion._update_wander(0.25)
		var current_displacement := Vector2(
			companion.global_position.x - home_after_discovery.x,
			companion.global_position.z - home_after_discovery.z
		).length()
		maximum_expanded_displacement = maxf(maximum_expanded_displacement, current_displacement)
	_expect(
		maximum_expanded_displacement > 1.05,
		"A-Xiao physically reaches beyond his original idle loop after the shared discovery"
	)
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	companion.global_position = home_after_discovery
	companion._wander_moving = false
	companion._wander_pause_left = 0.0
	companion._on_player_expression(&"return_laugh_after_synthesis", &"laugh", 3, "player")
	_expect(companion._speech_label.text.contains("你已经把树林和营地的事联系起来了"), "A-Xiao acknowledges the player's retained insight on a later interaction")
	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)
	companion._on_player_expression(&"return_laugh_after_mimic", &"laugh", 4, "player")
	_expect(companion._speech_label.text.contains("根板已经挪开了"), "A-Xiao describes the stale-copy experience without claiming the player has verified a new landing")
	_expect(not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN), "the mimic synthesis cannot unlock before the player verifies the true landing")
	level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING)
	companion._on_player_expression(&"return_laugh_after_true_root", &"laugh", 5, "player")
	_expect(companion._speech_label.text.contains("真正能站稳的地方"), "A-Xiao links the copied old position with the player's verified current landing")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN), "the mimic synthesis is retained only after both required experiences")
	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	_expect(companion.request_interaction(player, 6), "A-Xiao can receive the player's newly observed reciprocal forest clue")
	_expect(companion._speech_label.text.contains("远枝没有再照着近枝"), "A-Xiao interprets the forest's changed response through the village's shared-correction experience")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_RECIPROCAL_ECHO), "A-Xiao's interpretation of reciprocal echo becomes a one-time persistent memory")
	var reciprocal_memory := level_flow.get_progress_snapshot()
	level_flow.restore_from_snapshot(reciprocal_memory)
	companion._interaction_count = 0
	_expect(companion.request_interaction(player, 7), "A-Xiao remains available after restoring reciprocal-echo memory")
	_expect(companion._speech_label.text.contains("回应不一定要和对方做得一模一样"), "A-Xiao recalls the meaning of reciprocal response after progress restoration")
	level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME)
	companion._on_player_expression(&"learned_listening_pose", &"laugh", 8, "player")
	companion._process(0.24)
	_expect(companion._listening_reaction_time_left > 0.0, "A-Xiao enters a distinct listening reaction after learning not to assume")
	_expect(left_arm.rotation.z > 0.12 and right_arm.rotation.z < -0.12, "A-Xiao turns both forearms inward toward his chest instead of mirroring the player's laugh")
	companion._listening_reaction_time_left = 0.0
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 2.0)
	companion._process(0.12)
	_expect(left_arm.rotation.z > 0.12 and right_arm.rotation.z < -0.12, "A-Xiao keeps listening while the player stays close after the short reaction ends")
	player.global_position = companion.global_position + Vector3(20.0, 0.0, 20.0)
	companion._process(0.55)
	_expect(absf(left_arm.rotation.z) < 0.12 and absf(right_arm.rotation.z) < 0.12, "A-Xiao relaxes after the player leaves instead of remaining stuck")
	# A-Xiao's learned listening becomes a world behavior: when the player
	# watches the shy shell from a safe distance, he stops his patrol and waits.
	var shy_pod := scene.get_node("World/ShyShellPod") as ShyShellPod
	companion.global_position = home
	companion._wander_moving = true
	companion._wander_pause_left = 0.0
	shy_pod._companion_peeked = false
	shy_pod._companion_still_time = 0.0
	shy_pod._target_open = 0.0
	shy_pod._open_amount = 0.0
	player.global_position = shy_pod.global_position + Vector3(0.0, 0.0, 3.5)
	companion._update_wander(0.1)
	_expect(not companion.is_wandering(), "after learning to listen, A-Xiao pauses his patrol when the player quietly watches the shy shell")
	companion._process(1.0)
	var shell_direction := shy_pod.global_position - companion.global_position
	shell_direction.y = 0.0
	var expected_shell_yaw := atan2(-shell_direction.x, -shell_direction.z)
	_expect(absf(wrapf(companion.global_rotation.y - expected_shell_yaw, -PI, PI)) < 0.2, "A-Xiao turns toward the shy shell instead of demanding the player's attention")
	await create_timer(1.3).timeout
	_expect(shy_pod.is_open() and shy_pod.get_open_amount() < 0.8, "A-Xiao's patient pause lets the shy shell choose to peek without the player touching it")
	_expect(companion._speech_label.text.contains("没有急着过去"), "A-Xiao acknowledges the shell's voluntary peek as a response to patience")
	# Environmental listening has spatial meaning: when no nearby player needs
	# his attention, A-Xiao turns toward the bell source, then toward the shell's
	# actual reply. Nearby player reactions retain priority.
	var bell := scene.get_node("World/HollowBellFruit") as HollowBellFruit
	player.global_position = home + Vector3(20.0, 0.0, 20.0)
	companion.global_position = home
	companion._wander_moving = false
	companion._bell_curiosity_time_left = 0.0
	companion._shell_resonance_time_left = 0.0
	companion._on_hollow_bell_chimed(&"a_xiao_spatial_bell_test")
	for _index in range(4):
		companion._process(0.12)
	var bell_direction := bell.global_position - companion.global_position
	bell_direction.y = 0.0
	var expected_bell_yaw := atan2(-bell_direction.x, -bell_direction.z)
	_expect(absf(wrapf(companion.global_rotation.y - expected_bell_yaw, -PI, PI)) < 0.25,
		"A-Xiao turns toward the actual bell source when ambient sound is the relevant event")
	companion._on_shy_shell_bell_resonated(bell.global_position)
	for _index in range(4):
		companion._process(0.12)
	var reply_direction := shy_pod.global_position - companion.global_position
	reply_direction.y = 0.0
	var expected_reply_yaw := atan2(-reply_direction.x, -reply_direction.z)
	_expect(absf(wrapf(companion.global_rotation.y - expected_reply_yaw, -PI, PI)) < 0.25,
		"A-Xiao shifts his attention from the bell to the shell's real resonant reply")
	player.global_position = companion.global_position + Vector3(0.0, 0.95, 1.0)
	companion._on_hollow_bell_chimed(&"a_xiao_social_priority_test")
	for _index in range(4):
		companion._process(0.12)
	var player_direction := player.global_position - companion.global_position
	player_direction.y = 0.0
	var expected_player_yaw := atan2(-player_direction.x, -player_direction.z)
	_expect(absf(wrapf(companion.global_rotation.y - expected_player_yaw, -PI, PI)) < 0.25,
		"A-Xiao keeps nearby player attention ahead of chasing an ambient chime")
	save_repository.delete_snapshot()
	scene.queue_free()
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
	print("A-Xiao independent movement tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
