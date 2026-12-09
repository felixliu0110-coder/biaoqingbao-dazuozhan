extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the spawn-to-village route")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var path := scene.get_node_or_null("World/SpawnToVillagePath") as Node3D
	_expect(is_instance_valid(path), "the chapter world includes a dedicated spawn-to-village path")
	var player := scene.get_node("Player") as Node3D
	var previous := player.global_position
	if is_instance_valid(path):
		for index in range(1, 5):
			var stone := path.get_node_or_null("Stone%02d" % index) as StaticBody3D
			_expect(is_instance_valid(stone), "spawn-to-village stone %02d exists" % index)
			if not is_instance_valid(stone):
				continue
			_expect(stone.get_node_or_null("CollisionShape3D") is CollisionShape3D,
				"spawn-to-village stone %02d has collision" % index)
			_expect(stone.get_node_or_null("MeshInstance3D") is MeshInstance3D,
				"spawn-to-village stone %02d has visible graybox geometry" % index)
			_expect(previous.distance_to(stone.global_position) <= 2.0,
				"spawn-to-village stone %02d is reachable from the previous route point" % index)
			previous = stone.global_position
	for index in range(1, 5):
			var stone := path.get_node("Stone%02d" % index) as StaticBody3D
			var shape := stone.get_node("CollisionShape3D") as CollisionShape3D
			var box := shape.shape as BoxShape3D
			_expect(box.size.y <= 0.08 and absf(stone.position.y - 0.04) < 0.001,
				"spawn-to-village stone %02d stays flush with the ground rather than becoming a raised obstacle" % index)
	var village := scene.get_node("World/Encounters/ForestVillagePrematureResponse") as Node3D
	var village_ground := village.get_node("Ground") as StaticBody3D
	_expect(previous.x >= village_ground.global_position.x - 9.0 - 0.9,
		"the final stone overlaps the western edge of the village ground footprint")
	_expect(absf(previous.z - village_ground.global_position.z) <= 3.0,
		"the final stone enters the village ground's northern approach")
	var camp_path := scene.get_node("World/ScareCampApproach") as Node3D
	_expect(is_instance_valid(camp_path), "the spawn route leaves the existing scare camp approach intact")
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
	print("Spawn to village route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
