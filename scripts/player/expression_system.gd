extends Node
class_name ExpressionSystem
## 统一表达入口。只有匹配的有效 END 才能生成 pulse_token。

signal expression_started(expression_id: StringName, input_sequence: int)
signal expression_cancelled(expression_id: StringName, input_sequence: int, reason: int)
signal pulse_released(pulse_token: StringName, expression_id: StringName, input_sequence: int, actor_id: String)
signal expression_rejected(code: StringName, input_sequence: int)

@export var equipped_expression_id: StringName = ExpressionIds.LAUGH
@export_range(0.0, 3.0, 0.05) var release_cooldown_seconds: float = 0.65
@export_range(0.5, 10.0, 0.5) var maximum_hold_seconds: float = 4.0

var _active_expression_id: StringName = &""
var _active_input_sequence: int = 0
var _active_owner_key: String = ""
var _active_actor_id: String = ""
var _begin_timestamp_usec: int = 0
var _next_allowed_usec: int = 0
var _last_begin_sequence: int = 0
var _pulse_serial: int = 0


func handle_expression_intent(intent: InputIntent, actor_id: String) -> void:
	if not is_instance_valid(intent) or intent.action != InputIntent.Action.EXPRESSION:
		return

	var owner_key := _owner_key(intent)
	match intent.phase:
		InputIntent.Phase.BEGIN:
			_begin_expression(intent, owner_key, actor_id)
		InputIntent.Phase.END:
			_release_expression(intent, owner_key)
		InputIntent.Phase.CANCEL:
			_cancel_expression(intent, owner_key)


## 装备选择请求入口：合法 ID → 空身份 → busy → 相同装备幂等 → 内部更新。
func request_expression_selection(expression_id: StringName, actor_id: String) -> bool:
	if expression_id != ExpressionIds.LAUGH and expression_id != ExpressionIds.SKEPTIC:
		expression_rejected.emit(&"unsupported_expression", 0)
		return false
	if actor_id.is_empty():
		expression_rejected.emit(&"actor_identity_missing", 0)
		return false
	if _active_input_sequence != 0:
		return false
	if equipped_expression_id == expression_id:
		return true
	return _set_equipped_expression_internal(expression_id)


func _set_equipped_expression_internal(expression_id: StringName) -> bool:
	equipped_expression_id = expression_id
	return true


func cancel_input(reason: int = InputIntent.CancelReason.INPUT_DISABLED) -> void:
	if _active_input_sequence == 0:
		return
	expression_cancelled.emit(
		_active_expression_id,
		_active_input_sequence,
		reason
	)
	_clear_active()


func _begin_expression(intent: InputIntent, owner_key: String, actor_id: String) -> void:
	if actor_id.is_empty():
		expression_rejected.emit(&"actor_identity_missing", intent.sequence)
		return
	if intent.sequence <= _last_begin_sequence:
		expression_rejected.emit(&"stale_sequence", intent.sequence)
		return
	_last_begin_sequence = intent.sequence

	if _active_input_sequence != 0:
		expression_rejected.emit(&"expression_busy", intent.sequence)
		return
	if equipped_expression_id != ExpressionIds.LAUGH and equipped_expression_id != ExpressionIds.SKEPTIC:
		expression_rejected.emit(&"no_expression_equipped", intent.sequence)
		return
	if Time.get_ticks_usec() < _next_allowed_usec:
		expression_rejected.emit(&"cooldown", intent.sequence)
		return

	_active_expression_id = equipped_expression_id
	_active_input_sequence = intent.sequence
	_active_owner_key = owner_key
	_active_actor_id = actor_id
	_begin_timestamp_usec = Time.get_ticks_usec()
	expression_started.emit(_active_expression_id, _active_input_sequence)


func _release_expression(intent: InputIntent, owner_key: String) -> void:
	if _active_input_sequence == 0 or owner_key != _active_owner_key:
		return

	var expression_id := _active_expression_id
	var input_sequence := _active_input_sequence
	var actor_id := _active_actor_id
	var held_usec := Time.get_ticks_usec() - _begin_timestamp_usec
	_clear_active()

	if held_usec > int(maximum_hold_seconds * 1000000.0):
		expression_rejected.emit(&"hold_too_long", intent.sequence)
		return

	_pulse_serial += 1
	var pulse_token := StringName(
		"%s:%d:%d" % [String(expression_id), input_sequence, _pulse_serial]
	)
	_next_allowed_usec = Time.get_ticks_usec() + int(release_cooldown_seconds * 1000000.0)
	pulse_released.emit(pulse_token, expression_id, input_sequence, actor_id)


func _cancel_expression(intent: InputIntent, owner_key: String) -> void:
	if _active_input_sequence == 0 or owner_key != _active_owner_key:
		return
	expression_cancelled.emit(
		_active_expression_id,
		_active_input_sequence,
		intent.cancel_reason
	)
	_clear_active()


func _clear_active() -> void:
	_active_expression_id = &""
	_active_input_sequence = 0
	_active_owner_key = ""
	_active_actor_id = ""
	_begin_timestamp_usec = 0


func _owner_key(intent: InputIntent) -> String:
	return "%d:%d:%d" % [intent.source, intent.device_id, intent.pointer_id]
