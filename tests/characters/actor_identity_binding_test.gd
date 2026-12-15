extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var visual_scene := load("res://scenes/characters/a_xiao_visual.tscn") as PackedScene
	_expect(is_instance_valid(visual_scene), "shared A-Xiao visual scene loads")
	if not is_instance_valid(visual_scene):
		_finish()
		return
	var visual_instance := visual_scene.instantiate()
	_expect(visual_instance.get_node_or_null("NameLabel") == null,
		"shared visual resource contains no fixed identity NameLabel")
	visual_instance.free()

	var graybox_packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(graybox_packed), "first encounter graybox loads")
	if not is_instance_valid(graybox_packed):
		_finish()
		return
	var graybox := graybox_packed.instantiate()
	root.add_child(graybox)
	await process_frame

	var player := graybox.get_node("Player") as Node
	var axiao := graybox.get_node("AXiao") as Node
	_assert_actor_id(player, "player", "graybox Player")
	_assert_actor_id(axiao, "axiao", "graybox AXiao")
	_expect(player.get_meta("actor_id") != axiao.get_meta("actor_id"),
		"Player and AXiao identities remain distinct despite sharing one visual resource")

	var player_model := player.get_node("VisualRoot/AxiaoModel") as Node
	var axiao_model := axiao.get_node("VisualRoot/AxiaoModel") as Node
	_expect(player_model.scene_file_path == axiao_model.scene_file_path
		and player_model.scene_file_path.ends_with("a_xiao_visual.tscn"),
		"Player and AXiao instantiate the same reusable visual scene")
	var player_label := player.get_node("VisualRoot/NameLabel") as Label3D
	var axiao_label := axiao.get_node("VisualRoot/NameLabel") as Label3D
	_expect(player_label.text == "旅者", "Player name label is scene-owned and displays 旅者")
	_expect(axiao_label.text == "阿笑", "AXiao name label is scene-owned and displays 阿笑")

	player_label.visible = false
	_expect(player.has_meta("actor_id") and player.get_meta("actor_id") == "player",
		"hiding Player name label does not change root identity")
	player_label.text = axiao_label.text
	_expect(player.get_meta("actor_id") == "player" and axiao.get_meta("actor_id") == "axiao",
		"identical name-label text does not merge actor identities")
	var speech_bubble := axiao.get_node("SpeechBubble") as Label3D
	_expect(is_instance_valid(speech_bubble) and not speech_bubble.visible,
		"AXiao SpeechBubble remains present and initially hidden")
	_expect(speech_bubble != axiao_label,
		"AXiao SpeechBubble remains separate from the identity name label")

	var removed_model := player_model
	removed_model.get_parent().remove_child(removed_model)
	removed_model.free()
	var replacement_visual := Node3D.new()
	replacement_visual.name = "ReplacementVisual"
	player.get_node("VisualRoot").add_child(replacement_visual)
	_expect(player.has_meta("actor_id") and player.get_meta("actor_id") == "player",
		"replacing the visual child does not change Player root identity")

	graybox.queue_free()
	await process_frame

	var playground_packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(is_instance_valid(playground_packed), "resonance playground loads")
	if not is_instance_valid(playground_packed):
		_finish()
		return
	var playground := playground_packed.instantiate()
	root.add_child(playground)
	await process_frame
	var playground_player := playground.get_node("Player") as Node
	_assert_actor_id(playground_player, "player", "playground Player")
	var playground_label := playground_player.get_node("VisualRoot/NameLabel") as Label3D
	_expect(playground_label.text == "旅者",
		"playground Player name label is scene-owned and displays 旅者")
	playground.queue_free()
	await process_frame
	_finish()


func _assert_actor_id(actor: Node, expected: String, description: String) -> void:
	_expect(actor.has_meta("actor_id"), description + " has actor_id metadata")
	if not actor.has_meta("actor_id"):
		return
	var actor_id: Variant = actor.get_meta("actor_id")
	_expect(typeof(actor_id) == TYPE_STRING, description + " actor_id metadata is a String")
	_expect(actor_id == expected, description + " actor_id equals " + expected)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Actor identity binding tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
