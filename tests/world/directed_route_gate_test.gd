extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _crossed_events: int = 0
var _last_intersection: Vector3 = Vector3.ZERO


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var gate := DirectedRouteGate.new()
	gate.stable_gate_id = &"test_gate"
	gate.half_extents = Vector2(1.0, 1.0)
	root.add_child(gate)
	await process_frame
	gate.gate_crossed.connect(_on_gate_crossed)

	_expect(not gate.begin_run(&""), "gate rejects empty run identity")
	_expect(gate.begin_run(&"run_a"), "gate accepts a valid run identity")
	_expect(gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"stale", 1) == false, "gate rejects stale run samples")
	_expect(gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 1), "forward crossing through the finite plane is accepted")
	_expect(_crossed_events == 1, "accepted crossing emits exactly one authoritative gate event")
	_expect(gate.begin_run(&"run_a"), "repeated begin for the same run is idempotent")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 1), "idempotent begin cannot reopen a consumed physics tick")
	_expect(_last_intersection.is_equal_approx(Vector3.ZERO), "crossing event reports the plane intersection point")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 1), "same physics tick cannot settle the same gate twice")
	_expect(not gate.sample_segment(Vector3(0, 0, 1), Vector3(0, 0, -1), &"run_a", 2), "reverse crossing is rejected by the default direction")
	_expect(not gate.sample_segment(Vector3(2, 0, -1), Vector3(2, 0, 1), &"run_a", 3), "crossing outside the horizontal gate extent is rejected")
	_expect(not gate.sample_segment(Vector3(0, 2, -1), Vector3(0, 2, 1), &"run_a", 4), "crossing outside the vertical gate extent is rejected")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, -0.2), &"run_a", 5), "remaining on the entry side is not a crossing")
	_expect(not gate.sample_segment(Vector3(0, 0, 0.2), Vector3(0, 0, 1), &"run_a", 6), "remaining on the exit side is not a crossing")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 1), "older physics tick remains rejected after newer samples")
	_expect(gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 7), "new physics tick can be sampled after an external baseline reset")
	gate.end_run(&"run_other")
	_expect(gate.get_active_run_id() == &"run_a", "stale run cannot end a newer gate context")
	gate.end_run(&"run_a")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_a", 2), "ended run rejects late crossing samples")

	gate.allowed_direction = DirectedRouteGate.Direction.POSITIVE_TO_NEGATIVE
	_expect(gate.begin_run(&"run_b"), "gate can begin a fresh run after cleanup")
	_expect(gate.sample_segment(Vector3(0, 0, 1), Vector3(0, 0, -1), &"run_b", 1), "reverse-configured gate accepts its authored direction")
	_expect(not gate.sample_segment(Vector3(0, 0, -1), Vector3(0, 0, 1), &"run_b", 2), "reverse-configured gate rejects the opposite direction")

	gate.position = Vector3(10, 2, -4)
	gate.rotation_degrees = Vector3(0, 90, 0)
	gate.half_extents = Vector2(1.0, 1.0)
	gate.allowed_direction = DirectedRouteGate.Direction.NEGATIVE_TO_POSITIVE
	gate.begin_run(&"run_transform")
	var before := gate.to_global(Vector3(0, 0, -1))
	var after := gate.to_global(Vector3(0, 0, 1))
	_expect(gate.sample_segment(before, after, &"run_transform", 1), "rotated gate evaluates world-space samples in its local plane")
	gate.end_run()
	gate.queue_free()
	await process_frame

	print("")
	print("DirectedRouteGate tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _on_gate_crossed(_gate_id: StringName, _run_id: StringName, _tick: int, intersection: Vector3) -> void:
	_crossed_events += 1
	_last_intersection = intersection


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
