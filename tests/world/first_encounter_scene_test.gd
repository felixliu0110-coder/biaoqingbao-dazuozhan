extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world_results: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter graybox scene resource loads")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _index in range(3):
		await physics_frame

	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var camera := scene.get_node("Player/CameraRig/CameraController") as CameraController
	var controls := scene.get_node("HUD/TouchControls") as TouchControls
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var resolver := scene.get_node("TargetResolver") as TargetResolver
	var expression := scene.get_node("ExpressionSystem") as ExpressionSystem
	var world_interaction := scene.get_node("WorldInteraction") as WorldInteraction
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	var checkpoint := scene.get_node("Checkpoint") as Checkpoint

	_expect(is_instance_valid(player) and is_instance_valid(motor), "graybox contains the authoritative player motor")
	_expect(is_instance_valid(camera), "graybox contains the independent third-person camera")
	_expect(is_instance_valid(controls), "graybox contains the unified touch HUD")
	_expect(is_instance_valid(seed), "graybox contains the resonance seed")
	_expect(is_instance_valid(resolver) and resolver._registered.has(&"resonance_seed_01"), "seed self-registers with a stable expression target ID")
	_expect(is_instance_valid(world_interaction), "graybox connects expression release to world settlement")
	_expect(is_instance_valid(level_flow), "graybox contains fact-driven LevelFlow")
	_expect(is_instance_valid(checkpoint) and checkpoint.global_position.is_equal_approx(Vector3(-2, 0.95, 4)), "initial checkpoint matches the authored player spawn")
	_expect(not controls._interact_available, "contextual interaction button stays hidden without a normal interaction target")

	if is_instance_valid(player) and is_instance_valid(camera) and is_instance_valid(resolver):
		var resolve_result := resolver.resolve_request(
			&"first_scene_visibility_probe",
			&"laugh",
			player.global_position + Vector3.UP * 1.35,
			camera.get_aim_forward(),
			5.0,
			42.0,
			player
		)
		if not resolve_result.is_resolved():
			print("Initial seed resolution failure code: %s" % resolve_result.failure_code)
		_expect(resolve_result.is_resolved(), "initial player position can see and reach the seed expression target")

	if is_instance_valid(expression) and is_instance_valid(seed) and is_instance_valid(world_interaction):
		_world_results.clear()
		world_interaction.interaction_result.connect(_on_world_interaction_result)
		expression.release_cooldown_seconds = 0.0
		expression.handle_expression_intent(_make_intent(
			InputIntent.Phase.BEGIN,
			101
		))
		expression.handle_expression_intent(_make_intent(
			InputIntent.Phase.END,
			102
		))
		_expect(seed.get_state() == ResonanceSeed.State.LAUNCHED, "laugh release launches the registered seed in the assembled scene")
		_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED), "LevelFlow persists the accepted seed activation fact")
		_expect(
			not _world_results.is_empty()
			and _world_results[-1]["status"] == WorldInteraction.Status.ACCEPTED,
			"assembled scene reports accepted expression-to-world settlement"
		)

	if is_instance_valid(motor) and is_instance_valid(level_flow):
		motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.3, -3.8)))
		for _index in range(20):
			await physics_frame
		_expect(level_flow.is_level_completed(), "stable top-surface arrival confirms the level completion milestone")
		_expect(
			level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
			"high-platform completion is stored as a confirmed milestone"
		)

	print("")
	print("First encounter scene tests: %d passed, %d failed" % [_passed, _failed])
	scene.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)


func _make_intent(phase: int, sequence: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.SYSTEM,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec()
	)


func _on_world_interaction_result(
	pulse_token: StringName,
	status: int,
	reason: StringName,
	target: Node3D
) -> void:
	_world_results.append({
		"token": pulse_token,
		"status": status,
		"reason": reason,
		"target": target,
	})


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
