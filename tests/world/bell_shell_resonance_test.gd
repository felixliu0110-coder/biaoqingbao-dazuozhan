extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter scene loads for sound propagation test")
	if not is_instance_valid(packed):
		_finish()
		return

	var world := packed.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var player := world.get_node("Player") as Node3D
	var expression := world.get_node("ExpressionSystem") as ExpressionSystem
	var bell := world.get_node("World/HollowBellFruit") as HollowBellFruit
	var shell := world.get_node("World/ShyShellPod") as ShyShellPod
	var axiao := world.get_node("AXiao") as AXiaoCompanion
	var shell_resonance_events := [0]
	shell.bell_resonated.connect(func(_origin: Vector3): shell_resonance_events[0] += 1)
	_expect(is_instance_valid(bell) and is_instance_valid(shell), "bell and shy shell are both present in the first encounter")
	_expect(
		shell.get_node_or_null(shell.hollow_bell_fruit_path) == bell,
		"the shy shell listens to the actual hollow bell instance"
	)
	if not is_instance_valid(bell) or not is_instance_valid(shell):
		world.queue_free()
		await process_frame
		_finish()
		return

	# Stand close enough to ring the bell, but outside the shell's own laugh
	# activation radius. The sound, rather than the player's expression, reaches it.
	player.global_position = bell.global_position + Vector3(0.0, 0.0, 4.0)
	_expect(
		player.global_position.distance_to(shell.global_position) > shell.activation_radius,
		"test position keeps the shell outside direct laugh activation range"
	)
	expression.pulse_released.emit(&"bell_shell_sound_01", &"laugh", 990)
	await create_timer(0.14).timeout
	_expect(bell.get_chime_count() == 1, "the player's laugh activates the nearby hollow bell")
	_expect(shell.get_bell_resonance_amount() > 0.035, "the distant bell chime creates a visible sympathetic shell tremor")
	_expect(shell_resonance_events[0] == 1, "the shell emits one distinct response event when it hears the bell")
	_expect(not shell.is_open(), "sound alone never opens the shy shell or bypasses its own interaction")
	await create_timer(0.12).timeout
	var axiao_head := axiao.get_node_or_null("VisualRoot/AxiaoModel/Head") as Node3D
	_expect(is_instance_valid(axiao_head) and axiao_head.rotation.z < -0.02, "A-Xiao turns toward the shell's answer through the shared model rather than staring only toward the bell")
	var speech := axiao.get_node("SpeechBubble") as Label3D
	_expect(speech.text.contains("轻轻回应"), "A-Xiao notices that another living thing answered the chime")
	await create_timer(0.9).timeout
	_expect(shell.get_bell_resonance_amount() <= 0.001, "the shell's sound response fades back to stillness")
	_expect(not shell.is_open(), "the shell remains closed after the transient sound has passed")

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
	print("Bell-to-shell resonance tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
