extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(is_instance_valid(packed), "independent resonance playground scene loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _index in range(35):
		await physics_frame

	_expect(scene.get_node_or_null("World/ResonanceSeed") is ResonanceSeed, "playground owns an independent resonance seed")
	_expect(scene.get_node_or_null("World/MushroomCap") is StaticBody3D, "seed route has a physical mushroom cap")
	_expect(scene.get_node_or_null("World/BounceSurface") is BounceSurface, "seed route reuses the transactional bounce surface")
	_expect(scene.get_node_or_null("World/BounceSurface/ContactGate") is ContactGate, "bounce is gated by a real contact lifecycle")
	_expect(scene.get_node_or_null("World/HighPlatform") is StaticBody3D, "both routes converge on a physical high platform")
	var start_ground := scene.get_node("World/Ground") as StaticBody3D
	var target_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	_expect(start_ground.global_position.z - 5.0 > target_platform.global_position.z + 1.6,
		"main route crosses a real gap rather than walking on a continuous floor")
	_expect(scene.get_node_or_null("World/CompletionZone") is CompletionZone, "one completion zone owns the final landing fact")
	_expect(scene.get_node_or_null("World/AlternateRoute/Step01") is StaticBody3D
		and scene.get_node_or_null("World/AlternateRoute/Step02") is StaticBody3D
		and scene.get_node_or_null("World/AlternateRoute/Step03") is StaticBody3D,
		"ordinary route contains three physical stepping platforms")

	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	var camera := scene.get_node("Player/CameraRig/CameraController") as CameraController
	var flow := scene as ResonancePlaygroundFlow
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var resolver := scene.get_node("TargetResolver") as TargetResolver
	var world_interaction := scene.get_node("WorldInteraction") as WorldInteraction
	var completion := scene.get_node("World/CompletionZone") as CompletionZone
	_expect(is_instance_valid(camera),
		"playground uses the independently rotatable shared camera controller")
	_expect(is_instance_valid(scene.get_node_or_null("InputSystem/InputAdapter"))
		and is_instance_valid(scene.get_node_or_null("InputSystem/InputRouter"))
		and is_instance_valid(scene.get_node_or_null("PlayerInputBridge")),
		"playground routes touch and desktop input through the shared intent pipeline")
	_expect(scene.get_node_or_null("AXiao") == null
		and scene.get_node_or_null("LevelFlow") == null
		and scene.get_node_or_null("SaveRepository") == null,
		"playground does not import chapter companion or persistent chapter progression")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT, "seed starts dormant")
	_expect(resolver._registered.has(&"resonance_seed_playground"), "seed registers as an expression target")
	_expect(not completion.is_completed(), "completion starts inactive")
	_expect(not flow.is_completed(), "playground flow starts incomplete")

	var grounded_after_spawn := false
	for _index in range(30):
		await physics_frame
		if motor.get_snapshot().grounded and player.is_on_floor():
			grounded_after_spawn = true
			break
	_expect(grounded_after_spawn, "player physically settles onto the authored start floor")

	flow.restart_challenge()
	for _index in range(3):
		await physics_frame
	_expect(player.global_position.distance_to(scene.get_node("Spawn").global_position) < 0.2,
		"replay restores the authored spawn through CharacterMotor reset")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT,
		"replay resets the seed without fabricating a launch")
	_expect(not completion.is_completed() and not flow.is_completed(),
		"replay clears completion state")
	flow._on_player_completed(player)
	_expect(not adapter._input_enabled, "completion cancels touch ownership and disables gameplay input")
	flow.restart_challenge()
	_expect(adapter._input_enabled, "replay restores gameplay input after clearing stale touch pointers")

	scene.queue_free()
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
	print("Resonance playground tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
