extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with a village exit threshold")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var threshold := scene.get_node_or_null("World/VillageExitThreshold") as Node3D
	_expect(is_instance_valid(threshold), "the shared world contains a distinct village-to-echo threshold")
	if is_instance_valid(threshold):
		var strip := threshold.get_node_or_null("BoundaryStrip") as MeshInstance3D
		var west_post := threshold.get_node_or_null("WestPost") as MeshInstance3D
		var east_post := threshold.get_node_or_null("EastPost") as MeshInstance3D
		var lintel := threshold.get_node_or_null("Lintel") as MeshInstance3D
		_expect(is_instance_valid(strip) and is_instance_valid(west_post) and is_instance_valid(east_post) and is_instance_valid(lintel),
			"the threshold has a ground boundary strip, two posts and a top lintel")
		if is_instance_valid(strip) and is_instance_valid(west_post) and is_instance_valid(east_post) and is_instance_valid(lintel):
			var strip_mesh := strip.mesh as BoxMesh
			var lintel_mesh := lintel.mesh as BoxMesh
			_expect(strip_mesh != null and strip_mesh.size.x >= 4.0 and strip_mesh.size.z <= 0.3,
				"the boundary strip reads as a crossing line rather than a raised platform")
			_expect(lintel_mesh != null and lintel_mesh.size.x >= 4.0,
				"the lintel visually joins both sides of the village exit")
			_expect(absf(west_post.position.z - 3.0) < 0.01 and absf(east_post.position.z - 3.0) < 0.01,
				"both posts sit on the southern edge of the village ground footprint")
			var clear_width := east_post.position.x - west_post.position.x - 0.36
			_expect(clear_width >= 3.2,
				"the walk-through opening stays wide enough for unrestricted player movement")
		_expect(_count_collision_nodes(threshold) == 0,
			"the threshold is visual-only and cannot snag the player or block the route")
		var route := scene.get_node("World/VillageToEchoPath") as Node3D
		var segment_two := route.get_node("TrailRibbon/Segment02") as Node3D
		var segment_three := route.get_node("TrailRibbon/Segment03") as Node3D
		var crossing_midpoint := (segment_two.global_position + segment_three.global_position) * 0.5
		_expect(threshold.global_position.distance_to(crossing_midpoint) < 5.0,
			"the threshold is placed beside the actual village-to-echo walking trail")
	var village := scene.get_node("World/Encounters/ForestVillagePrematureResponse") as Node3D
	var village_ground := village.get_node("VillageGround/MeshInstance3D") as MeshInstance3D
	var ground_mesh := village_ground.mesh as BoxMesh
	_expect(ground_mesh != null and absf(village.global_position.z + 3.0 + ground_mesh.size.z * 0.5 - 3.0) < 0.01,
		"the threshold aligns with the visible southern boundary of the village")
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
	print("Village exit threshold tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
