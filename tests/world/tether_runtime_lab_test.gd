extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed), "player runtime lab scene loads")
	if not is_instance_valid(packed):
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var router := scene.get_node("InputSystem/InputRouter") as InputRouter
	var controller := scene.get_node("TetherSessionController") as TetherSessionController
	var resolver := scene.get_node("TetherTargetResolver") as TetherTargetResolver
	var anchor := scene.get_node("World/TetherAnchor") as TetherableAnchor
	_expect(is_instance_valid(router), "runtime lab has InputRouter")
	_expect(is_instance_valid(controller), "runtime lab has TetherSessionController")
	_expect(is_instance_valid(resolver), "runtime lab has TetherTargetResolver")
	_expect(is_instance_valid(anchor) and anchor.supports_tether(), "runtime lab anchor registers as tetherable")

	if is_instance_valid(router) and is_instance_valid(controller):
		router._on_intent_emitted(_make_intent(InputIntent.Phase.BEGIN, 1, 51))
		router._physics_process(0.016)
		_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "TETHER BEGIN travels through Router and Bridge into active session")
		router._on_intent_emitted(_make_intent(InputIntent.Phase.END, 2, 51))
		router._physics_process(0.016)
		_expect(controller.get_state() == TetherSessionController.State.IDLE, "TETHER END travels through Router and Bridge and closes session")

	scene.free()
	print("")
	print("Tether runtime lab tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_intent(phase: int, sequence: int, pointer_id: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.TETHER,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.TOUCH_CANCELLED if phase == InputIntent.Phase.CANCEL else InputIntent.CancelReason.NONE
	)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
