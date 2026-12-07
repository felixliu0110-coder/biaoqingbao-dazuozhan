extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/echo_forest_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "the echo forest scene loads for exploration-route validation")
	if not is_instance_valid(packed):
		_finish()
		return
	var encounter := packed.instantiate() as Node3D
	root.add_child(encounter)
	await process_frame
	var path := encounter.get_node_or_null("HollowApproachPath") as Node3D
	var echo_view := encounter.get_node_or_null("ObservationPoints/EchoViewpoint") as Node3D
	var hollow_view := encounter.get_node_or_null("ObservationPoints/HollowViewpoint") as Node3D
	var hollow := encounter.get_node_or_null("WrongHollow") as Node3D
	var ground := encounter.get_node_or_null("GroundMarker/CollisionShape3D") as CollisionShape3D
	_expect(is_instance_valid(path) and is_instance_valid(echo_view) and is_instance_valid(hollow_view),
		"the delayed-echo viewpoint, hollow viewpoint, and connecting path all exist")
	if is_instance_valid(path) and is_instance_valid(echo_view) and is_instance_valid(hollow_view):
		var stones := path.get_children()
		_expect(stones.size() == 5, "five low-profile stones form the hollow approach")
		var previous := echo_view.global_position
		var max_gap := 0.0
		for stone_node in stones:
			var stone := stone_node as MeshInstance3D
			_expect(is_instance_valid(stone) and stone.mesh is BoxMesh,
				"each approach marker is a simple visible graybox stone")
			if not is_instance_valid(stone):
				continue
			max_gap = maxf(max_gap, previous.distance_to(stone.global_position))
			previous = stone.global_position
			_expect(stone.position.y >= 0.0 and stone.position.y <= 0.12,
				"approach stones remain nearly flush with the forest floor")
		max_gap = maxf(max_gap, previous.distance_to(hollow_view.global_position))
		_expect(max_gap <= 2.1,
			"the approach has no large visual gaps between the delayed-echo and hollow observation points")
		var box := ground.shape as BoxShape3D
		for stone_node in stones:
			var stone := stone_node as MeshInstance3D
			_expect(absf(stone.position.x) < box.size.x * 0.5 and absf(stone.position.z) < box.size.z * 0.5,
				"every stone remains inside the walkable forest platform footprint")
		_expect(_count_collision_nodes(path) == 0,
			"the approach path is visual-only and cannot interfere with movement or jumping")
		if is_instance_valid(hollow):
			var trunk := hollow.get_node_or_null("Trunk") as MeshInstance3D
			if is_instance_valid(trunk):
				for stone_node in stones:
					var stone := stone_node as Node3D
					_expect(Vector2(stone.global_position.x - hollow.global_position.x,
						stone.global_position.z - hollow.global_position.z).length() > 0.9,
						"the path routes around the hollow tree instead of crossing its trunk")
	encounter.queue_free()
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
	print("Echo forest exploration route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
