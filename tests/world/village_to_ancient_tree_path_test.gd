extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/village_to_ancient_tree_path_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "the village-to-ancient-tree trail scene loads")
	if not is_instance_valid(packed):
		_finish()
		return
	var route := packed.instantiate() as Node3D
	root.add_child(route)
	await process_frame
	var ribbon := route.get_node_or_null("TrailRibbon") as Node3D
	_expect(is_instance_valid(ribbon), "the transition has a continuous visual trail")
	if is_instance_valid(ribbon):
		_expect(ribbon.get_child_count() == 4, "four broad ground-level segments form the short transition")
		for index in range(4):
			var segment := ribbon.get_node_or_null("Segment%02d" % (index + 1)) as MeshInstance3D
			_expect(is_instance_valid(segment) and segment.mesh is BoxMesh,
				"segment %02d uses simple graybox geometry" % (index + 1))
			if is_instance_valid(segment):
				var mesh := segment.mesh as BoxMesh
				_expect(mesh.size.x >= 1.5 and mesh.size.z >= 1.3,
					"segment %02d is broad enough to read as a walking trail rather than a narrow jump target" % (index + 1))
				_expect(segment.position.y < 0.02 and segment.get_child_count() == 0,
					"segment %02d is ground-level and visual-only" % (index + 1))
				_expect(absf(segment.position.z + 6.15) < 0.4,
					"segment %02d follows the open corridor between the village edge and grove" % (index + 1))
	route.queue_free()
	await process_frame

	var main_scene := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_scene), "the first chapter main scene loads")
	if is_instance_valid(main_scene):
		var chapter := main_scene.instantiate() as Node3D
		root.add_child(chapter)
		await process_frame
		var integrated := chapter.get_node_or_null("World/VillageToAncientTreePath") as Node3D
		var grove := chapter.get_node_or_null("World/Encounters/AncientTreeHeartMimicEncounter") as Node3D
		_expect(is_instance_valid(integrated), "the trail is integrated into the playable chapter")
		_expect(is_instance_valid(grove), "the destination ancient grove remains in the chapter")
		if is_instance_valid(integrated) and is_instance_valid(grove):
			_expect(integrated.global_position.is_zero_approx(), "the trail uses shared chapter-ground coordinates")
			_expect(grove.position.is_equal_approx(Vector3(-9.0, 0.0, -7.0)), "the trail leads toward the authored ancient grove footprint")
		chapter.queue_free()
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
	print("Village-to-ancient-tree path tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
