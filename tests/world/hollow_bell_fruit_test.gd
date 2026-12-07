extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/hollow_bell_fruit_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "optional hollow bell fruit scene loads")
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
	var fruit := packed.instantiate() as HollowBellFruit
	fruit.player_path = NodePath("../Player")
	fruit.expression_system_path = NodePath("../ExpressionSystem")
	world.add_child(fruit)
	await process_frame

	expression.pulse_released.emit(&"laugh:outside:1", &"laugh", 1)
	await create_timer(0.12).timeout
	_expect(fruit.get_chime_count() == 0, "laughs outside the local radius do not affect the hollow fruit")
	expression.pulse_released.emit(&"skeptic:near:2", &"skeptic", 2)
	await create_timer(0.12).timeout
	_expect(fruit.get_chime_count() == 0, "expressions other than laugh do not activate the hollow fruit")

	player.global_position = fruit.global_position + Vector3(0.0, 0.0, 4.0)
	var player_position_before := player.global_position
	expression.pulse_released.emit(&"laugh:near:3", &"laugh", 3)
	await create_timer(0.16).timeout
	_expect(fruit.get_chime_count() == 1, "a nearby laugh activates the hollow fruit exactly once")
	_expect(fruit.get_sway_amount() > 0.04, "the hanging fruit visibly swings after the pulse")
	_expect(fruit.get_ring_progress() >= 0.0, "the fruit sends out a visible resonance ring")
	_expect(fruit.is_chime_playing(), "the fruit plays its short hollow chime")
	_expect(player.global_position == player_position_before, "the optional feedback never moves the player")
	expression.pulse_released.emit(&"laugh:near:3", &"laugh", 3)
	await create_timer(0.08).timeout
	_expect(fruit.get_chime_count() == 1, "a duplicate pulse token cannot replay the same chime")

	await create_timer(1.0).timeout
	_expect(fruit.get_ring_progress() < 0.0, "the resonance ring fades without leaving a permanent effect")
	_expect(fruit.get_sway_amount() < 0.12, "the hanging fruit settles back to rest")
	world.queue_free()
	await process_frame

	var main_scene := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_scene), "first encounter scene with the hollow fruit loads")
	if is_instance_valid(main_scene):
		var main := main_scene.instantiate() as Node3D
		root.add_child(main)
		await process_frame
		var integrated := main.get_node_or_null("World/HollowBellFruit") as HollowBellFruit
		_expect(is_instance_valid(integrated), "the hollow fruit is integrated into the first encounter")
		if is_instance_valid(integrated):
			var main_player := main.get_node("Player") as Node3D
			var main_expression := main.get_node("ExpressionSystem") as ExpressionSystem
			var a_xiao := main.get_node("AXiao") as AXiaoCompanion
			var a_xiao_head := main.get_node("AXiao/VisualRoot/Head") as Node3D
			var a_xiao_speech := main.get_node("AXiao/SpeechBubble") as Label3D
			_expect(
				integrated.global_position.distance_to(main_player.global_position) <= integrated.activation_radius,
				"the hollow fruit can be discovered from the spawn area"
			)
			main_player.global_position = integrated.global_position + Vector3(0.0, 0.0, 4.0)
			main_expression.pulse_released.emit(&"spawn_laugh_bell_01", &"laugh", 902)
			await create_timer(0.16).timeout
			_expect(integrated.get_chime_count() == 1, "the integrated fruit responds through the shared expression system")
			_expect(a_xiao_speech.text.contains("那声"), "A-Xiao independently notices the bell chime")
			_expect(absf(a_xiao_head.rotation.z) > 0.02, "A-Xiao tilts his head toward the sound source")
		main.queue_free()
		await process_frame
		# AudioServer releases a stopped one-shot playback asynchronously after
		# the scene owner exits; let one short mix interval complete before exit.
		await create_timer(0.2).timeout
	_finish()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Hollow bell fruit tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
