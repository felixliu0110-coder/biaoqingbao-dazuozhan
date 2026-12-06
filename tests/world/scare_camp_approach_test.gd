extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/scare_camp_approach_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "scare camp approach scene loads")
	if not is_instance_valid(packed):
		_finish()
		return
	var route := packed.instantiate() as Node3D
	root.add_child(route)
	await process_frame
	var previous_position := Vector3(-2.0, 0.0, 4.0)
	for stone_name in ["Stone01", "Stone02", "Stone03", "Stone04"]:
		var stone := route.get_node_or_null(stone_name) as StaticBody3D
		_expect(is_instance_valid(stone), "%s exists along the approach" % stone_name)
		if not is_instance_valid(stone):
			continue
		_expect(stone.get_node_or_null("CollisionShape3D") is CollisionShape3D,
			"%s has physical collision" % stone_name)
		_expect(stone.get_node_or_null("MeshInstance3D") is MeshInstance3D,
			"%s has visible graybox geometry" % stone_name)
		var collision := stone.get_node("CollisionShape3D") as CollisionShape3D
		var mesh_instance := stone.get_node("MeshInstance3D") as MeshInstance3D
		var shape := collision.shape as BoxShape3D
		var mesh := mesh_instance.mesh as BoxMesh
		_expect(is_instance_valid(shape) and shape.size.y <= 0.08,
			"%s collision remains a low-profile ground marker" % stone_name)
		_expect(is_instance_valid(mesh) and mesh.size.y <= 0.08 and is_equal_approx(stone.position.y, 0.04),
			"%s visible geometry matches the flattened collision height" % stone_name)
		_expect(previous_position.distance_to(stone.position) <= 2.6,
			"%s continues the route without a large gap" % stone_name)
		previous_position = stone.position
	var camp_entrance := Vector3(-9.4, 0.0, 8.0)
	_expect(previous_position.distance_to(camp_entrance) <= 1.5,
		"the approach stones meet the camp existing entrance stones")
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Scare camp approach tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
