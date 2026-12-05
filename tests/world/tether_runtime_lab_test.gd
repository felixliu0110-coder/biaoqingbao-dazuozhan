extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var test_window := root as Window
	test_window.size = Vector2i(1152, 648)
	await process_frame
	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed), "player runtime lab scene loads")
	if not is_instance_valid(packed):
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	var router := scene.get_node("InputSystem/InputRouter") as InputRouter
	var controller := scene.get_node("TetherSessionController") as TetherSessionController
	var resolver := scene.get_node("TetherTargetResolver") as TetherTargetResolver
	var anchor := scene.get_node("World/TetherAnchor") as TetherableAnchor
	_expect(is_instance_valid(adapter), "runtime lab has InputAdapter")
	_expect(is_instance_valid(router), "runtime lab has InputRouter")
	_expect(is_instance_valid(controller), "runtime lab has TetherSessionController")
	_expect(is_instance_valid(resolver), "runtime lab has TetherTargetResolver")
	_expect(is_instance_valid(anchor) and anchor.supports_tether(), "runtime lab anchor registers as tetherable")

	var hud := CanvasLayer.new()
	hud.name = "TestHUD"
	scene.add_child(hud)
	var controls := Control.new()
	controls.name = "TouchControls"
	controls.set_script(load("res://scripts/input/touch_controls.gd"))
	controls.set("adapter_path", NodePath("../../InputSystem/InputAdapter"))
	controls.set("router_path", NodePath("../../InputSystem/InputRouter"))
	hud.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	_expect(is_instance_valid(controls.get("_expression_zone")), "runtime lab creates the shared ability touch region")
	controller.session_state_changed.connect(func(state: int, _session_id: StringName) -> void:
		controls.set_tether_active(state == TetherSessionController.State.ACTIVE)
	)

	var tether_phases: Array[int] = []
	var tether_pointers: Array[int] = []
	var tether_cancel_reasons: Array[int] = []
	var move_values: Array[Vector2] = []
	var look_values: Array[Vector2] = []
	var on_tether := func(intent: InputIntent) -> void:
		tether_phases.append(intent.phase)
		tether_pointers.append(intent.pointer_id)
		tether_cancel_reasons.append(intent.cancel_reason)
	var on_move := func(direction: Vector2, _sequence: int) -> void:
		move_values.append(direction)
	var on_look := func(delta: Vector2, _sequence: int) -> void:
		look_values.append(delta)
	router.tether_phase_received.connect(on_tether)
	router.move_intent_changed.connect(on_move)
	router.look_delta_ready.connect(on_look)

	controls.set_tether_mode(true)
	_expect(controls.get("_ability_action") == InputIntent.Action.TETHER and controls.get("_ability_label") == "牵念", "shared ability button switches to TETHER and displays 牵念")
	var move_zone := controls.get("_move_zone") as Control
	var look_zone := controls.get("_look_zone") as Control
	var ability_zone := controls.get("_expression_zone") as Control
	var move_center := move_zone.get_global_transform_with_canvas() * (move_zone.size * 0.5)
	var look_center := look_zone.get_global_transform_with_canvas() * Vector2(look_zone.size.x * 0.5, look_zone.size.y * 0.2)
	var ability_center := ability_zone.get_global_transform_with_canvas() * (ability_zone.size * 0.5)

	# Three independent fingers own MOVE, LOOK and TETHER at the same time.
	_send_touch(adapter, 1, move_center, true)
	_send_touch(adapter, 2, look_center, true)
	_send_touch(adapter, 3, ability_center, true)
	# A second finger on the same TETHER action is captured but cannot steal ownership.
	_send_touch(adapter, 4, ability_center, true)
	_send_drag(adapter, 1, move_center + Vector2(40.0, 0.0), Vector2(40.0, 0.0))
	_send_drag(adapter, 2, look_center + Vector2(24.0, 12.0), Vector2(24.0, 12.0))
	router._process(0.016)
	router._physics_process(0.016)
	await physics_frame
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "actual TouchControls pointer press reaches an active TETHER session through Adapter, Router and Bridge")
	_expect(tether_phases.size() == 1 and tether_phases[0] == InputIntent.Phase.BEGIN and tether_pointers[0] == 3, "one TETHER owner is preserved while a competing pointer is rejected")
	_expect(not move_values.is_empty() and move_values.back().length() > 0.1, "MOVE remains active while LOOK and TETHER are held")
	_expect(not look_values.is_empty() and not look_values.back().is_zero_approx(), "LOOK remains active while MOVE and TETHER are held")

	# Switching the shared ability region while held must cancel the captured TETHER owner.
	controls.set_tether_mode(false)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "switching the ability button away from TETHER cancels the active session")
	_expect(tether_phases.size() == 2 and tether_phases[1] == InputIntent.Phase.CANCEL and tether_pointers[1] == 3, "ability-region replacement emits CANCEL for the original pointer owner")
	_expect(controls.get("_ability_action") == InputIntent.Action.EXPRESSION and controls.get("_ability_label") == "欢笑", "shared ability button restores EXPRESSION and 欢笑")
	var move_count_after_switch := move_values.size()
	var look_count_after_switch := look_values.size()
	_send_drag(adapter, 1, move_center + Vector2(55.0, 0.0), Vector2(15.0, 0.0))
	_send_drag(adapter, 2, look_center + Vector2(36.0, 18.0), Vector2(12.0, 6.0))
	router._process(0.016)
	router._physics_process(0.016)
	_expect(move_values.size() > move_count_after_switch, "MOVE pointer remains independently captured after TETHER mode cancellation")
	_expect(look_values.size() > look_count_after_switch, "LOOK pointer remains independently captured after TETHER mode cancellation")

	_send_touch(adapter, 1, move_center + Vector2(55.0, 0.0), false)
	_send_touch(adapter, 2, look_center + Vector2(24.0, 12.0), false)
	router._process(0.016)
	router._physics_process(0.016)

	# A fresh TETHER owner can begin and end normally after the mode is restored.
	controls.set_tether_mode(true)
	await process_frame
	ability_zone = controls.get("_expression_zone") as Control
	ability_center = ability_zone.get_global_transform_with_canvas() * (ability_zone.size * 0.5)
	_send_touch(adapter, 5, ability_center, true)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "TETHER can begin again after a mode-switch cancellation")
	_send_touch(adapter, 5, ability_center, false)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "actual touch release emits END but preserves the established world tether")
	_expect(controls.get("_ability_label") == "断开", "ability button clearly changes to 断开 while the world tether is active")
	_expect(tether_phases.size() == 4 and tether_phases[2] == InputIntent.Phase.BEGIN and tether_phases[3] == InputIntent.Phase.END and tether_pointers[2] == 5 and tether_pointers[3] == 5, "fresh touch tap preserves pointer identity across BEGIN and END")
	var jump_zone := controls.get("_jump_zone") as Control
	var jump_center := jump_zone.get_global_transform_with_canvas() * (jump_zone.size * 0.5)
	_send_touch(adapter, 9, jump_center, true)
	router._physics_process(0.016)
	_send_touch(adapter, 9, jump_center, false)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "a separate jump-button tap does not release the persistent tether connection")
	_send_touch(adapter, 8, ability_center, true)
	router._physics_process(0.016)
	_send_touch(adapter, 8, ability_center, false)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "a second touch tap explicitly toggles the world tether off")
	_expect(controls.get("_ability_label") == "牵念", "ability button returns to 牵念 after explicit disconnect")

	# A viewport resize (including a device orientation change) invalidates the
	# captured coordinate system and must cancel an active world connection.
	ability_zone = controls.get("_expression_zone") as Control
	ability_center = ability_zone.get_global_transform_with_canvas() * (ability_zone.size * 0.5)
	_send_touch(adapter, 6, ability_center, true)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "TETHER is active before viewport resize")
	test_window.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "viewport resize cancels active TETHER session")
	_expect(tether_phases.size() == 8 and tether_phases[6] == InputIntent.Phase.BEGIN and tether_phases[7] == InputIntent.Phase.CANCEL and tether_pointers[6] == 6 and tether_pointers[7] == 6, "viewport resize sends CANCEL to the exact captured pointer")
	_expect(tether_cancel_reasons.size() == 8 and tether_cancel_reasons[7] == InputIntent.CancelReason.VIEWPORT_RESIZED, "viewport resize cancellation carries VIEWPORT_RESIZED reason")

	# Backgrounding the app must invalidate a held TETHER owner even when the
	# operating system does not deliver a normal touch-release event.
	ability_zone = controls.get("_expression_zone") as Control
	ability_center = ability_zone.get_global_transform_with_canvas() * (ability_zone.size * 0.5)
	_send_touch(adapter, 7, ability_center, true)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.ACTIVE, "TETHER is active before application pause")
	adapter._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	router._physics_process(0.016)
	_expect(controller.get_state() == TetherSessionController.State.IDLE, "application pause cancels active TETHER session")
	_expect(tether_phases.size() == 10 and tether_phases[8] == InputIntent.Phase.BEGIN and tether_phases[9] == InputIntent.Phase.CANCEL and tether_pointers[8] == 7 and tether_pointers[9] == 7, "application pause cancels the exact active pointer")
	_expect(tether_cancel_reasons.size() == 10 and tether_cancel_reasons[9] == InputIntent.CancelReason.APP_PAUSED, "application pause cancellation carries APP_PAUSED reason")

	scene.free()
	print("")
	print("Tether runtime lab tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)



func _send_touch(adapter: InputAdapter, pointer_id: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.pressed = pressed
	adapter._input(event)


func _send_drag(adapter: InputAdapter, pointer_id: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.screen_relative = relative
	adapter._input(event)



func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
