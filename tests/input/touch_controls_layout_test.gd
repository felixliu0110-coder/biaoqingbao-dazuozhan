extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _test_landscape_touch_layout()

	print("")
	print("TouchControls layout tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_landscape_touch_layout() -> void:
	var root_control := Control.new()
	root_control.name = "TouchControlsLayoutTestRoot"
	root_control.size = Vector2(915.0, 412.0)
	root.add_child(root_control)

	var adapter := Node.new()
	adapter.name = "InputAdapter"
	adapter.set_script(load("res://scripts/input/input_adapter.gd"))
	root_control.add_child(adapter)

	var router := Node.new()
	router.name = "InputRouter"
	router.set_script(load("res://scripts/input/input_router.gd"))
	router.set("adapter_path", NodePath("../InputAdapter"))
	root_control.add_child(router)

	var controls := Control.new()
	controls.name = "TouchControls"
	controls.set_script(load("res://scripts/input/touch_controls.gd"))
	controls.set("adapter_path", NodePath("../InputAdapter"))
	controls.set("router_path", NodePath("../InputRouter"))
	controls.size = root_control.size
	root_control.add_child(controls)

	await process_frame
	await process_frame

	controls.call("set_interact_available", true)

	var viewport_sizes: Array[Vector2] = [
		Vector2(915.0, 412.0),
		Vector2(844.0, 390.0),
		Vector2(640.0, 360.0),
		Vector2(1280.0, 720.0),
		Vector2(800.0, 600.0), # 4:3 landscape
		Vector2(1024.0, 600.0), # compact 16:9-ish tablet/window
		Vector2(2340.0, 1080.0), # 19.5:9 phone landscape
		Vector2(2560.0, 1080.0), # ultrawide
	]

	for viewport_size in viewport_sizes:
		root_control.size = viewport_size
		controls.size = viewport_size
		controls.call("_layout_regions")

		var move_zone := controls.get("_move_zone") as Control
		var look_zone := controls.get("_look_zone") as Control
		var jump_zone := controls.get("_jump_zone") as Control
		var expression_zone := controls.get("_expression_zone") as Control
		var interact_zone := controls.get("_interact_zone") as Control

		var bounds := Rect2(Vector2.ZERO, viewport_size)
		var move_rect := _control_rect(move_zone)
		var look_rect := _control_rect(look_zone)
		var jump_rect := _control_rect(jump_zone)
		var expression_rect := _control_rect(expression_zone)
		var interact_rect := _control_rect(interact_zone)

		_expect(_inside(move_rect, bounds), "dynamic MOVE capture remains inside landscape viewport %s" % viewport_size)
		_expect(move_rect.position.x > 0.0 and move_rect.position.y + 0.1 >= viewport_size.y * 0.48, "dynamic MOVE capture is restricted to the inset lower-left area")
		_expect(move_rect.end.x <= viewport_size.x * 0.42, "dynamic MOVE capture never enters the right-side LOOK/action area")
		_expect(move_rect.end.x + float(controls.get("_move_radius")) <= look_rect.position.x + 0.1, "dynamic joystick visual radius stays left of LOOK")
		_expect(not controls.get("_move_visible"), "joystick stays hidden without an active MOVE pointer")
		_expect(_inside(look_rect, bounds), "look region remains inside landscape viewport %s" % viewport_size)
		_expect(_inside(jump_rect, bounds), "jump button remains inside landscape viewport %s" % viewport_size)
		_expect(_inside(expression_rect, bounds), "expression button remains inside landscape viewport %s" % viewport_size)
		_expect(_inside(interact_rect, bounds), "interaction button remains inside landscape viewport %s" % viewport_size)
		_expect(
			jump_rect.get_center().x <= viewport_size.x * 0.84
			and jump_rect.get_center().y <= viewport_size.y * 0.80
			and jump_rect.end.y <= viewport_size.y * 0.88,
			"jump button sits inward and above the bottom-right edge at %s" % viewport_size
		)
		_expect(
			expression_rect.get_center().x < jump_rect.get_center().x,
			"ability button is grouped inward from the jump button for right-thumb reach at %s" % viewport_size
		)
		_expect(minf(jump_rect.size.x, jump_rect.size.y) >= 64.0, "jump touch target remains at least 64 logical pixels at %s" % viewport_size)
		_expect(minf(expression_rect.size.x, expression_rect.size.y) >= 64.0, "ability touch target remains at least 64 logical pixels at %s" % viewport_size)
		_expect(minf(interact_rect.size.x, interact_rect.size.y) >= 64.0, "interaction touch target remains at least 64 logical pixels at %s" % viewport_size)

		_expect(
			move_rect.end.x <= look_rect.position.x,
			"dynamic MOVE capture never overlaps LOOK at %s" % viewport_size
		)
		_expect(
			not jump_rect.intersects(expression_rect),
			"jump and expression buttons keep separate hit regions at %s" % viewport_size
		)
		_expect(
			not interact_rect.intersects(jump_rect) and not interact_rect.intersects(expression_rect),
			"interaction button keeps a separate hit region at %s" % viewport_size
		)

		# Simulate Android cutout / rounded-corner safe insets in viewport-local coordinates.
		var safe_rect := Rect2(Vector2(36.0, 18.0), viewport_size - Vector2(72.0, 36.0))
		controls.call("_layout_regions", safe_rect)
		move_rect = _control_rect(move_zone)
		look_rect = _control_rect(look_zone)
		jump_rect = _control_rect(jump_zone)
		expression_rect = _control_rect(expression_zone)
		interact_rect = _control_rect(interact_zone)
		_expect(_inside(move_rect, safe_rect), "MOVE capture remains inside simulated safe area at %s" % viewport_size)
		_expect(_inside(look_rect, safe_rect), "LOOK capture remains inside simulated safe area at %s" % viewport_size)
		_expect(_inside(jump_rect, safe_rect), "jump button remains inside simulated safe area at %s" % viewport_size)
		_expect(_inside(expression_rect, safe_rect), "ability button remains inside simulated safe area at %s" % viewport_size)
		_expect(_inside(interact_rect, safe_rect), "interaction button remains inside simulated safe area at %s" % viewport_size)
		_expect(not jump_rect.intersects(expression_rect), "safe-area jump and ability hit regions remain separate at %s" % viewport_size)
		controls.call("_layout_regions")

	_expect(
		absf((controls.get("_look_zone") as Control).position.x - root_control.size.x * 0.42) < 0.01,
		"look region keeps the authored right-side boundary"
	)

	root_control.queue_free()
	await process_frame


func _control_rect(control: Control) -> Rect2:
	if not is_instance_valid(control):
		return Rect2()
	return Rect2(control.position, control.size)


func _inside(rect: Rect2, bounds: Rect2) -> bool:
	return (
		rect.position.x >= bounds.position.x
		and rect.position.y >= bounds.position.y
		and rect.end.x <= bounds.end.x
		and rect.end.y <= bounds.end.y
	)


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + message)
	else:
		_failed += 1
		push_error("FAIL: " + message)
