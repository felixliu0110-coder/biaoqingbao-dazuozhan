extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _expression_events: Array[InputIntent] = []
var _tether_events: Array[InputIntent] = []
var _jump_events: Array[InputIntent] = []
var _interact_events: Array[InputIntent] = []
var _move_events: Array[Vector2] = []
var _look_events: Array[Vector2] = []
var _look_sequences: Array[int] = []
var _cancel_reasons: Array[int] = []
var _adapter_intents: Array[InputIntent] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_cancel_reason_validation()
	_test_tether_intent_is_valid_discrete()
	_test_tether_begin_end_survives_queue_pressure()
	_test_tether_active_session_is_cleared_on_global_reset()
	_test_adapter_tether_region_removal_cancels_owner()
	_test_active_expression_cancel_preserved()
	_test_active_jump_cancel_preserved()
	_test_global_reset_clears_active_without_fake_terminal()
	_test_unstarted_expression_is_not_released()
	_test_completed_expression_end_is_preserved()
	_test_pending_interact_is_discarded_on_reset()
	_test_move_is_zeroed_on_reset()
	_test_look_delta_is_discarded_on_reset()
	_test_look_delta_carries_latest_sequence()
	_test_adapter_owner_is_stable_across_regions()
	_test_dynamic_move_origin_never_routes_look()
	_test_adapter_rejects_second_same_action_owner()
	_test_adapter_region_removal_cancels_owner()
	_test_router_get_adapter_returns_bound_instance()

	print("")
	print("InputRouter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)



func _test_tether_intent_is_valid_discrete() -> void:
	var begin := _make_intent(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, 101, 91)
	var terminal := _make_intent(InputIntent.Action.TETHER, InputIntent.Phase.CANCEL, 102, 91, Vector2.ZERO, InputIntent.CancelReason.APP_PAUSED)
	_expect(begin.is_valid(), "TETHER BEGIN is a valid input intent")
	_expect(begin.is_discrete_action(), "TETHER uses discrete owner lifecycle tracking")
	_expect(terminal.is_valid(), "TETHER CANCEL requires and accepts a cancellation reason")


func _test_tether_begin_end_survives_queue_pressure() -> void:
	_reset_capture()
	var router := _new_router()
	router.max_pending_discrete_events = 8
	router.tether_phase_received.connect(_on_tether)
	router._on_intent_emitted(_make_intent(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, 1, 92))
	for index in range(4):
		var pointer_id := 100 + index
		router._on_intent_emitted(_make_intent(InputIntent.Action.JUMP, InputIntent.Phase.BEGIN, index * 2 + 2, pointer_id))
		router._on_intent_emitted(_make_intent(InputIntent.Action.JUMP, InputIntent.Phase.CANCEL, index * 2 + 3, pointer_id, Vector2.ZERO, InputIntent.CancelReason.APP_PAUSED))
	router._on_intent_emitted(_make_intent(InputIntent.Action.TETHER, InputIntent.Phase.END, 10, 92))
	_expect(router._pending_discrete.size() == 10, "queue pressure may exceed soft limit to preserve terminal edges")
	router._physics_process(0.016)
	_expect(_tether_events.size() == 2, "TETHER BEGIN and END both survive queue pressure")
	if _tether_events.size() == 2:
		_expect(_tether_events[0].phase == InputIntent.Phase.BEGIN, "TETHER BEGIN is delivered first")
		_expect(_tether_events[1].phase == InputIntent.Phase.END, "TETHER END is not dropped at queue capacity")
	_expect(router._active_discrete.is_empty(), "TETHER owner is released after END")
	router.free()


func _test_tether_active_session_is_cleared_on_global_reset() -> void:
	_reset_capture()
	var router := _new_router()
	router.tether_phase_received.connect(_on_tether)
	router._on_intent_emitted(_make_intent(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, 1, 93))
	router._physics_process(0.016)
	_expect(router._active_discrete.size() == 1, "TETHER BEGIN tracks an active owner")
	router.reset_router(InputIntent.CancelReason.SCENE_CHANGED)
	_expect(router._active_discrete.is_empty(), "global reset clears active TETHER owner")
	router.free()


func _test_adapter_tether_region_removal_cancels_owner() -> void:
	_adapter_intents.clear()
	var adapter := _new_adapter()
	adapter.intent_emitted.connect(_on_adapter_intent)
	var tether_zone := _new_control(Vector2.ZERO, Vector2(160.0, 160.0))
	var region_id := adapter.register_region(InputIntent.Action.TETHER, tether_zone, 30)
	_expect(region_id > 0, "InputAdapter accepts TETHER regions")
	var key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 94)
	adapter._begin_pointer(key, 94, InputIntent.Source.TOUCH, 0, Vector2(80.0, 80.0))
	adapter.unregister_region(region_id)
	_expect(_adapter_intents.size() == 2, "TETHER region removal emits BEGIN then CANCEL")
	if _adapter_intents.size() == 2:
		_expect(_adapter_intents[0].action == InputIntent.Action.TETHER, "captured pointer retains TETHER ownership")
		_expect(_adapter_intents[1].phase == InputIntent.Phase.CANCEL, "removed TETHER owner receives CANCEL")
	adapter.free()
	tether_zone.free()


func _test_cancel_reason_validation() -> void:
	var invalid_cancel := InputIntent.new(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.CANCEL,
		Vector2.ZERO,
		1,
		InputIntent.Source.TOUCH,
		0,
		1,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)
	var valid_cancel := InputIntent.new(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.CANCEL,
		Vector2.ZERO,
		2,
		InputIntent.Source.TOUCH,
		0,
		1,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.TOUCH_CANCELLED
	)
	_expect(not invalid_cancel.is_valid(), "CANCEL without a reason is rejected")
	_expect(valid_cancel.is_valid(), "CANCEL with a valid reason is accepted")
	var invalid_mouse_pointer := InputIntent.new(
		InputIntent.Action.LOOK,
		InputIntent.Phase.UPDATE,
		Vector2.ZERO,
		3,
		InputIntent.Source.MOUSE,
		0,
		-2,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)
	var valid_mouse_pointer := InputIntent.new(
		InputIntent.Action.LOOK,
		InputIntent.Phase.UPDATE,
		Vector2.ZERO,
		4,
		InputIntent.Source.MOUSE,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)
	_expect(not invalid_mouse_pointer.is_valid(), "non-touch input rejects a physical pointer index")
	_expect(valid_mouse_pointer.is_valid(), "non-touch input uses the invalid-pointer sentinel")
	var invalid_move_cancel := InputIntent.new(
		InputIntent.Action.MOVE,
		InputIntent.Phase.CANCEL,
		Vector2(0.1, 0.0),
		5,
		InputIntent.Source.TOUCH,
		0,
		1,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.TOUCH_CANCELLED
	)
	_expect(not invalid_move_cancel.is_valid(), "terminal movement intent must carry a zero vector")


func _test_active_expression_cancel_preserved() -> void:
	_reset_capture()
	var router := _new_router()
	router.expression_phase_received.connect(_on_expression)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 1, 11
	))
	router._physics_process(0.016)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.CANCEL, 2, 11
	))
	router._on_intent_emitted(_make_cancel_all(3, InputIntent.CancelReason.FOCUS_LOST))

	_expect(_expression_events.size() == 2, "active expression receives BEGIN and CANCEL")
	if _expression_events.size() == 2:
		_expect(_expression_events[0].phase == InputIntent.Phase.BEGIN, "expression first phase is BEGIN")
		_expect(_expression_events[1].phase == InputIntent.Phase.CANCEL, "global reset does not swallow expression CANCEL")
	_expect(router._active_discrete.is_empty(), "cancelled expression owner is cleared")
	router.free()


func _test_active_jump_cancel_preserved() -> void:
	_reset_capture()
	var router := _new_router()
	router.jump_phase_received.connect(_on_jump)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.JUMP, InputIntent.Phase.BEGIN, 1, 21
	))
	router._physics_process(0.016)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.JUMP,
		InputIntent.Phase.CANCEL,
		2,
		21,
		Vector2.ZERO,
		InputIntent.CancelReason.APP_PAUSED
	))
	router._on_intent_emitted(_make_cancel_all(3, InputIntent.CancelReason.APP_PAUSED))

	_expect(_jump_events.size() == 2, "active jump receives BEGIN and CANCEL")
	if _jump_events.size() == 2:
		_expect(_jump_events[1].phase == InputIntent.Phase.CANCEL, "global reset preserves jump CANCEL")
		_expect(
			_jump_events[1].cancel_reason == InputIntent.CancelReason.APP_PAUSED,
			"jump CANCEL preserves application pause reason"
		)
	router.free()


func _test_global_reset_clears_active_without_fake_terminal() -> void:
	_reset_capture()
	var router := _new_router()
	router.expression_phase_received.connect(_on_expression)
	router.cancel_all_requested.connect(_on_cancel_all)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 1, 12
	))
	router._physics_process(0.016)
	router.reset_router(InputIntent.CancelReason.SCENE_CHANGED)

	_expect(_expression_events.size() == 1, "global reset does not invent an extra expression edge")
	_expect(router._active_discrete.is_empty(), "global reset clears active gesture tracking")
	_expect(
		_cancel_reasons == [InputIntent.CancelReason.SCENE_CHANGED],
		"global cancel signal carries the cancellation reason to all consumers"
	)
	router.free()


func _test_unstarted_expression_is_not_released() -> void:
	_reset_capture()
	var router := _new_router()
	router.expression_phase_received.connect(_on_expression)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 1, 13
	))
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.CANCEL, 2, 13
	))
	router._on_intent_emitted(_make_cancel_all(3, InputIntent.CancelReason.APP_PAUSED))

	_expect(_expression_events.is_empty(), "unprocessed BEGIN/CANCEL pair has no world effect")
	_expect(router._pending_discrete.is_empty(), "global reset clears unstarted discrete events")
	router.free()


func _test_completed_expression_end_is_preserved() -> void:
	_reset_capture()
	var router := _new_router()
	router.expression_phase_received.connect(_on_expression)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 1, 14
	))
	router._physics_process(0.016)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 2, 14
	))
	router._on_intent_emitted(_make_cancel_all(3, InputIntent.CancelReason.FOCUS_LOST))

	_expect(_expression_events.size() == 2, "completed expression terminal is delivered before reset")
	if _expression_events.size() == 2:
		_expect(_expression_events[1].phase == InputIntent.Phase.END, "completed END is not rewritten as CANCEL")
	router.free()


func _test_pending_interact_is_discarded_on_reset() -> void:
	_reset_capture()
	var router := _new_router()
	router.interact_requested.connect(_on_interact)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.INTERACT, InputIntent.Phase.BEGIN, 1, 15
	))
	router._on_intent_emitted(_make_cancel_all(2, InputIntent.CancelReason.UI_MODAL_OPENED))

	_expect(_interact_events.is_empty(), "pending interaction is not executed during global reset")
	router.free()


func _test_move_is_zeroed_on_reset() -> void:
	_reset_capture()
	var router := _new_router()
	router.move_intent_changed.connect(_on_move)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.MOVE, InputIntent.Phase.UPDATE, 1, 16, Vector2(0.8, -0.4)
	))
	router._physics_process(0.016)
	router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)
	router._physics_process(0.016)

	_expect(_move_events.size() == 2, "move update and reset are both emitted")
	if _move_events.size() == 2:
		_expect(_move_events[0].length() > 0.5, "move update preserves input vector")
		_expect(_move_events[1].is_zero_approx(), "move is zeroed on reset")
	router.free()


func _test_look_delta_is_discarded_on_reset() -> void:
	_reset_capture()
	var router := _new_router()
	router.look_delta_ready.connect(_on_look)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.LOOK, InputIntent.Phase.UPDATE, 1, 17, Vector2(0.1, 0.2)
	))
	router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)
	router._process(0.016)

	_expect(_look_events.is_empty(), "look delta is discarded on reset")
	router.free()


func _test_look_delta_carries_latest_sequence() -> void:
	_reset_capture()
	var router := _new_router()
	router.look_delta_ready.connect(_on_look)
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.LOOK, InputIntent.Phase.UPDATE, 1, 18, Vector2(0.1, 0.2)
	))
	router._on_intent_emitted(_make_intent(
		InputIntent.Action.LOOK, InputIntent.Phase.UPDATE, 2, 18, Vector2(0.3, -0.1)
	))
	router._process(0.016)

	_expect(_look_events.size() == 1, "look deltas are coalesced into one frame update")
	if _look_events.size() == 1:
		_expect(
			_look_events[0].is_equal_approx(Vector2(0.4, 0.1)),
			"coalesced look delta preserves accumulated movement"
		)
		_expect(
			_look_sequences == [2],
			"coalesced look delta carries the latest contributing sequence"
		)
	router.free()


func _test_adapter_owner_is_stable_across_regions() -> void:
	_adapter_intents.clear()
	var adapter := _new_adapter()
	adapter.intent_emitted.connect(_on_adapter_intent)

	var move_zone := _new_control(Vector2.ZERO, Vector2(200.0, 200.0))
	var look_zone := _new_control(Vector2(250.0, 0.0), Vector2(200.0, 200.0))
	adapter.register_region(InputIntent.Action.MOVE, move_zone)
	adapter.register_region(InputIntent.Action.LOOK, look_zone)

	var move_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 31)
	adapter._begin_pointer(
		move_key, 31, InputIntent.Source.TOUCH, 0, Vector2(150.0, 100.0)
	)
	var drag := InputEventScreenDrag.new()
	drag.device = 0
	drag.index = 31
	drag.position = Vector2(300.0, 100.0)
	drag.screen_relative = Vector2(20.0, 0.0)
	adapter._handle_screen_drag(drag)

	_expect(_adapter_intents.size() == 2, "captured pointer emits BEGIN and UPDATE")
	if _adapter_intents.size() == 2:
		_expect(
			_adapter_intents[0].action == InputIntent.Action.MOVE
			and _adapter_intents[1].action == InputIntent.Action.MOVE,
			"pointer remains MOVE after crossing into LOOK region"
		)

	var look_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 32)
	adapter._begin_pointer(
		look_key, 32, InputIntent.Source.TOUCH, 0, Vector2(300.0, 100.0)
	)
	_expect(
		_adapter_intents.size() == 3
		and _adapter_intents[2].action == InputIntent.Action.LOOK,
		"second pointer can independently acquire LOOK"
	)

	adapter._finish_pointer(move_key, InputIntent.Phase.END)
	adapter._finish_pointer(look_key, InputIntent.Phase.END)
	adapter.free()
	move_zone.free()
	look_zone.free()


func _test_dynamic_move_origin_never_routes_look() -> void:
	_adapter_intents.clear()
	var adapter := _new_adapter()
	adapter.intent_emitted.connect(_on_adapter_intent)
	var move_zone := _new_control(Vector2(20.0, 180.0), Vector2(360.0, 220.0))
	var look_zone := _new_control(Vector2(420.0, 0.0), Vector2(480.0, 400.0))
	adapter.register_region(InputIntent.Action.MOVE, move_zone, 10, false, true, 80.0)
	adapter.register_region(InputIntent.Action.LOOK, look_zone, 0)

	var move_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 61)
	adapter._begin_pointer(move_key, 61, InputIntent.Source.TOUCH, 0, Vector2(120.0, 300.0))
	var drag_move := InputEventScreenDrag.new()
	drag_move.device = 0
	drag_move.index = 61
	drag_move.position = Vector2(160.0, 300.0)
	drag_move.screen_relative = Vector2(40.0, 0.0)
	adapter._handle_screen_drag(drag_move)

	_expect(_adapter_intents.size() == 2, "dynamic MOVE pointer emits BEGIN and UPDATE")
	if _adapter_intents.size() == 2:
		_expect(_adapter_intents[0].action == InputIntent.Action.MOVE and _adapter_intents[1].action == InputIntent.Action.MOVE, "dynamic MOVE pointer never emits LOOK while crossing its own touch vector")
		_expect(_adapter_intents[1].vector2.x > 0.45, "dynamic joystick vector is measured from the initial touch position")

	var look_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 62)
	adapter._begin_pointer(look_key, 62, InputIntent.Source.TOUCH, 0, Vector2(600.0, 200.0))
	var drag_look := InputEventScreenDrag.new()
	drag_look.device = 0
	drag_look.index = 62
	drag_look.position = Vector2(630.0, 200.0)
	drag_look.screen_relative = Vector2(30.0, 0.0)
	adapter._handle_screen_drag(drag_look)

	_expect(_adapter_intents.size() == 4, "second pointer independently emits LOOK BEGIN and UPDATE")
	if _adapter_intents.size() == 4:
		_expect(_adapter_intents[2].action == InputIntent.Action.LOOK and _adapter_intents[3].action == InputIntent.Action.LOOK, "right-side pointer remains LOOK")
	adapter._finish_pointer(move_key, InputIntent.Phase.END)
	adapter._finish_pointer(look_key, InputIntent.Phase.END)
	adapter.free()
	move_zone.free()
	look_zone.free()


func _test_adapter_rejects_second_same_action_owner() -> void:
	_adapter_intents.clear()
	var adapter := _new_adapter()
	adapter.intent_emitted.connect(_on_adapter_intent)
	var move_zone := _new_control(Vector2.ZERO, Vector2(200.0, 200.0))
	adapter.register_region(InputIntent.Action.MOVE, move_zone)

	var first_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 41)
	var second_key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 42)
	adapter._begin_pointer(
		first_key, 41, InputIntent.Source.TOUCH, 0, Vector2(100.0, 100.0)
	)
	adapter._begin_pointer(
		second_key, 42, InputIntent.Source.TOUCH, 0, Vector2(100.0, 100.0)
	)
	adapter._finish_pointer(second_key, InputIntent.Phase.END)

	_expect(_adapter_intents.size() == 1, "second same-action pointer does not steal the owner")
	if _adapter_intents.size() == 1:
		_expect(_adapter_intents[0].action == InputIntent.Action.MOVE, "only the original MOVE owner emits")
	adapter._finish_pointer(first_key, InputIntent.Phase.END)
	adapter.free()
	move_zone.free()


func _test_adapter_region_removal_cancels_owner() -> void:
	_adapter_intents.clear()
	var adapter := _new_adapter()
	adapter.intent_emitted.connect(_on_adapter_intent)
	var expression_zone := _new_control(Vector2.ZERO, Vector2(160.0, 160.0))
	var region_id := adapter.register_region(InputIntent.Action.EXPRESSION, expression_zone)
	var key := adapter._make_pointer_key(InputIntent.Source.TOUCH, 0, 51)
	adapter._begin_pointer(
		key, 51, InputIntent.Source.TOUCH, 0, Vector2(80.0, 80.0)
	)
	adapter.unregister_region(region_id)

	_expect(_adapter_intents.size() == 2, "removing an input region terminates its active owner")
	if _adapter_intents.size() == 2:
		_expect(_adapter_intents[1].phase == InputIntent.Phase.CANCEL, "removed owner receives CANCEL")
		_expect(
			_adapter_intents[1].cancel_reason == InputIntent.CancelReason.OWNER_REMOVED,
			"removed owner receives OWNER_REMOVED reason"
		)
	var second_region_id := adapter.register_region(InputIntent.Action.EXPRESSION, expression_zone)
	_expect(second_region_id > region_id, "unregistered Control can be safely registered again")
	adapter.unregister_region(second_region_id)
	adapter.free()
	expression_zone.free()


func _test_router_get_adapter_returns_bound_instance() -> void:
	var adapter := _new_adapter()
	var router := InputRouter.new()
	root.add_child(router)
	router.adapter_path = adapter.get_path()
	router._bind_adapter()
	_expect(router.get_adapter() == adapter, "router getter returns the currently bound adapter instance")
	router.free()
	adapter.free()


func _new_adapter() -> InputAdapter:
	var adapter := InputAdapter.new()
	adapter.consume_captured_events = false
	root.add_child(adapter)
	return adapter


func _new_control(position: Vector2, control_size: Vector2) -> Control:
	var control := Control.new()
	control.position = position
	control.size = control_size
	root.add_child(control)
	return control


func _new_router() -> InputRouter:
	return InputRouter.new()


func _make_intent(
	action: int,
	phase: int,
	sequence: int,
	pointer_id: int,
	vector: Vector2 = Vector2.ZERO,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> InputIntent:
	var resolved_cancel_reason := cancel_reason
	if phase == InputIntent.Phase.CANCEL and resolved_cancel_reason == InputIntent.CancelReason.NONE:
		resolved_cancel_reason = InputIntent.CancelReason.TOUCH_CANCELLED

	return InputIntent.new(
		action,
		phase,
		vector,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		resolved_cancel_reason
	)


func _make_cancel_all(sequence: int, reason: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.CANCEL_ALL,
		InputIntent.Phase.CANCEL,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.SYSTEM,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec(),
		reason
	)


func _reset_capture() -> void:
	_expression_events.clear()
	_tether_events.clear()
	_jump_events.clear()
	_interact_events.clear()
	_move_events.clear()
	_look_events.clear()
	_look_sequences.clear()
	_cancel_reasons.clear()
	_adapter_intents.clear()


func _on_expression(intent: InputIntent) -> void:
	_expression_events.append(intent)


func _on_tether(intent: InputIntent) -> void:
	_tether_events.append(intent)


func _on_jump(intent: InputIntent) -> void:
	_jump_events.append(intent)


func _on_interact(intent: InputIntent) -> void:
	_interact_events.append(intent)


func _on_move(direction: Vector2, _sequence: int) -> void:
	_move_events.append(direction)


func _on_look(delta: Vector2, sequence: int) -> void:
	_look_events.append(delta)
	_look_sequences.append(sequence)


func _on_cancel_all(reason: int) -> void:
	_cancel_reasons.append(reason)


func _on_adapter_intent(intent: InputIntent) -> void:
	_adapter_intents.append(intent)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
