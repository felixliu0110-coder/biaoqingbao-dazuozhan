extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var controller := TetherSessionController.new()
	var presenter := TetherConnectionPresenter.new()
	root.add_child(controller)
	root.add_child(presenter)
	await process_frame
	presenter.bind_controller(controller)

	presenter.begin_run(&"run-a")
	controller.tether_snapshot_updated.emit(_snapshot(&"session-a", &"run-a", &"little_timid_near_vine", true, 10, Vector3(1, 1, 1), Vector3(2, 2, 2), 0.2))
	_expect(presenter.is_connection_visible(), "valid current-run snapshot shows the tether line")
	_expect(presenter.get_target_label() == "近端藤端", "near anchor identity is explicitly presented")
	_expect(presenter.get_connection_endpoints()[0].is_equal_approx(Vector3(1, 1, 1)), "line start matches the snapshot player endpoint")
	_expect(presenter.get_connection_endpoints()[1].is_equal_approx(Vector3(2, 2, 2)), "line end matches the snapshot anchor endpoint")
	_expect(is_equal_approx(presenter.get_tension_feedback_strength(), 0.2), "relaxed connection exposes its low visual tension state")
	var relaxed_color := presenter.get_line_feedback_color()
	var relaxed_width := presenter.get_line_width_scale()

	controller.tether_snapshot_updated.emit(_snapshot(&"session-a", &"run-a", &"little_timid_near_vine", true, 11, Vector3(1, 1.2, 1), Vector3(2, 2.5, 2), 0.8))
	_expect(presenter.get_last_physics_tick() == 11, "new physics tick advances the presentation snapshot")
	_expect(presenter.get_connection_endpoints()[1].is_equal_approx(Vector3(2, 2.5, 2)), "line endpoints update from the latest physics snapshot")
	_expect(is_equal_approx(presenter.get_tension_feedback_strength(), 0.8), "high connection load updates the visual tension state")
	var loaded_color := presenter.get_line_feedback_color()
	var loaded_width := presenter.get_line_width_scale()
	_expect(loaded_color.r > relaxed_color.r and loaded_color.g < relaxed_color.g, "loaded tether shifts from calm green toward warm amber for readable strain feedback")
	_expect(loaded_width > relaxed_width, "higher tether load increases the connection line's base thickness")
	presenter._process(0.05)
	var pulse_width_a := presenter.get_line_width_scale()
	presenter._process(0.1)
	var pulse_width_b := presenter.get_line_width_scale()
	_expect(not is_equal_approx(pulse_width_a, pulse_width_b), "high-load tether visibly pulses instead of remaining a static thicker line")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-a", &"run-a", &"little_timid_near_vine", true, 9, Vector3.ZERO, Vector3.ONE, 0.1))
	_expect(presenter.get_last_physics_tick() == 11, "older physics tick cannot roll back the line")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-old", &"old-run", &"little_timid_far_vine", true, 12, Vector3.ZERO, Vector3.ONE, 0.4))
	_expect(presenter.get_target_label() == "近端藤端", "stale run cannot replace the current target identity")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-b", &"run-a", &"little_timid_far_vine", true, 12, Vector3(0, 1, 0), Vector3(0, 3, -2), 0.5))
	_expect(presenter.get_target_label() == "远端藤端", "far anchor identity is explicitly presented")
	_expect(presenter.is_connection_visible(), "valid replacement session remains visible")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-a", &"run-a", &"little_timid_near_vine", true, 13, Vector3.ZERO, Vector3.ONE, 0.1))
	_expect(presenter.get_target_label() == "远端藤端", "delayed active snapshot from a retired session cannot replace a newer session")
	controller.tether_snapshot_updated.emit(_snapshot(&"session-a", &"run-a", &"little_timid_near_vine", false, 14, Vector3.ZERO, Vector3.ZERO, 0.0, &"released"))
	_expect(presenter.is_connection_visible(), "terminal event from an older session cannot clear a newer session")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-b", &"run-a", &"little_timid_far_vine", false, 13, Vector3.ZERO, Vector3.ZERO, 0.0, &"released"))
	_expect(not presenter.is_connection_visible(), "matching END or CANCEL terminal snapshot clears the line")

	controller.tether_snapshot_updated.emit(_snapshot(&"session-c", &"run-a", &"little_timid_far_vine", true, 14, Vector3.ZERO, Vector3(0, 2, -2), 0.3))
	_expect(presenter.is_connection_visible(), "a new valid session can show the line after release")
	presenter.end_run(&"old-run")
	_expect(presenter.is_connection_visible(), "ending an unrelated run cannot clear the active presentation")
	presenter.end_run(&"run-a")
	_expect(not presenter.is_connection_visible(), "ending the current run clears the line immediately")
	_expect(presenter.get_target_label().is_empty(), "ending the current run clears target identity")

	presenter.begin_run(&"run-b")
	controller.tether_snapshot_updated.emit(_snapshot(&"session-d", &"run-a", &"little_timid_near_vine", true, 15, Vector3.ZERO, Vector3.ONE, 0.3))
	_expect(not presenter.is_connection_visible(), "previous run snapshots are ignored after a run transition")
	controller.tether_snapshot_updated.emit(_snapshot(&"session-e", &"run-b", &"little_timid_far_vine", true, 16, Vector3.ZERO, Vector3(0, 2, -2), 0.6))
	_expect(presenter.is_connection_visible(), "new run snapshot becomes visible")
	presenter.queue_free()
	await process_frame
	controller.queue_free()
	print("")
	print("Tether connection presentation tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _snapshot(
	session_id: StringName,
	context_id: StringName,
	target_id: StringName,
	active: bool,
	physics_tick: int,
	player_endpoint: Vector3,
	anchor_endpoint: Vector3,
	tension: float,
	validity: StringName = &"valid"
) -> TetherSnapshot:
	return TetherSnapshot.new(
		session_id,
		context_id,
		target_id,
		active,
		physics_tick,
		player_endpoint,
		anchor_endpoint,
		player_endpoint.distance_to(anchor_endpoint),
		tension,
		(anchor_endpoint - player_endpoint).normalized(),
		validity
	)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
