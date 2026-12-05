extends SceneTree

class TetherableNode extends Node3D:
	func supports_tether() -> bool:
		return true

	func get_tether_point() -> Vector3:
		return global_position


class AlwaysVisibleResolver extends TetherTargetResolver:
	func _has_line_of_sight(_target: Node3D, _origin: Vector3, _destination: Vector3, _actor: Node3D) -> bool:
		return true


var _passed: int = 0
var _failed: int = 0
var _snapshots: Array[TetherSnapshot] = []
var _rejections: Array[StringName] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_chapter_route_range_default()
	_test_begin_end_lifecycle()
	_test_non_owner_cannot_end_session()
	_test_motor_lock_cancels_session()
	_test_duplicate_physics_tick_is_ignored()
	_test_invalid_begin_does_not_create_session()
	print("")
	print("TetherSessionController tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_chapter_route_range_default() -> void:
	var controller := TetherSessionController.new()
	_expect(is_equal_approx(controller.max_tether_distance, 20.0), "default tether range supports the authored direct bridge-and-gap traversal")
	controller.free()


func _make_fixture() -> Dictionary:
	var actor := CharacterBody3D.new()
	root.add_child(actor)
	var motor := CharacterMotor.new()
	motor.body_path = NodePath("..")
	actor.add_child(motor)
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var target := TetherableNode.new()
	target.position = Vector3(0.0, 1.35, -2.0)
	root.add_child(target)
	resolver.register_tether_target(target, &"fixture_anchor")
	var controller := TetherSessionController.new()
	root.add_child(controller)
	controller.bind_runtime(resolver, motor, actor)
	controller.tether_snapshot_updated.connect(_on_snapshot)
	controller.session_rejected.connect(_on_rejected)
	return {
		"actor": actor,
		"motor": motor,
		"resolver": resolver,
		"target": target,
		"controller": controller,
	}


func _dispose_fixture(fixture: Dictionary) -> void:
	(fixture["controller"] as Node).free()
	(fixture["resolver"] as Node).free()
	(fixture["actor"] as Node).free()
	(fixture["target"] as Node).free()


func _test_begin_end_lifecycle() -> void:
	_reset_capture()
	var fixture := _make_fixture()
	var controller: TetherSessionController = fixture["controller"]
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 1, 7))
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "valid BEGIN creates active tether session")
	_expect(not controller.get_active_session_id().is_empty(), "active session receives unique session id")
	_expect(not _snapshots.is_empty() and _snapshots[-1].active, "active session publishes initial snapshot")
	var motor: CharacterMotor = fixture["motor"]
	motor.snapshot_updated.emit(MotorSnapshot.new(false, MotorSnapshot.VerticalPhase.FALLING, false, false, Vector3.ZERO, Vector3.UP, false, 1, 0))
	_expect(_snapshots[-1].physics_tick == 1, "Motor tick updates tether snapshot")
	_expect(_snapshots[-1].normalized_tension > 0.0, "distance beyond slack produces positive tension")
	controller.handle_tether_intent(_intent(InputIntent.Phase.END, 2, 7))
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "touch END releases the finger but preserves the world tether connection")
	_expect(_snapshots[-1].active, "tether remains active after the initiating finger is lifted")
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 3, 8))
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "a second tap toggles the active tether connection off")
	_expect(not _snapshots[-1].active and _snapshots[-1].normalized_tension == 0.0, "toggle-off publishes inactive zero-tension snapshot")
	_dispose_fixture(fixture)


func _test_non_owner_cannot_end_session() -> void:
	_reset_capture()
	var fixture := _make_fixture()
	var controller: TetherSessionController = fixture["controller"]
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 1, 8))
	controller.handle_tether_intent(_intent(InputIntent.Phase.END, 2, 9))
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "non-owner END cannot affect a persistent tether connection")
	controller.handle_tether_intent(_intent(InputIntent.Phase.END, 3, 8))
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "owner END only releases touch capture and does not end the connection")
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 4, 9))
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "a later tap by a new pointer can toggle the connection off")
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 5, 10))
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "a fresh tap can establish a new connection")
	controller.cancel_input(InputIntent.CancelReason.INPUT_DISABLED)
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "global cancel closes the persistent connection")
	_dispose_fixture(fixture)


func _test_motor_lock_cancels_session() -> void:
	_reset_capture()
	var fixture := _make_fixture()
	var controller: TetherSessionController = fixture["controller"]
	var motor: CharacterMotor = fixture["motor"]
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 1, 10))
	motor.snapshot_updated.emit(MotorSnapshot.new(false, MotorSnapshot.VerticalPhase.FALLING, false, false, Vector3.ZERO, Vector3.UP, true, 1, 0))
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "Motor motion lock cancels active tether")
	_expect(_snapshots.size() >= 2 and not _snapshots[-1].active, "Motor cancellation publishes inactive snapshot")
	_dispose_fixture(fixture)


func _test_duplicate_physics_tick_is_ignored() -> void:
	_reset_capture()
	var fixture := _make_fixture()
	var controller: TetherSessionController = fixture["controller"]
	var motor: CharacterMotor = fixture["motor"]
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 1, 11))
	var count_before := _snapshots.size()
	var snapshot := MotorSnapshot.new(false, MotorSnapshot.VerticalPhase.FALLING, false, false, Vector3.ZERO, Vector3.UP, false, 1, 0)
	motor.snapshot_updated.emit(snapshot)
	var count_after_first := _snapshots.size()
	motor.snapshot_updated.emit(snapshot)
	_expect(count_after_first == count_before + 1, "new Motor physics tick emits one tether snapshot")
	_expect(_snapshots.size() == count_after_first, "duplicate Motor physics tick is ignored")
	_dispose_fixture(fixture)


func _test_invalid_begin_does_not_create_session() -> void:
	_reset_capture()
	var fixture := _make_fixture()
	var controller: TetherSessionController = fixture["controller"]
	(fixture["target"] as Node3D).position = Vector3(0.0, 0.0, -20.0)
	controller.handle_tether_intent(_intent(InputIntent.Phase.BEGIN, 1, 12))
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "out-of-range target does not create session")
	_expect(_rejections.has(&"out_of_range"), "invalid BEGIN reports explicit out-of-range reason")
	_dispose_fixture(fixture)


func _intent(phase: int, sequence: int, pointer_id: int) -> InputIntent:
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


func _reset_capture() -> void:
	_snapshots.clear()
	_rejections.clear()


func _on_snapshot(snapshot: TetherSnapshot) -> void:
	_snapshots.append(snapshot)


func _on_rejected(reason: StringName, _sequence: int) -> void:
	_rejections.append(reason)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
