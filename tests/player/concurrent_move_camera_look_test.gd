extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter loads for concurrent movement and camera input")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await physics_frame
	var router := scene.get_node("InputSystem/InputRouter") as InputRouter
	var player := scene.get_node("Player") as CharacterBody3D
	var motor := player.get_node("CharacterMotor") as CharacterMotor
	var camera := player.get_node("CameraRig/CameraController") as CameraController
	var yaw_before := camera.global_rotation.y
	var move := InputIntent.new(
		InputIntent.Action.MOVE,
		InputIntent.Phase.UPDATE,
		Vector2(0.0, -1.0),
		1,
		InputIntent.Source.TOUCH,
		0,
		101,
		Time.get_ticks_usec()
	)
	var look := InputIntent.new(
		InputIntent.Action.LOOK,
		InputIntent.Phase.UPDATE,
		Vector2(0.22, 0.0),
		2,
		InputIntent.Source.TOUCH,
		0,
		102,
		Time.get_ticks_usec()
	)
	router._on_intent_emitted(move)
	_expect(router._latest_move.is_equal_approx(Vector2(0.0, -1.0)), "MOVE intent is retained before LOOK begins")
	router._on_intent_emitted(look)
	for index in range(10):
		await process_frame
		await physics_frame
	var yaw_after := camera.global_rotation.y
	var requested_velocity := motor.get_requested_horizontal_velocity()
	print("DEBUG concurrent input: move=%s requested=%s snapshot=%s locked=%s position=%s" % [router._latest_move, requested_velocity, motor.get_snapshot().velocity_snapshot, motor.get_snapshot().motion_locked, player.global_position])
	var horizontal_speed := Vector2(
		motor.get_snapshot().velocity_snapshot.x,
		motor.get_snapshot().velocity_snapshot.z
	).length()
	_expect(absf(wrapf(yaw_after - yaw_before, -PI, PI)) > deg_to_rad(2.0),
		"right-side LOOK rotates the free camera while MOVE is held")
	_expect(requested_velocity.length() > 0.1 and horizontal_speed > 0.1,
		"left-side MOVE continues driving the player during camera rotation")
	_expect(router._latest_move.is_equal_approx(Vector2(0.0, -1.0)),
		"camera look updates do not clear or replace the active movement vector")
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
	print("Concurrent move and camera look tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
