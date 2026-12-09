extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the spawn-to-gorge route")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var path := scene.get_node_or_null("World/SpawnToGorgePath") as Node3D
	_expect(is_instance_valid(path), "the chapter world includes a dedicated spawn-to-gorge path")
	var player := scene.get_node("Player") as Node3D
	var previous := player.global_position
	if is_instance_valid(path):
		for index in range(1, 9):
			var stone := path.get_node_or_null("Stone%02d" % index) as StaticBody3D
			_expect(is_instance_valid(stone), "spawn-to-gorge stone %02d exists" % index)
			if not is_instance_valid(stone):
				continue
			_expect(stone.get_node_or_null("CollisionShape3D") is CollisionShape3D,
				"spawn-to-gorge stone %02d has collision" % index)
			_expect(stone.get_node_or_null("MeshInstance3D") is MeshInstance3D,
				"spawn-to-gorge stone %02d has visible graybox geometry" % index)
			_expect(previous.distance_to(stone.global_position) <= 3.0,
				"spawn-to-gorge stone %02d continues the route" % index)
			previous = stone.global_position
	for index in range(1, 9):
			var stone := path.get_node("Stone%02d" % index) as StaticBody3D
			var shape := stone.get_node("CollisionShape3D") as CollisionShape3D
			var box := shape.shape as BoxShape3D
			var mesh_instance := stone.get_node("MeshInstance3D") as MeshInstance3D
			var mesh := mesh_instance.mesh as BoxMesh
			_expect(box.size.y <= 0.08 and mesh.size.y <= 0.08 and absf(stone.position.y - 0.04) < 0.001,
				"spawn-to-gorge stone %02d stays a low-profile guide rather than a raised obstacle" % index)
	var gorge := scene.get_node("World/Encounters/LittleTimidRootGorge") as Node3D
	var safe_ground := gorge.get_node("Geometry/StartSafeGround") as StaticBody3D
	_expect(previous.distance_to(safe_ground.global_position) <= 3.2,
		"the final route stone reaches the gorge's start safe ground")
	_expect(safe_ground.global_position.z + 4.0 >= -15.0,
		"the gorge safe ground overlaps the edge of the main chapter ground")
	var high_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	_expect(path.get_node("Stone04").global_position.x > high_platform.global_position.x + 1.4,
		"the route skirts the east side of the central high platform")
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
	print("Spawn to gorge route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
