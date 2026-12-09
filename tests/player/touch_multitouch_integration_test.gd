extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(is_instance_valid(packed), "independent resonance playground loads for touch integration")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	var adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	var router := scene.get_node("InputSystem/InputRouter") as InputRouter
	var player := scene.get_node("Player") as CharacterBody3D
	var motor := player.get_node("CharacterMotor") as CharacterMotor
	var camera := player.get_node("CameraRig/CameraController") as CameraController
	var controls := scene.get_node("HUD/TouchControls") as TouchControls
	_expect(is_instance_valid(adapter) and is_instance_valid(router), "scene wires InputAdapter to InputRouter")
	_expect(is_instance_valid(controls), "scene exposes the real TouchControls regions")
	if not is_instance_valid(adapter) or not is_instance_valid(router) or not is_instance_valid(controls):
		scene.queue_free()
		await process_frame
		_finish()
		return

	controls.call("_layout_regions")
	var move_zone := controls.get("_move_zone") as Control
	var look_zone := controls.get("_look_zone") as Control
	var viewport_size := get_root().get_visible_rect().size
	var move_center := move_zone.get_global_transform_with_canvas() * (move_zone.size * 0.5)
	var look_start := look_zone.get_global_transform_with_canvas() * Vector2(look_zone.size.x * 0.42, look_zone.size.y * 0.30)
	var look_position := look_zone.get_global_transform_with_canvas() * Vector2(look_zone.size.x * 0.55, look_zone.size.y * 0.30)
	var move_radius := float(controls.get("_move_radius"))
	print("DEBUG viewport=", viewport_size, " touch_size=", controls.size, " move_rect=", move_zone.position, "/", move_zone.size, " move_visible=", move_zone.is_visible_in_tree(), " move_center=", move_center, " look_rect=", look_zone.position, "/", look_zone.size, " look_pos=", look_position, " regions=", adapter._regions.size(), " move_hit=", adapter._find_region(move_center), " look_hit=", adapter._find_region(look_position))
	var yaw_before := camera.global_rotation.y

	var move_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 201)
	var look_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 202)
	adapter._begin_pointer(move_key, 201, InputIntent.Source.TOUCH, 0, move_center)
	_expect(
		adapter._pointers.has(move_key)
		and int(adapter._pointers[move_key].get("action", -1)) == InputIntent.Action.MOVE,
		"left touch is captured by the dynamic MOVE region"
	)

	adapter._begin_pointer(look_key, 202, InputIntent.Source.TOUCH, 0, look_position)
	_expect(
		adapter._pointers.has(look_key)
		and int(adapter._pointers[look_key].get("action", -1)) == InputIntent.Action.LOOK,
		"independent right touch is captured by the LOOK region"
	)

	var move_drag := InputEventScreenDrag.new()
	move_drag.device = 0
	move_drag.index = 201
	move_drag.position = move_center + Vector2(move_radius * 0.72, 0.0)
	move_drag.screen_relative = Vector2(move_radius * 0.72, 0.0)
	adapter._handle_screen_drag(move_drag)

	var look_delta := Vector2(viewport_size.x * 0.18, 0.0)
	var look_drag := InputEventScreenDrag.new()
	look_drag.device = 0
	look_drag.index = 202
	look_drag.position = look_position + look_delta
	look_drag.screen_relative = look_delta
	adapter._handle_screen_drag(look_drag)

	for _frame in range(8):
		await process_frame
		await physics_frame

	var yaw_after := camera.global_rotation.y
	var requested_velocity := motor.get_requested_horizontal_velocity()
	var horizontal_velocity := Vector2(
		motor.get_snapshot().velocity_snapshot.x,
		motor.get_snapshot().velocity_snapshot.z
	).length()

	_expect(
		absf(wrapf(yaw_after - yaw_before, -PI, PI)) > deg_to_rad(2.0),
		"right-side touch drag rotates the freely controlled camera"
	)
	_expect(
		requested_velocity.length() > 0.1 and horizontal_velocity > 0.1,
		"left-side movement remains active while the right-side camera is rotating"
	)
	_expect(
		int(adapter._pointers[move_key].get("action", -1)) == InputIntent.Action.MOVE
		and int(adapter._pointers[look_key].get("action", -1)) == InputIntent.Action.LOOK,
		"both physical touch owners retain their original actions throughout the simultaneous gesture"
	)

	adapter._finish_pointer(move_key, InputIntent.Phase.END)
	adapter._finish_pointer(look_key, InputIntent.Phase.END)
	_expect(not adapter._pointers.has(move_key) and not adapter._pointers.has(look_key), "both touch owners release cleanly")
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
	print("Touch multi-touch integration tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
