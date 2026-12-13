extends SceneTree

const COMPANION_FIXTURE_PATH := "res://tests/fixtures/shy_shell_pod_companion_fixture.tscn"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/shy_shell_pod_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "optional shy shell pod scene loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3(20.0, 0.0, 0.0)
	world.add_child(player)
	var expression := ExpressionSystem.new()
	expression.name = "ExpressionSystem"
	world.add_child(expression)
	var pod := packed.instantiate() as ShyShellPod
	pod.player_path = NodePath("../Player")
	pod.expression_system_path = NodePath("../ExpressionSystem")
	world.add_child(pod)
	await process_frame

	expression.pulse_released.emit(&"laugh:outside:1", &"laugh", 1)
	await create_timer(0.25).timeout
	_expect(not pod.is_open(), "laughs outside the local radius do not affect the optional object")
	expression.pulse_released.emit(&"skeptic:near:2", &"skeptic", 2)
	await create_timer(0.25).timeout
	_expect(not pod.is_open(), "expressions other than laugh do not trigger the shell")

	player.global_position = pod.global_position + Vector3(0.0, 0.0, 4.0)
	expression.pulse_released.emit(&"laugh:near:3", &"laugh", 3)
	await create_timer(0.45).timeout
	_expect(pod.is_open() and pod.get_open_amount() > 0.8,
		"a nearby laugh visibly opens the two shell flaps and reveals the inner pod")
	_expect(not pod.was_startled_this_cycle(),
		"the shell remains open while the player watches from a respectful distance")

	player.global_position = pod.global_position + Vector3(0.0, 0.0, 0.8)
	await create_timer(0.2).timeout
	_expect(pod.was_startled_this_cycle() and not pod.is_open(),
		"approaching the opened shell makes it snap shut instead of granting a reward")
	await create_timer(0.45).timeout
	_expect(pod.get_open_amount() < 0.05,
		"the startled shell returns to its closed pose")

	player.global_position = pod.global_position + Vector3(0.0, 0.0, 4.0)
	expression.pulse_released.emit(&"laugh:near:4", &"laugh", 4)
	await create_timer(0.45).timeout
	_expect(pod.is_open(),
		"the optional feedback can be rediscovered after its reversible startle response")

	world.queue_free()
	await process_frame

	await _run_companion_reaction_fixture()
	_finish()


func _run_companion_reaction_fixture() -> void:
	var packed := load(COMPANION_FIXTURE_PATH) as PackedScene
	_expect(is_instance_valid(packed), "the isolated shy shell companion fixture loads")
	if not is_instance_valid(packed):
		return

	var fixture := packed.instantiate() as Node3D
	root.add_child(fixture)
	await process_frame

	var player := fixture.get_node("Player") as Node3D
	var expression := fixture.get_node("ExpressionSystem") as ExpressionSystem
	var interaction := fixture.get_node("InteractionSystem") as InteractionSystem
	var pod := fixture.get_node("ShyShellPod") as ShyShellPod
	var companion := fixture.get_node("AXiao") as AXiaoCompanion
	var bubble := fixture.get_node("AXiao/SpeechBubble") as Label3D

	_expect(
		is_instance_valid(player)
		and is_instance_valid(expression)
		and is_instance_valid(interaction)
		and is_instance_valid(pod)
		and is_instance_valid(companion)
		and is_instance_valid(bubble),
		"the fixture binds every required production dependency and speech surface"
	)
	_expect(
		is_instance_valid(companion.get("_player"))
		and is_instance_valid(companion.get("_expression_system"))
		and is_instance_valid(companion.get("_interaction_system"))
		and is_instance_valid(companion.get("_shy_shell_pod")),
		"AXiao resolves the player, expression, interaction, and shy shell references"
	)
	_expect(
		(companion.get("_level_flow") == null)
		and (companion.get("_hollow_bell_fruit") == null)
		and (companion.get("_resonance_seed") == null)
		and (companion.get("_elastic_plant") == null),
		"the four non-touched companion paths remain intentionally unbound"
	)
	_expect(
		(interaction.get("_registered") as Dictionary).size() == 1,
		"the minimal InteractionSystem registers AXiao without actor or camera dependencies"
	)

	var observed_expressions: Array[StringName] = []
	companion.reacted_to_expression.connect(
		Callable(self, "_record_expression").bind(observed_expressions)
	)

	# The player stays inside AXiao's social pause radius, so the companion
	# remains still without requiring a progression milestone or fake wander flag.
	await create_timer(1.45).timeout
	_expect(
		pod.is_open() and pod.get_open_amount() < 0.8,
		"the shell cautiously peeks partway when AXiao waits nearby without approaching"
	)
	_expect(
		bubble.text.contains("没有急着过去")
		and companion._curiosity_reaction_time_left > 0.0,
		"AXiao notices the shell's voluntary peek and answers with patient curiosity"
	)

	player.global_position = pod.global_position + Vector3(0.0, 0.0, 0.8)
	await create_timer(0.2).timeout
	_expect(
		pod.was_startled_this_cycle() and not pod.is_open(),
		"approaching the quietly peeking shell makes the shell retreat independently"
	)
	_expect(
		bubble.text.contains("把自己藏起来")
		and companion._startle_reaction_time_left > 0.0,
		"AXiao reacts to the shell's actual retreat with his own brief startle response"
	)

	# Let the retreat dialogue expire before testing the independent laugh path;
	# otherwise a stale visible bubble could satisfy the next assertion.
	player.global_position = companion.global_position + Vector3(0.0, 0.0, 1.0)
	await create_timer(2.5).timeout
	_expect(not bubble.visible, "the previous shell-reaction speech clears before the laugh test")

	observed_expressions.clear()
	expression.pulse_released.emit(&"shy_shell_parallel_laugh_01", &"laugh", 902)
	await create_timer(0.22).timeout
	_expect(
		pod.is_open() and pod.get_open_amount() > 0.5,
		"a nearby laugh opens the shell through its own ExpressionSystem listener"
	)
	_expect(
		observed_expressions == [&"laugh"]
		and bubble.visible
		and companion._reaction_time_left > 0.0,
		"the same laugh independently reaches AXiao's expression reaction and visible speech"
	)

	player.global_position = pod.global_position + Vector3(0.0, 0.0, 0.8)
	await create_timer(0.2).timeout
	_expect(
		pod.was_startled_this_cycle() and not pod.is_open(),
		"the shell's shy close response remains independent of AXiao's reaction state"
	)
	_expect(
		bubble.text.contains("把自己藏起来")
		and companion._startle_reaction_time_left > 0.0,
		"AXiao briefly recoils after receiving the shell's actual startled signal"
	)

	fixture.queue_free()
	await process_frame
	await create_timer(0.2).timeout


func _record_expression(expression_id: StringName, sink: Array[StringName]) -> void:
	sink.append(expression_id)


 load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_scene), "first encounter scene with the optional pod loads")
	if is_instance_valid(main_scene):
		var main := main_scene.instantiate() as Node3D
		root.add_child(main)
		await process_frame
		var integrated := main.get_node_or_null("World/ShyShellPod") as ShyShellPod
		_expect(is_instance_valid(integrated), "the optional shell is integrated into the first encounter")
		if is_instance_valid(integrated):
			_expect(
				integrated.get_node_or_null(integrated.player_path) == main.get_node("Player")
				and integrated.get_node_or_null(integrated.expression_system_path) == main.get_node("ExpressionSystem"),
				"the integrated shell binds to the shared player and expression system"
			)
			_expect(
				integrated.global_position.distance_to((main.get_node("Player") as Node3D).global_position) < 6.0,
				"the optional feedback is discoverable from the spawn area without blocking the main route"
			)
			var main_expression := main.get_node("ExpressionSystem") as ExpressionSystem
			var main_player := main.get_node("Player") as Node3D
			var integrated_a_xiao := main.get_node("AXiao") as AXiaoCompanion
			var a_xiao_bubble := integrated_a_xiao.get_node("SpeechBubble") as Label3D
			main_player.global_position = integrated_a_xiao.global_position + Vector3(0.0, 0.0, 1.0)
			await create_timer(1.45).timeout
			_expect(
				integrated.is_open() and integrated.get_open_amount() < 0.8,
				"the shell cautiously peeks out partway when A-Xiao waits nearby without approaching"
			)
			_expect(
				a_xiao_bubble.text.contains("没有急着过去") and integrated_a_xiao._curiosity_reaction_time_left > 0.0,
				"A-Xiao notices the shell's voluntary peek and answers with patient curiosity"
			)
			main_player.global_position = integrated.global_position + Vector3(0.0, 0.0, 0.8)
			await create_timer(0.2).timeout
			_expect(
				integrated.was_startled_this_cycle() and not integrated.is_open(),
				"approaching the quietly peeking shell makes it retreat again"
			)
			_expect(
				a_xiao_bubble.text.contains("把自己藏起来") and integrated_a_xiao._startle_reaction_time_left > 0.0,
				"A-Xiao also reacts to the shell's actual retreat"
			)
			# Give the shell room before the next laugh; otherwise its correct
			# startle response would close it in the same frame it opens.
			main_player.global_position = integrated.global_position + Vector3(0.0, 0.0, 4.0)
			await create_timer(0.15).timeout
			main_expression.pulse_released.emit(&"spawn_laugh_shell_01", &"laugh", 901)
			await create_timer(0.45).timeout
			_expect(
				integrated.is_open() and a_xiao_bubble.visible,
				"one nearby laugh makes the shell open while A-Xiao independently notices the same expression"
			)
			main_player.global_position = integrated.global_position + Vector3(0.0, 0.0, 0.8)
			await create_timer(0.2).timeout
			_expect(
				integrated.was_startled_this_cycle() and not integrated.is_open(),
				"the shell's shy response remains independent from A-Xiao's companion reaction"
			)
			_expect(
				a_xiao_bubble.text.contains("把自己藏起来") and integrated_a_xiao._startle_reaction_time_left > 0.0,
				"A-Xiao notices the shell's actual retreat and briefly recoils with his own response"
			)
		main.queue_free()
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
	print("Shy shell pod tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
