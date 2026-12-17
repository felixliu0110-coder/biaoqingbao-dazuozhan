extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the echo forest entrance landmark")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var echo := scene.get_node_or_null("World/Encounters/EchoForest") as Node3D
	_expect(is_instance_valid(echo), "the shared chapter world contains the echo forest")
	if is_instance_valid(echo):
		var landmark := echo.get_node_or_null("EntryLandmark") as Node3D
		_expect(is_instance_valid(landmark), "the echo forest has a distinct entrance landmark")
		if is_instance_valid(landmark):
			_expect(landmark.position.distance_to(Vector3(1.1, 0.0, 4.8)) < 0.01,
				"the landmark sits at the south entrance beside the incoming village trail")
			var west := landmark.get_node_or_null("WestListeningTree") as Node3D
			var east := landmark.get_node_or_null("EastListeningTree") as Node3D
			_expect(is_instance_valid(west) and is_instance_valid(east),
				"two listening trees frame the forest entrance")
			if is_instance_valid(west) and is_instance_valid(east):
				var west_trunk := west.get_node_or_null("Trunk") as MeshInstance3D
				var east_trunk := east.get_node_or_null("Trunk") as MeshInstance3D
				_expect(is_instance_valid(west_trunk) and is_instance_valid(east_trunk),
					"both entrance trees have visible trunk silhouettes")
				if is_instance_valid(west_trunk) and is_instance_valid(east_trunk):
					var west_mesh := west_trunk.mesh as CylinderMesh
					var east_mesh := east_trunk.mesh as CylinderMesh
					var clear_width := east.position.x - west.position.x - west_mesh.bottom_radius - east_mesh.bottom_radius
					_expect(clear_width >= 3.5,
						"the entrance remains a broad walk-through opening with no narrow choke point")

					# V1: entrance trunks are solid blockers; thin branches and canopy stay visual-only.
					var west_trunk_body := west.get_node_or_null("TrunkBody") as StaticBody3D
					var east_trunk_body := east.get_node_or_null("TrunkBody") as StaticBody3D
					_expect(is_instance_valid(west_trunk_body) and is_instance_valid(east_trunk_body),
						"both entrance trunks have a solid StaticBody3D blocker")
					if is_instance_valid(west_trunk_body) and is_instance_valid(east_trunk_body):
						var west_trunk_shape := west_trunk_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
						var east_trunk_shape := east_trunk_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
						_expect(west_trunk_shape != null and west_trunk_shape.shape is CylinderShape3D,
							"west entrance trunk collision uses a CylinderShape3D")
						_expect(east_trunk_shape != null and east_trunk_shape.shape is CylinderShape3D,
							"east entrance trunk collision uses a CylinderShape3D")
					for tree in [west, east]:
						for visual_name in ["InnerBranch", "Canopy"]:
							var visual := tree.get_node_or_null(visual_name) as MeshInstance3D
							_expect(is_instance_valid(visual) and _count_collision_nodes(visual) == 0,
								"%s %s stays visual-only with no collision" % [tree.name, visual_name])
			var route := scene.get_node("World/VillageToEchoPath") as Node3D
			var final_stone := route.get_node("Stone06") as StaticBody3D
			var incoming_point := final_stone.global_position
			_expect(incoming_point.distance_to(landmark.global_position) < 2.0,
				"the landmark is visible immediately beyond the final incoming route stone")
			var echo_ground := echo.get_node("GroundMarker") as StaticBody3D
			var ground_shape := echo_ground.get_node("CollisionShape3D") as CollisionShape3D
			var ground_box := ground_shape.shape as BoxShape3D
			_expect(absf(landmark.position.z) < ground_box.size.z * 0.5,
				"the landmark remains fully within the echo forest's walkable ground footprint")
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
	print("Echo forest entrance landmark tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
