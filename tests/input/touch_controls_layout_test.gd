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

	# INTERACT is intentionally enabled: without it the region is unregistered
	# and hidden, so its geometry cannot be meaningfully asserted.
	controls.call("set_interact_available", true)
	var interact_region_id := int(controls.get("_interact_region_id"))
	_expect(interact_region_id > 0, "set_interact_available(true) registers INTERACT")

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
		await process_frame

		_assert_layout(controls, viewport_size, Rect2(Vector2.ZERO, viewport_size), "viewport %s" % viewport_size)

		# Simulate Android cutout / rounded-corner safe insets in viewport-local coordinates.
		var safe_rect := Rect2(Vector2(36.0, 18.0), viewport_size - Vector2(72.0, 36.0))
		controls.call("_layout_regions", safe_rect)
		_assert_layout(controls, viewport_size, safe_rect, "safe area %s" % viewport_size)

		# TETHER is an independently registered region. Assert its registration
		# before inspecting geometry, then verify unregister + hidden on disable.
		controls.call("set_tether_mode", true)
		await process_frame
		var tether_region_id := int(controls.get("_tether_region_id"))
		var tether_zone := controls.get("_tether_zone") as Control
		_expect(tether_region_id > 0, "TETHER registers before geometry inspection at %s" % viewport_size)
		_expect(is_instance_valid(tether_zone) and tether_zone.visible, "registered TETHER region is visible at %s" % viewport_size)
		if is_instance_valid(tether_zone):
			_expect(_inside(_control_rect(tether_zone), safe_rect), "TETHER remains inside safe area while registered at %s" % viewport_size)
		controls.call("set_tether_mode", false)
		_expect(int(controls.get("_tether_region_id")) == 0, "TETHER unregister clears region id at %s" % viewport_size)
		_expect(not tether_zone.visible, "TETHER unregister hides region at %s" % viewport_size)

		# Restore full-viewport layout before the next matrix case.
		controls.call("_layout_regions")

	root_control.queue_free()
	await process_frame


func _assert_layout(controls: Control, viewport_size: Vector2, bounds: Rect2, context: String) -> void:
	var move_zone := controls.get("_move_zone") as Control
	var look_zone := controls.get("_look_zone") as Control
	var jump_zone := controls.get("_jump_zone") as Control
	var entry_button := controls.get("_expression_entry_button") as Control
	var release_zone := controls.get("_release_zone") as Control
	var laugh_option := controls.get("_laugh_option_button") as Control
	var skeptic_option := controls.get("_skeptic_option_button") as Control
	var tether_zone := controls.get("_tether_zone") as Control
	var interact_zone := controls.get("_interact_zone") as Control

	var move_rect := _control_rect(move_zone)
	var look_rect := _control_rect(look_zone)
	var jump_rect := _control_rect(jump_zone)
	var entry_rect := _control_rect(entry_button)
	var release_rect := _control_rect(release_zone)
	var laugh_rect := _control_rect(laugh_option)
	var skeptic_rect := _control_rect(skeptic_option)
	var tether_rect := _control_rect(tether_zone)
	var interact_rect := _control_rect(interact_zone)

	_expect(_inside(move_rect, bounds), "MOVE capture remains inside %s" % context)
	_expect(move_rect.position.x >= bounds.position.x and move_rect.position.y >= bounds.position.y + bounds.size.y * 0.48 - 0.1, "MOVE capture stays in lower-left inset area at %s" % context)
	_expect(move_rect.end.x <= bounds.position.x + bounds.size.x * 0.42 + 0.1, "MOVE capture stays left of LOOK/action area at %s" % context)
	_expect(move_rect.end.x + float(controls.get("_move_radius")) <= look_rect.position.x + 0.1, "MOVE visual radius stays left of LOOK at %s" % context)
	_expect(not controls.get("_move_visible"), "MOVE joystick visual stays hidden without an active pointer at %s" % context)
	_expect(_inside(look_rect, bounds), "LOOK capture remains inside %s" % context)
	var cluster_top := minf(entry_rect.position.y, minf(tether_rect.position.y, interact_rect.position.y))
	_expect(cluster_top >= look_rect.end.y - 0.1, "action cluster stays below LOOK at %s" % context)
	_expect(look_rect.size.y >= bounds.size.y * 0.30 - 0.1, "LOOK keeps a usable drag strip at %s" % context)

	_expect(_inside(jump_rect, bounds), "JUMP button remains inside %s" % context)
	_expect(_inside(entry_rect, bounds), "entry button remains inside %s" % context)
	_expect(_inside(release_rect, bounds), "release region remains inside %s" % context)
	_expect(_inside(tether_rect, bounds), "TETHER button remains inside %s" % context)
	_expect(_inside(interact_rect, bounds), "INTERACT button remains inside %s" % context)

	# Closed menu: JUMP anchors the bottom-right corner as the largest
	# target; release and the expression entry arc up-left from it, TETHER
	# takes the slot above release, INTERACT sits left of the entry. The
	# two expression options are hidden and reuse the entry/release slots.
	_expect(not entry_button.visible and not release_zone.visible, "direct actions hide entry and release at %s" % context)
	_expect(laugh_option.visible and skeptic_option.visible, "laugh and skeptic are always visible direct actions at %s" % context)
	_expect(entry_rect.get_center().x < release_rect.get_center().x, "entry arcs left of release at %s" % context)
	_expect(entry_rect.get_center().y < release_rect.get_center().y, "entry arcs above release at %s" % context)
	_expect(release_rect.get_center().x < jump_rect.get_center().x, "release sits left of JUMP at %s" % context)
	_expect(release_rect.get_center().y < jump_rect.get_center().y, "release sits above JUMP center at %s" % context)
	_expect(tether_rect.get_center().y < release_rect.get_center().y, "TETHER takes the slot above release at %s" % context)
	_expect(interact_rect.get_center().x < entry_rect.get_center().x, "INTERACT sits left of entry at %s" % context)
	_expect(jump_rect.size.x > release_rect.size.x, "JUMP is the largest action target at %s" % context)
	_expect(jump_rect.end.x > release_rect.end.x and jump_rect.end.y > release_rect.end.y, "JUMP anchors the bottom-right corner at %s" % context)

	# Open the menu: options occupy the same two columns, entry and release hide.
	controls.call("_on_expression_entry_pressed")
	_expect(not entry_button.visible and not release_zone.visible, "open menu hides entry and release at %s" % context)
	_expect(laugh_option.visible and skeptic_option.visible, "open menu shows both expression options at %s" % context)
	_expect(_inside(laugh_rect, bounds), "laugh option remains inside %s" % context)
	_expect(_inside(skeptic_rect, bounds), "skeptic option remains inside %s" % context)
	_expect(laugh_rect.get_center().x < skeptic_rect.get_center().x, "laugh occupies upper-left column before skeptic at %s" % context)
	_expect(
		laugh_rect.position == entry_rect.position and laugh_rect.size == entry_rect.size,
		"laugh option reuses the entry slot at %s" % context
	)
	_expect(
		skeptic_rect.position == release_rect.position and skeptic_rect.size == release_rect.size,
		"skeptic option reuses the release slot at %s" % context
	)

	for button_rect in [entry_rect, release_rect, laugh_rect, skeptic_rect, tether_rect, jump_rect, interact_rect]:
		_expect(minf(button_rect.size.x, button_rect.size.y) >= 64.0 - 0.01, "all action targets are at least 64 logical pixels at %s" % context)

	# Simultaneously visible closed-menu targets must not overlap. The option
	# geometry is identical to the entry/release slots, so the closed-menu checks
	# cover the option slots as well.
	_expect(not entry_rect.intersects(release_rect), "entry and release do not overlap at %s" % context)
	_expect(not laugh_rect.intersects(skeptic_rect), "laugh and skeptic options do not overlap at %s" % context)
	_expect(not entry_rect.intersects(tether_rect), "entry and TETHER hit regions do not overlap at %s" % context)
	_expect(not entry_rect.intersects(jump_rect), "entry and JUMP hit regions do not overlap at %s" % context)
	_expect(not entry_rect.intersects(interact_rect), "entry and INTERACT hit regions do not overlap at %s" % context)
	_expect(not release_rect.intersects(tether_rect), "release and TETHER hit regions do not overlap at %s" % context)
	_expect(not release_rect.intersects(jump_rect), "release and JUMP hit regions do not overlap at %s" % context)
	_expect(not release_rect.intersects(interact_rect), "release and INTERACT hit regions do not overlap at %s" % context)
	_expect(not tether_rect.intersects(jump_rect), "TETHER and JUMP hit regions do not overlap at %s" % context)
	_expect(not tether_rect.intersects(interact_rect), "TETHER and INTERACT hit regions do not overlap at %s" % context)
	_expect(not jump_rect.intersects(interact_rect), "JUMP and INTERACT hit regions do not overlap at %s" % context)

	# LOOK must stay geometrically disjoint from every action target; the
	# strip shrinks on short screens instead of overlapping the cluster.
	for action_rect in [entry_rect, release_rect, tether_rect, jump_rect, interact_rect]:
		_expect(not look_rect.intersects(action_rect), "LOOK does not overlap action targets at %s" % context)
	_expect(int(controls.get("_interact_region_id")) > 0, "INTERACT remains registered while its geometry is checked at %s" % context)

	# Restore the closed menu before the next matrix case.
	controls.call("_on_expression_entry_pressed")
	_expect(not entry_button.visible and laugh_option.visible, "direct actions stay visible at %s" % context)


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
