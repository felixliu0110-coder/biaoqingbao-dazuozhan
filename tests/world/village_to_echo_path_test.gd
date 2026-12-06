extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the village-to-echo route")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var path := scene.get_node_or_null("World/VillageToEchoPath") as Node3D
	_expect(is_instance_valid(path), "the chapter world includes a dedicated village-to-echo path")
	if is_instance_valid(path):
		var previous := Vector3(11.2, 0.0, -2.6)
		for index in range(1, 7):
			var stone := path.get_node_or_null("Stone%02d" % index) as StaticBody3D
			_expect(is_instance_valid(stone), "transition stone %02d exists" % index)
			if not is_instance_valid(stone):
				continue
			_expect(stone.get_node_or_null("CollisionShape3D") is CollisionShape3D,
				"transition stone %02d has collision" % index)
			_expect(stone.get_node_or_null("MeshInstance3D") is MeshInstance3D,
				"transition stone %02d has visible graybox geometry" % index)
			_expect(previous.distance_to(stone.global_position) <= 3.0,
				"transition stone %02d continues the walking route" % index)
			previous = stone.global_position
		for index in range(1, 7):
			var stone := path.get_node("Stone%02d" % index) as StaticBody3D
			var shape := stone.get_node("CollisionShape3D") as CollisionShape3D
			var box := shape.shape as BoxShape3D
			var mesh_instance := stone.get_node("MeshInstance3D") as MeshInstance3D
			var mesh := mesh_instance.mesh as BoxMesh
			_expect(box.size.y <= 0.08 and mesh.size.y <= 0.08 and absf(stone.position.y - 0.04) < 0.001,
				"transition stone %02d stays low-profile and does not create a raised step" % index)
		var ribbon := path.get_node_or_null("TrailRibbon") as Node3D
		_expect(is_instance_valid(ribbon), "village-to-echo route has a continuous ground-level trail ribbon")
		if is_instance_valid(ribbon):
			for index in range(1, 8):
				var segment := ribbon.get_node_or_null("Segment%02d" % index) as MeshInstance3D
				_expect(is_instance_valid(segment), "trail ribbon segment %02d exists" % index)
				if is_instance_valid(segment):
					_expect(segment.mesh is BoxMesh, "trail ribbon segment %02d uses graybox mesh geometry" % index)
					_expect(segment.get_child_count() == 0, "trail ribbon segment %02d is visual-only and adds no collision" % index)
					if index >= 2 and index <= 6:
						_expect(segment.scale.z > 0.9, "trail ribbon segment %02d spans the full gap to the next route marker" % index)
		var echo_entry := Vector3(11.5, 0.0, 14.2)
		_expect(previous.distance_to(echo_entry) <= 1.0,
			"the final stone reaches the south entrance area of the echo forest")
	var village := scene.get_node("World/Encounters/ForestVillagePrematureResponse") as Node3D
	var village_exit := village.get_node("VillageExit/Marker") as Marker3D
	_expect(village_exit.global_position.distance_to(Vector3(11.2, 0.0, -2.6)) < 0.1,
		"the path starts beside the village's authored exit marker")
	var echo := scene.get_node("World/Encounters/EchoForest") as Node3D
	_expect(echo.global_position.distance_to(Vector3(10.0, 0.0, 10.0)) < 0.1,
		"the route reaches the existing echo forest region without moving it")
	scene.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Village to echo route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
