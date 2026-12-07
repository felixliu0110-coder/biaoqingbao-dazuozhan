extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/echo_to_scare_camp_path_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "echo-to-scare-camp transition route loads")
	if not is_instance_valid(packed):
		_finish()
		return
	var route := packed.instantiate() as Node3D
	root.add_child(route)
	await process_frame
	_expect(route.get_child_count() == 7, "six physical stones and one visual trail form a readable transition")
	var ribbon := route.get_node_or_null("TrailRibbon") as Node3D
	_expect(is_instance_valid(ribbon), "continuous visual trail is present between the stones")
	if is_instance_valid(ribbon):
		_expect(ribbon.get_child_count() == 5, "five ground-level ribbon segments bridge all six stones")
		for segment_index in range(5):
			var segment := ribbon.get_node("Segment%02d" % (segment_index + 1)) as MeshInstance3D
			_expect(is_instance_valid(segment) and segment.mesh is BoxMesh,
				"trail segment %02d uses simple graybox geometry" % (segment_index + 1))
			if is_instance_valid(segment):
				_expect(segment.position.y < 0.02 and segment.get_child_count() == 0,
					"trail segment %02d stays visual-only and flush with the ground" % (segment_index + 1))
				var from_stone := route.get_node("Stone%02d" % (segment_index + 1)) as Node3D
				var to_stone := route.get_node("Stone%02d" % (segment_index + 2)) as Node3D
				var route_delta: Vector3 = to_stone.position - from_stone.position
				var expected_yaw := atan2(route_delta.x, route_delta.z)
				_expect(absf(wrapf(segment.rotation.y - expected_yaw, -PI, PI)) < 0.12,
					"trail segment %02d is authored along the actual route direction rather than crossing it" % (segment_index + 1))
	var previous_position := Vector3.ZERO
	for index in range(6):
		var stone := route.get_node("Stone%02d" % (index + 1)) as StaticBody3D
		_expect(is_instance_valid(stone), "route stone %02d exists as a physical body" % (index + 1))
		if not is_instance_valid(stone):
			continue
		var collision := stone.get_node("CollisionShape3D") as CollisionShape3D
		var mesh_instance := stone.get_node("MeshInstance3D") as MeshInstance3D
		var shape := collision.shape as BoxShape3D
		var mesh := mesh_instance.mesh as BoxMesh
		_expect(shape.size.y <= 0.08 and mesh.size.y <= 0.08,
			"route stone %02d keeps matching low-profile collision and visible geometry" % (index + 1))
		_expect(collision.rotation.is_zero_approx() and mesh_instance.rotation.is_zero_approx(),
			"route stone %02d keeps mesh and collision aligned under the shared body transform" % (index + 1))
		_expect(absf(stone.rotation.y) > 0.1,
			"route stone %02d applies its authored heading to both the visible mesh and physical footprint" % (index + 1))
		_expect(absf(stone.position.y - 0.04) < 0.001,
			"route stone %02d sits flush with the chapter ground" % (index + 1))
		if index > 0:
			_expect(previous_position.distance_to(stone.position) <= 2.2,
				"route gap before stone %02d remains comfortably traversable" % (index + 1))
		previous_position = stone.position
	var first := route.get_node("Stone01") as Node3D
	var last := route.get_node("Stone06") as Node3D
	_expect(first.global_position.distance_to(Vector3(4.0, 0.0, 12.4)) <= 1.1,
		"the route begins beside the echo forest western edge")
	_expect(last.global_position.distance_to(Vector3(-3.8, 0.0, 4.7)) <= 0.6,
		"the route ends beside the existing scare-camp approach")
	route.queue_free()
	await process_frame

	var main_scene := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_scene), "first chapter main scene loads with the new route dependency")
	if is_instance_valid(main_scene):
		var chapter := main_scene.instantiate() as Node3D
		root.add_child(chapter)
		await process_frame
		var integrated_route := chapter.get_node_or_null("World/EchoToScareCampPath") as Node3D
		_expect(is_instance_valid(integrated_route), "echo-to-scare-camp route is integrated into the playable chapter")
		if is_instance_valid(integrated_route):
			_expect(integrated_route.global_position.distance_to(Vector3.ZERO) < 0.01,
				"transition route coordinates align with the shared chapter ground")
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
	print("Echo-to-scare-camp route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
