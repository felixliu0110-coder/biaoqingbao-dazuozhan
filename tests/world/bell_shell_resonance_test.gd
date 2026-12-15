extends SceneTree

const FIXTURE_PATH := "res://tests/fixtures/bell_shell_resonance_fixture.tscn"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(FIXTURE_PATH) as PackedScene
	_expect(is_instance_valid(packed), "isolated bell-to-shell fixture loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var world := packed.instantiate() as Node3D
	root.add_child(world)
	await process_frame

	var player := world.get_node_or_null("Player") as Node3D
	var expression := world.get_node_or_null("ExpressionSystem") as ExpressionSystem
	var interaction := world.get_node_or_null("InteractionSystem") as InteractionSystem
	var bell := world.get_node_or_null("HollowBellFruit") as HollowBellFruit
	var shell := world.get_node_or_null("ShyShellPod") as ShyShellPod
	var axiao := world.get_node_or_null("AXiao") as AXiaoCompanion
	var head := world.get_node_or_null("AXiao/VisualRoot/AxiaoModel/Head") as Node3D
	var speech := world.get_node_or_null("AXiao/SpeechBubble") as Label3D

	_expect(
		is_instance_valid(player)
		and is_instance_valid(expression)
		and is_instance_valid(interaction)
		and is_instance_valid(bell)
		and is_instance_valid(shell)
		and is_instance_valid(axiao)
		and is_instance_valid(head)
		and is_instance_valid(speech),
		"fixture provides every real dependency required by the resonance behavior"
	)
	if (
		not is_instance_valid(player)
		or not is_instance_valid(expression)
		or not is_instance_valid(interaction)
		or not is_instance_valid(bell)
		or not is_instance_valid(shell)
		or not is_instance_valid(axiao)
		or not is_instance_valid(head)
		or not is_instance_valid(speech)
	):
		world.queue_free()
		await process_frame
		_finish()
		return

	var registered := interaction.get("_registered") as Dictionary
	_expect(registered.size() == 1, "the real InteractionSystem registers AXiao without actor or camera dependencies")

	var shell_resonance_events := [0]
	shell.bell_resonated.connect(func(_origin: Vector3): shell_resonance_events[0] += 1)
	_expect(
		shell.get_node_or_null(shell.hollow_bell_fruit_path) == bell,
		"the shell listens to this fixture's actual hollow bell instance"
	)

	# Keep the player's laugh inside the fruit radius but outside both the
	# shell's direct activation radius and AXiao's social reaction range.
	player.global_position = bell.global_position + Vector3(0.0, 0.0, 4.0)
	var player_to_shell := player.global_position - shell.global_position
	player_to_shell.y = 0.0
	var player_to_axiao := player.global_position - axiao.global_position
	player_to_axiao.y = 0.0
	_expect(
		player_to_shell.length() > shell.activation_radius
		and player_to_axiao.length() > axiao.reaction_range,
		"player position avoids direct shell activation and AXiao's nearby-laugh response"
	)

	var shell_offset := shell.global_position - axiao.global_position
	shell_offset.y = 0.0
	var expected_head_direction := signf(shell_offset.x)
	var initial_head_rotation := head.rotation.z

	expression.pulse_released.emit(&"bell_shell_sound_01", &"laugh", 990, "player")
	await create_timer(0.14).timeout
	_expect(bell.get_chime_count() == 1, "the player's laugh activates the nearby hollow bell exactly once")
	_expect(shell.get_bell_resonance_amount() > 0.035, "the distant bell chime creates a measurable sympathetic shell tremor")
	_expect(shell_resonance_events[0] == 1, "the shell emits one distinct response event through the real chime chain")
	_expect(not shell.is_open(), "sound alone never opens the shy shell or bypasses its own interaction")

	await create_timer(0.12).timeout
	_expect(
		head.rotation.z * expected_head_direction > 0.02,
		"the real AXiao model head tilts toward the shell's response"
	)
	_expect(
		speech.text.contains("轻轻回应"),
		"AXiao notices the shell's answer with the authored companion dialogue"
	)

	await create_timer(0.9).timeout
	_expect(shell.get_bell_resonance_amount() <= 0.001, "the shell's sound response fades back to stillness")
	_expect(not shell.is_open(), "the shell remains closed after the transient sound has passed")
	_expect(
		absf(head.rotation.z - initial_head_rotation) < 0.02,
		"the real model head returns to its baseline rotation after the reaction"
	)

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
