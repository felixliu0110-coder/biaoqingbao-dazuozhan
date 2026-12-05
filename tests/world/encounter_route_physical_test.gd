extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(host_scene), "player runtime lab loads for physical route test")
	if not is_instance_valid(host_scene):
		quit(1)
		return
	var host := host_scene.instantiate()
	root.add_child(host)
	await process_frame
	await physics_frame

	# Remove the lab floor so the encounter's authored platform is the only possible support.
	host.get_node("World/Floor").queue_free()
	host.get_node("World/TetherAnchor").queue_free()
	await process_frame

	var encounter_scene := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	var encounter := encounter_scene.instantiate()
	host.add_child(encounter)
	await process_frame
	var player := host.get_node("Player") as CharacterBody3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	var resolver := host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := host.get_node("TetherSessionController") as TetherSessionController
	var controller := encounter.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var direct_platform := encounter.get_node("Geometry/DirectApproach") as StaticBody3D

	player.global_position = Vector3(0.0, 0.6, -4.6)
	player.force_update_transform()
	for index in range(12):
		await physics_frame
	var grounded_snapshot := motor.get_snapshot()
	print("Physical route floor collider actual=%d expected=%d position=%s" % [grounded_snapshot.floor_collider_id, direct_platform.get_instance_id(), player.global_position])
	_expect(grounded_snapshot.grounded, "player physically settles on the encounter's direct approach")
	_expect(grounded_snapshot.floor_collider_id == direct_platform.get_instance_id(), "Motor reports DirectApproach as the actual floor collider")

	_expect(controller.bind_runtime(tether, resolver, player, motor), "encounter binds the real player Motor for physical route sampling")
	var run_id := controller.begin_run()
	_expect(not run_id.is_empty(), "physical route run begins")
	for index in range(4):
		await physics_frame
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	for index in range(30):
		await physics_frame
		if controller.get_selected_route_id() == &"direct_bridge":
			break
	motor.stop_horizontal_motion()
	_expect(controller.get_selected_route_id() == &"direct_bridge", "real CharacterMotor movement crosses direct_entry and selects direct_bridge")
	_expect(motor.get_snapshot().floor_collider_id == direct_platform.get_instance_id(), "route selection remains supported by the authored direct platform")
	controller.abort_run(&"physical_route_test_cleanup")

	host.free()
	print("")
	print("Encounter route physical tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
