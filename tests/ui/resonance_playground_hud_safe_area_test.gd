extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _test_hud_safe_area_layout()
	print("")
	print("HUD safe-area layout tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_hud_safe_area_layout() -> void:
	root.size = Vector2i(1152, 648)
	var packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(packed != null, "resonance playground scene loads")
	if packed == null:
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var status := scene.get_node_or_null("HUD/Status") as Control
	var replay := scene.get_node_or_null("HUD/Replay") as Control
	var layout := scene.get_node_or_null("HUD/SafeAreaLayout") as Node
	_expect(is_instance_valid(status), "scene status label is present")
	_expect(is_instance_valid(replay), "scene replay button is present")
	_expect(is_instance_valid(layout), "scene HUD safe-area layout controller is present")
	if not is_instance_valid(status) or not is_instance_valid(replay) or not is_instance_valid(layout):
		scene.queue_free()
		await process_frame
		return

	var viewport_sizes: Array[Vector2i] = [
		Vector2i(915, 412),
		Vector2i(844, 390),
		Vector2i(640, 360),
		Vector2i(1280, 720),
		Vector2i(800, 600),
		Vector2i(1024, 600),
		Vector2i(2340, 1080),
		Vector2i(2560, 1080),
	]
	var insets := [
		Vector4(0.0, 0.0, 0.0, 0.0),
		Vector4(36.0, 18.0, 36.0, 18.0),
		Vector4(64.0, 24.0, 24.0, 24.0),
		Vector4(18.0, 32.0, 18.0, 12.0),
	]

	for viewport_size in viewport_sizes:
		root.size = viewport_size
		await process_frame
		var viewport_bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		for inset in insets:
			var safe_rect := Rect2(
				Vector2(inset.x, inset.y),
				Vector2(viewport_size) - Vector2(inset.x + inset.z, inset.y + inset.w)
			)
			layout.call("_apply_safe_rect", safe_rect)
			await process_frame
			var status_rect := _control_rect(status)
			var replay_rect := _control_rect(replay)
			_expect(_inside(status_rect, safe_rect), "Status remains inside safe area at %s with inset %s" % [viewport_size, inset])
			_expect(_inside(replay_rect, safe_rect), "Replay remains inside safe area at %s with inset %s" % [viewport_size, inset])
			_expect(_inside(status_rect, viewport_bounds), "Status remains inside viewport at %s" % viewport_size)
			_expect(_inside(replay_rect, viewport_bounds), "Replay remains inside viewport at %s" % viewport_size)

		layout.call("_apply_safe_rect", viewport_bounds)
		await process_frame
		_expect(_inside(_control_rect(status), viewport_bounds), "Status returns to full viewport bounds at %s" % viewport_size)
		_expect(_inside(_control_rect(replay), viewport_bounds), "Replay returns to full viewport bounds at %s" % viewport_size)

	scene.queue_free()
	await process_frame


func _control_rect(control: Control) -> Rect2:
	return Rect2(control.global_position, control.size)


func _inside(rect: Rect2, bounds: Rect2) -> bool:
	return (
		rect.position.x >= bounds.position.x - 0.5
		and rect.position.y >= bounds.position.y - 0.5
		and rect.end.x <= bounds.end.x + 0.5
		and rect.end.y <= bounds.end.y + 0.5
	)


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + message)
	else:
		_failed += 1
		push_error("FAIL: " + message)
