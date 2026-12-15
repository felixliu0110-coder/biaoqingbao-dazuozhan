extends SceneTree

const COMPANION_FIXTURE_PATH := "res://tests/fixtures/hollow_bell_fruit_companion_fixture.tscn"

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

	var audio := fruit.get_node_or_null("ChimeAudio") as AudioStreamPlayer3D
	var audio_branch_tokens: Array[StringName] = []
	fruit.chimed.connect(Callable(self, "_record_chime").bind(audio_branch_tokens))

	expression.pulse_released.emit(&"laugh:outside:1", &"laugh", 1, "player")
	await create_timer(0.12).timeout
	_expect(fruit.get_chime_count() == 0, "laughs outside the local radius do not affect the hollow fruit")
	expression.pulse_released.emit(&"skeptic:near:2", &"skeptic", 2, "player")
	await create_timer(0.12).timeout
	_expect(fruit.get_chime_count() == 0, "expressions other than laugh do not activate the hollow fruit")

	player.global_position = fruit.global_position + Vector3(0.0, 0.0, 4.0)
	var player_position_before := player.global_position
	_expect(is_instance_valid(audio), "the hollow fruit owns its expected 3D chime audio node")
	_expect(is_instance_valid(audio) and audio.stream is AudioStreamWAV, "the chime audio node has a generated AudioStreamWAV")
	expression.pulse_released.emit(&"laugh:near:3", &"laugh", 3, "player")
	await create_timer(0.16).timeout
	_expect(fruit.get_chime_count() == 1, "a nearby laugh activates the hollow fruit exactly once")
	_expect(audio_branch_tokens.size() == 1, "the real fruit callback reaches its post-play chime event")
	_expect(fruit.get_sway_amount() > 0.04, "the hanging fruit visibly swings after the pulse")
	_expect(fruit.get_ring_progress() >= 0.0, "the fruit sends out a visible resonance ring")
	_expect(player.global_position == player_position_before, "the optional feedback never moves the player")
	expression.pulse_released.emit(&"laugh:near:3", &"laugh", 3, "player")
	await create_timer(0.08).timeout
	_expect(fruit.get_chime_count() == 1, "a duplicate pulse token cannot replay the same chime")

	await create_timer(1.0).timeout
	_expect(fruit.get_ring_progress() < 0.0, "the resonance ring fades without leaving a permanent effect")
	_expect(fruit.get_sway_amount() < 0.12, "the hanging fruit settles back to rest")
	world.queue_free()
	await process_frame

	await _run_companion_reaction_fixture()
	_finish()


func _run_companion_reaction_fixture() -> void:
	var packed := load(COMPANION_FIXTURE_PATH) as PackedScene
	_expect(is_instance_valid(packed), "the isolated companion reaction fixture loads")
	if not is_instance_valid(packed):
		return

	var fixture := packed.instantiate() as Node3D
	root.add_child(fixture)
	await process_frame

	var player := fixture.get_node("Player") as Node3D
	var expression := fixture.get_node("ExpressionSystem") as ExpressionSystem
	var interaction := fixture.get_node("InteractionSystem") as InteractionSystem
	var fruit := fixture.get_node("HollowBellFruit") as HollowBellFruit
	var companion := fixture.get_node("AXiao") as AXiaoCompanion
	var head := fixture.get_node_or_null("AXiao/VisualRoot/AxiaoModel/Head") as Node3D
	var initial_head_rotation := head.rotation.z if is_instance_valid(head) else 0.0
	var fruit_offset_x := fruit.global_position.x - companion.global_position.x

	_expect(is_instance_valid(companion.get("_player")), "AXiao resolves the fixture player reference")
	_expect(is_instance_valid(companion.get("_interaction_system")) and is_instance_valid(interaction), "AXiao resolves the real InteractionSystem dependency")
	_expect((interaction.get("_registered") as Dictionary).size() == 1, "the minimal InteractionSystem registers AXiao without actor or camera dependencies")
	_expect(is_instance_valid(companion.get("_expression_system")), "AXiao resolves the fixture ExpressionSystem reference")
	_expect(is_instance_valid(companion.get("_hollow_bell_fruit")), "AXiao resolves the real hollow bell fruit reference")
	_expect(companion.get("_level_flow") == null and companion.get("_shy_shell_pod") == null and companion.get("_resonance_seed") == null and companion.get("_elastic_plant") == null, "the four non-touched companion paths remain intentionally unbound")
	_expect(absf(fruit_offset_x) > 0.1, "the fruit is positioned at a non-zero X offset from AXiao")
	_expect(is_instance_valid(head), "AXiao uses the authored production visual model head")
	if not is_instance_valid(head):
		fixture.queue_free()
		await process_frame
		return

	var observed_chimes: Array[StringName] = []
	fruit.chimed.connect(Callable(self, "_record_chime").bind(observed_chimes))
	player.global_position = fruit.global_position + Vector3(0.0, 0.0, -4.0)
	expression.pulse_released.emit(&"companion_bell_laugh_01", &"laugh", 901, "player")
	await create_timer(0.18).timeout

	_expect(fruit.get_chime_count() == 1 and observed_chimes.size() == 1, "a real laugh pulse travels through fruit activation and its chimed signal")
	_expect(
		head.rotation.z * signf(fruit_offset_x) > 0.02,
		"the real AXiao model head tilts toward the fruit's X direction"
	)

	await create_timer(1.0).timeout
	_expect(
		absf(head.rotation.z - initial_head_rotation) < 0.02,
		"the companion head returns to its baseline rotation after the reaction"
	)
	fixture.queue_free()
	await process_frame
	await create_timer(0.2).timeout


func _record_chime(token: StringName, sink: Array[StringName]) -> void:
	sink.append(token)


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
