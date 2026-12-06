extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the wayfinding landmark")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var marker := scene.get_node_or_null("World/WayfindingMarker") as Node3D
	_expect(is_instance_valid(marker), "the shared chapter world contains one wayfinding landmark")
	if is_instance_valid(marker):
		_expect(marker.global_position.is_equal_approx(Vector3(7.5, 0.0, 4.5)),
			"the landmark is placed at the open route junction, not inside an encounter")
		var expected_parts: Array[StringName] = [
			&"Base", &"CentralSpine", &"WestSpine", &"EastSpine", &"DirectionCrossbar", &"TopMarker"
		]
		for part_name in expected_parts:
			_expect(marker.get_node_or_null(NodePath(String(part_name))) is MeshInstance3D,
				"wayfinding landmark includes %s graybox geometry" % String(part_name))
		_expect((marker.get_node("CentralSpine") as Node3D).position.y >= 2.0,
			"the central spine creates a tall silhouette visible above nearby encounter props")
		_expect(marker.get_child_count() == expected_parts.size(),
			"the landmark stays a small authored visual assembly")
		_expect(_count_collision_nodes(marker) == 0,
			"the landmark adds no collision obstruction to the shared traversal space")
	var high_platform := scene.get_node("World/HighPlatform") as Node3D
	_expect(marker.global_position.distance_to(high_platform.global_position) >= 7.0,
		"the landmark stays clear of the central jump tutorial")
	var player := scene.get_node("Player") as Node3D
	_expect(marker.global_position.distance_to(player.global_position) >= 8.0,
		"the landmark does not crowd the player spawn")
	scene.queue_free()
	await process_frame
	_finish()


func _count_collision_nodes(node: Node) -> int:
	var count := 1 if node is CollisionObject3D or node is CollisionShape3D else 0
	for child in node.get_children():
		count += _count_collision_nodes(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Chapter one wayfinding landmark tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
