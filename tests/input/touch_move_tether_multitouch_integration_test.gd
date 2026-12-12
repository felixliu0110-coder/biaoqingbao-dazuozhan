extends SceneTree

class TetherableFixture extends Node3D:
	func supports_tether() -> bool:
		return true

	func get_tether_point() -> Vector3:
		return global_position


class VisibleFixtureResolver extends TetherTargetResolver:
	func _has_line_of_sight(_target: Node3D, _origin: Vector3, _destination: Vector3, _actor: Node3D) -> bool:
		return true


var _passed := 0
var _failed := 0
var _move_events: Array[Vector2] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1152, 648)
	var input_root := Node.new()
	input_root.name = "TetherInputFixture"
	root.add_child(input_root)

	var adapter := InputAdapter.new()
	adapter.name = "InputAdapter"
	adapter.consume_captured_events = false
	input_root.add_child(adapter)
	var router := InputRouter.new()
	router.name = "InputRouter"
	router.adapter_path = NodePath("../InputAdapter")
	input_root.add_child(router)
	await process_frame

	var move_zone := Control.new()
	move_zone.position = Vector2(20.0, 180.0)
	move_zone.size = Vector2(360.0, 300.0)
	input_root.add_child(move_zone)
	var tether_zone := Control.new()
	tether_zone.position = Vector2(820.0, 360.0)
	tether_zone.size = Vector2(240.0, 220.0)
	input_root.add_child(tether_zone)
	adapter.register_region(InputIntent.Action.MOVE, move_zone, 10, false, true, 76.0)
	adapter.register_region(InputIntent.Action.TETHER, tether_zone, 30)

	var actor := CharacterBody3D.new()
	root.add_child(actor)
	var motor := CharacterMotor.new()
	motor.body_path = NodePath("..")
	actor.add_child(motor)
	var resolver := VisibleFixtureResolver.new()
	root.add_child(resolver)
	var target := TetherableFixture.new()
	root.add_child(target)
	target.global_position = actor.global_position + Vector3(0.0, 1.35, -2.0)
	resolver.register_tether_target(target, &"move_tether_multitouch_anchor")
	var controller := TetherSessionController.new()
	root.add_child(controller)
	controller.bind_runtime(resolver, motor, actor)
	router.move_intent_changed.connect(_on_move_intent)
	router.tether_phase_received.connect(controller.handle_tether_intent)

	var move_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 701)
	var tether_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 702)
	var move_start := Vector2(180.0, 330.0)
	var tether_start := Vector2(940.0, 470.0)
	adapter._begin_pointer(move_key, 701, InputIntent.Source.TOUCH, 0, move_start)
	adapter._begin_pointer(tether_key, 702, InputIntent.Source.TOUCH, 0, tether_start)
	_expect(
		adapter._pointers.has(move_key)
		and int(adapter._pointers[move_key].get("action", -1)) == InputIntent.Action.MOVE,
		"first finger independently owns MOVE"
	)
	_expect(
		adapter._pointers.has(tether_key)
		and int(adapter._pointers[tether_key].get("action", -1)) == InputIntent.Action.TETHER,
		"second finger independently owns TETHER rather than LOOK"
	)

	var move_drag := InputEventScreenDrag.new()
	move_drag.device = 0
	move_drag.index = 701
	move_drag.position = move_start + Vector2(54.0, 0.0)
	move_drag.screen_relative = Vector2(54.0, 0.0)
	adapter._handle_screen_drag(move_drag)
	for _frame in range(4):
		await process_frame
		await physics_frame

	_expect(not _move_events.is_empty() and _move_events[-1].x > 0.2,
		"MOVE continues producing a non-zero vector while TETHER is acquired")
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE,
		"the TETHER BEGIN reaches the session controller while MOVE remains owned")

	adapter._finish_pointer(tether_key, InputIntent.Phase.END)
	await physics_frame
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE,
		"lifting the TETHER finger releases pointer capture but preserves the world connection")
	_expect(adapter._pointers.has(move_key),
		"releasing TETHER does not steal or cancel the independent MOVE pointer")

	adapter._finish_pointer(move_key, InputIntent.Phase.END)
	await physics_frame
	_expect(not adapter._pointers.has(move_key) and not adapter._pointers.has(tether_key),
		"both independent pointer owners release cleanly")

	controller.cancel_input(InputIntent.CancelReason.INPUT_DISABLED)
	controller.free()
	resolver.free()
	actor.free()
	target.free()
	input_root.queue_free()
	await process_frame
	print("MOVE + TETHER multi-touch integration tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _on_move_intent(direction: Vector2, _sequence: int) -> void:
	_move_events.append(direction)


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)
