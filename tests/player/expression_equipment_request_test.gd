extends SceneTree

## B2-01 批次 B：装备选择请求入口（ExpressionSystem.request_expression_selection）
## 与 InputAdapter 选择信号单元测试。
## 覆盖：成功 / 非法 ID / 空身份 / busy 无事件 / 相同装备幂等 / Adapter 信号转发。

var _passed: int = 0
var _failed: int = 0
var _rejections: Array[StringName] = []
var _rejection_sequences: Array[int] = []
var _adapter_requests: Array[StringName] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_selection_succeeds_with_valid_identity()
	_test_unsupported_id_is_rejected()
	_test_missing_identity_is_rejected()
	_test_busy_request_is_rejected_without_event()
	_test_same_equipment_is_idempotent()
	_test_adapter_emits_selection_signal()
	_test_adapter_request_carries_no_identity()

	print("")
	print("Expression equipment request tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _new_system() -> ExpressionSystem:
	_rejections.clear()
	_rejection_sequences.clear()
	var expression := ExpressionSystem.new()
	expression.release_cooldown_seconds = 0.0
	root.add_child(expression)
	expression.expression_rejected.connect(_on_expression_rejected)
	return expression


func _new_adapter() -> InputAdapter:
	var adapter := InputAdapter.new()
	adapter.consume_captured_events = false
	root.add_child(adapter)
	adapter.expression_selection_requested.connect(_on_adapter_selection_requested)
	return adapter


func _test_selection_succeeds_with_valid_identity() -> void:
	var expression := _new_system()
	_expect(
		expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"),
		"selection succeeds with a valid expression id and actor"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.SKEPTIC,
		"selected expression id is retained"
	)
	expression.free()


func _test_unsupported_id_is_rejected() -> void:
	var expression := _new_system()
	var before := expression.equipped_expression_id
	_expect(
		not expression.request_expression_selection(&"unknown_expression", "player"),
		"unsupported expression id is rejected"
	)
	_expect(
		expression.equipped_expression_id == before,
		"rejected unsupported id does not change equipment"
	)
	_expect(
		_rejections.size() == 1 and _rejections[0] == &"unsupported_expression",
		"unsupported id emits exactly one unsupported_expression rejection"
	)
	_expect(
		_rejection_sequences.size() == 1 and _rejection_sequences[0] == 0,
		"unsupported id rejection carries sequence 0"
	)
	expression.free()


func _test_missing_identity_is_rejected() -> void:
	var expression := _new_system()
	var before := expression.equipped_expression_id
	_expect(
		not expression.request_expression_selection(ExpressionIds.SKEPTIC, ""),
		"empty actor identity is rejected"
	)
	_expect(
		expression.equipped_expression_id == before,
		"rejected missing identity does not change equipment"
	)
	_expect(
		_rejections.size() == 1 and _rejections[0] == &"actor_identity_missing",
		"missing identity emits exactly one actor_identity_missing rejection"
	)
	_expect(
		_rejection_sequences.size() == 1 and _rejection_sequences[0] == 0,
		"missing identity rejection carries sequence 0"
	)
	expression.free()


func _test_busy_request_is_rejected_without_event() -> void:
	var expression := _new_system()
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1, 31), "player")
	_expect(expression._active_input_sequence != 0, "fixture opens an active expression")
	_rejections.clear()
	var before := expression.equipped_expression_id
	_expect(
		not expression.request_expression_selection(ExpressionIds.SKEPTIC, "player"),
		"busy expression rejects a selection switch"
	)
	_expect(
		expression.equipped_expression_id == before,
		"busy rejected switch preserves equipment"
	)
	_expect(_rejections.is_empty() and _rejection_sequences.is_empty(), "busy rejection emits no rejection event")
	expression.free()


func _test_same_equipment_is_idempotent() -> void:
	var expression := _new_system()
	_expect(
		expression.request_expression_selection(ExpressionIds.LAUGH, "player"),
		"initial laugh selection succeeds"
	)
	_rejections.clear()
	_expect(
		expression.request_expression_selection(ExpressionIds.LAUGH, "player"),
		"re-selecting the same equipment succeeds"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.LAUGH,
		"idempotent selection keeps the same equipment"
	)
	_expect(_rejections.is_empty() and _rejection_sequences.is_empty(), "idempotent selection emits no rejection event")
	expression.free()


func _test_adapter_emits_selection_signal() -> void:
	_adapter_requests.clear()
	var adapter := _new_adapter()
	adapter.request_expression_selection(ExpressionIds.SKEPTIC)
	_expect(
		_adapter_requests.size() == 1,
		"adapter forwards the selection request to its signal"
	)
	if _adapter_requests.size() == 1:
		_expect(
			_adapter_requests[0] == ExpressionIds.SKEPTIC,
			"adapter signal carries the requested expression id"
		)
	adapter.free()


func _test_adapter_request_carries_no_identity() -> void:
	_adapter_requests.clear()
	var adapter := _new_adapter()
	# 请求方法签名只接收 expression_id；Adapter 不持有、不传递 actor_id。
	adapter.request_expression_selection(ExpressionIds.LAUGH)
	_expect(
		_adapter_requests.size() == 1 and _adapter_requests[0] == ExpressionIds.LAUGH,
		"adapter selection request carries only the expression id"
	)
	adapter.free()


func _intent(phase: int, sequence: int, pointer_id: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)


func _on_expression_rejected(code: StringName, input_sequence: int) -> void:
	_rejections.append(code)
	_rejection_sequences.append(input_sequence)


func _on_adapter_selection_requested(expression_id: StringName) -> void:
	_adapter_requests.append(expression_id)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
