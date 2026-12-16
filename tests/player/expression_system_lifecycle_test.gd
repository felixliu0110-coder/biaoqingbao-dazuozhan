extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _pulse_events: Array[Dictionary] = []
var _rejections: Array[StringName] = []
var _started_events: Array[Dictionary] = []
var _cancelled_events: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_laugh_equipment()
	_test_skeptic_equipment()
	_test_unsupported_expression_rejected()
	_test_laugh_begin_end_preserves_id()
	_test_skeptic_begin_end_preserves_id()
	_test_end_preserves_expression_id()
	_test_end_emits_only_one_pulse()
	_test_cancel_emits_no_pulse()
	_test_active_expression_cannot_be_switched()
	_test_active_expression_rejects_second_begin()
	_test_stale_begin_sequence_rejected()
	_test_cooldown_protection()
	_test_owner_key_protection()
	_test_hold_timeout_protection()
	_test_global_cancel_protection()

	print("")
	print("Expression system lifecycle tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _new_system() -> ExpressionSystem:
	_pulse_events.clear()
	_rejections.clear()
	_started_events.clear()
	_cancelled_events.clear()
	var expression := ExpressionSystem.new()
	expression.release_cooldown_seconds = 0.0
	root.add_child(expression)
	expression.pulse_released.connect(_on_pulse_released)
	expression.expression_rejected.connect(_on_expression_rejected)
	expression.expression_started.connect(_on_expression_started)
	expression.expression_cancelled.connect(_on_expression_cancelled)
	return expression


func _test_laugh_equipment() -> void:
	var expression := _new_system()
	_expect(expression.request_expression_selection(ExpressionIds.LAUGH, "player"), "T01 laugh expression can be equipped")
	_expect(expression.equipped_expression_id == ExpressionIds.LAUGH, "T01 equipped laugh ID is retained")
	expression.free()


func _test_skeptic_equipment() -> void:
	var expression := _new_system()
	_expect(expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"), "T02 skeptic expression can be equipped")
	_expect(expression.equipped_expression_id == ExpressionIds.SKEPTIC, "T02 equipped skeptic ID is retained")
	expression.free()


func _test_unsupported_expression_rejected() -> void:
	var expression := _new_system()
	_expect(not expression.request_expression_selection(&"unknown_expression", "player"), "T03 unsupported expression ID is rejected")
	_expect(_rejections.has(&"unsupported_expression"), "T03 unsupported expression rejection is reported")
	expression.free()


func _test_laugh_begin_end_preserves_id() -> void:
	var expression := _new_system()
	_expect(expression.request_expression_selection(ExpressionIds.LAUGH, "player"), "T04 laugh setup succeeds")
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 11), "player")
	_expect(
		_started_events.size() == 1 and _started_events[0]["expression_id"] == ExpressionIds.LAUGH,
		"T04 laugh BEGIN starts the equipped laugh expression"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 11), "player")
	_expect(
		_pulse_events.size() == 1 and _pulse_events[0]["expression_id"] == ExpressionIds.LAUGH,
		"T04 laugh END releases a pulse carrying the laugh ID"
	)
	expression.free()


func _test_skeptic_begin_end_preserves_id() -> void:
	var expression := _new_system()
	_expect(expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"), "T05 skeptic setup succeeds")
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 12), "player")
	_expect(
		_started_events.size() == 1 and _started_events[0]["expression_id"] == ExpressionIds.SKEPTIC,
		"T05 skeptic BEGIN starts the equipped skeptic expression"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 12), "player")
	_expect(
		_pulse_events.size() == 1 and _pulse_events[0]["expression_id"] == ExpressionIds.SKEPTIC,
		"T05 skeptic END releases a pulse carrying the skeptic ID"
	)
	expression.free()


func _test_end_preserves_expression_id() -> void:
	var expression := _new_system()
	for expression_id in [ExpressionIds.LAUGH, ExpressionIds.SKEPTIC]:
		_expect(expression.request_expression_selection(expression_id, "player"), "T06 expression setup succeeds: " + String(expression_id))
		var pointer_id := 20 if expression_id == ExpressionIds.LAUGH else 21
		var sequence := 1 if expression_id == ExpressionIds.LAUGH else 3
		expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, sequence, pointer_id), "player")
		expression.handle_expression_intent(_intent(InputIntent.Phase.END, sequence + 1, pointer_id), "player")
		_expect(
			_pulse_events.size() == (1 if expression_id == ExpressionIds.LAUGH else 2)
			and _pulse_events[-1]["expression_id"] == expression_id,
			"T06 END pulse retains its BEGIN expression ID: " + String(expression_id)
		)
	expression.free()


func _test_end_emits_only_one_pulse() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 31), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 31), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 3, 31), "player")
	_expect(_pulse_events.size() == 1, "T07 one valid END emits exactly one pulse; duplicate END is ignored")
	expression.free()


func _test_cancel_emits_no_pulse() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 41), "player")
	expression.handle_expression_intent(
		_intent(InputIntent.Phase.CANCEL, 2, 41, InputIntent.CancelReason.TOUCH_CANCELLED), "player"
	)
	_expect(_pulse_events.is_empty(), "T08 CANCEL never emits a pulse")
	_expect(expression._active_input_sequence == 0, "T08 CANCEL clears the active expression")
	_expect(_cancelled_events.size() == 1, "T08 CANCEL emits one cancellation event")
	expression.free()


func _test_active_expression_cannot_be_switched() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 51), "player")
	_expect(
		not expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"),
		"T09 active laugh cannot be switched to skeptic"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.LAUGH,
		"T09 rejected switch preserves the equipped laugh ID"
	)
	expression.handle_expression_intent(
		_intent(InputIntent.Phase.CANCEL, 2, 51, InputIntent.CancelReason.TOUCH_CANCELLED), "player"
	)
	_expect(
		expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"),
		"T09 equipment can switch after the active gesture is cancelled"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 3, 52), "player")
	_expect(
		not expression.request_expression_selection(ExpressionIds.LAUGH, "player"),
		"T09 active skeptic cannot be switched back to laugh"
	)
	expression.free()


func _test_active_expression_rejects_second_begin() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 61), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 2, 62), "player")
	_expect(
		expression._active_input_sequence == 1 and _rejections.has(&"expression_busy"),
		"T10 second BEGIN is rejected without replacing the active gesture"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 3, 61), "player")
	_expect(_pulse_events.size() == 1, "T10 original owner can still complete the active gesture")
	expression.free()


func _test_stale_begin_sequence_rejected() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 5, 71), "player")
	expression.handle_expression_intent(
		_intent(InputIntent.Phase.CANCEL, 6, 71, InputIntent.CancelReason.TOUCH_CANCELLED), "player"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 4, 72), "player")
	_expect(
		_rejections.has(&"stale_sequence") and expression._active_input_sequence == 0,
		"T11 stale BEGIN sequence is rejected without opening a gesture"
	)
	expression.free()


func _test_cooldown_protection() -> void:
	var expression := _new_system()
	expression.release_cooldown_seconds = 30.0
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 81), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 81), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 3, 82), "player")
	_expect(
		_rejections.has(&"cooldown") and expression._active_input_sequence == 0,
		"T12 cooldown prevents a new BEGIN"
	)
	expression.free()


func _test_owner_key_protection() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 91), "player")
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 92), "player")
	_expect(
		_pulse_events.is_empty() and expression._active_input_sequence == 1,
		"T13 END from a different pointer cannot release another owner's gesture"
	)
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 3, 91), "player")
	_expect(
		_pulse_events.size() == 1 and expression._active_input_sequence == 0,
		"T13 matching pointer owner can release its own gesture"
	)
	expression.free()


func _test_hold_timeout_protection() -> void:
	var expression := _new_system()
	expression.maximum_hold_seconds = 0.5
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 101), "player")
	expression._begin_timestamp_usec = Time.get_ticks_usec() - 1000000
	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2, 101), "player")
	_expect(
		_rejections.has(&"hold_too_long") and _pulse_events.is_empty(),
		"T14 hold timeout rejects the release without creating a pulse"
	)
	_expect(expression._active_input_sequence == 0, "T14 hold timeout clears the active gesture")
	expression.free()


func _test_global_cancel_protection() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 111), "player")
	expression.cancel_input(InputIntent.CancelReason.APP_PAUSED)
	_expect(
		_cancelled_events.size() == 1
		and _cancelled_events[0]["reason"] == InputIntent.CancelReason.APP_PAUSED,
		"global cancel preserves its cancellation reason"
	)
	_expect(
		_pulse_events.is_empty() and expression._active_input_sequence == 0,
		"global cancel clears the gesture without emitting a pulse"
	)
	expression.free()


func _intent(
	phase: int,
	sequence: int,
	pointer_id: int,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		cancel_reason
	)


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	input_sequence: int,
	actor_id: String
) -> void:
	_pulse_events.append({
		"token": pulse_token,
		"expression_id": expression_id,
		"sequence": input_sequence,
		"actor_id": actor_id,
	})


func _on_expression_rejected(code: StringName, _input_sequence: int) -> void:
	_rejections.append(code)


func _on_expression_started(expression_id: StringName, input_sequence: int) -> void:
	_started_events.append({
		"expression_id": expression_id,
		"sequence": input_sequence,
	})


func _on_expression_cancelled(
	expression_id: StringName,
	input_sequence: int,
	reason: int
) -> void:
	_cancelled_events.append({
		"expression_id": expression_id,
		"sequence": input_sequence,
		"reason": reason,
	})


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
