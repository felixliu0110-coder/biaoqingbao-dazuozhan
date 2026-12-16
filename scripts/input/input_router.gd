extends Node
class_name InputRouter
## 将 InputIntent 路由为玩法模块可消费的语义信号。
## 本节点不读取屏幕坐标，不操作 Control，也不修改任何世界对象。

signal move_intent_changed(direction: Vector2, sequence: int)
signal look_delta_ready(delta: Vector2, sequence: int)
signal jump_phase_received(intent: InputIntent)
signal interact_requested(intent: InputIntent)
signal expression_phase_received(intent: InputIntent)
signal tether_phase_received(intent: InputIntent)
signal cancel_all_requested(reason: int)
signal input_diagnostic(code: StringName, details: Dictionary)

@export var adapter_path: NodePath
@export_range(8, 256, 1) var max_pending_discrete_events: int = 64

var _adapter: InputAdapter
var _pending_discrete: Array[InputIntent] = []
var _latest_move: Vector2 = Vector2.ZERO
var _move_sequence: int = 0
var _move_dirty: bool = false
var _pending_look_delta: Vector2 = Vector2.ZERO
var _pending_look_sequence: int = 0
var _last_received_sequence: int = 0
var _active_discrete: Dictionary = {}
var _has_completed_ready: bool = false


func _ready() -> void:
	_has_completed_ready = true
	_bind_adapter()


func _enter_tree() -> void:
	if _has_completed_ready:
		call_deferred("_bind_adapter_after_enter_tree")


func _exit_tree() -> void:
	if is_instance_valid(_adapter):
		# Cancel captured pointers while the adapter signal is still connected;
		# the emitted CANCEL_ALL performs the router reset exactly once.
		_adapter.cancel_all(InputIntent.CancelReason.INPUT_DISABLED)
		if _adapter.intent_emitted.is_connected(_on_intent_emitted):
			_adapter.intent_emitted.disconnect(_on_intent_emitted)
	else:
		reset_router(InputIntent.CancelReason.INPUT_DISABLED)


func _bind_adapter_after_enter_tree() -> void:
	if is_inside_tree():
		_bind_adapter()


func _bind_adapter() -> void:
	if adapter_path.is_empty():
		_diagnostic(&"adapter_path_missing", {})
		return
	var candidate := get_node_or_null(adapter_path)
	if not candidate is InputAdapter:
		_diagnostic(&"adapter_node_invalid", {"path": str(adapter_path)})
		return
	if is_instance_valid(_adapter) and _adapter != candidate:
		if _adapter.intent_emitted.is_connected(_on_intent_emitted):
			_adapter.intent_emitted.disconnect(_on_intent_emitted)
	_adapter = candidate as InputAdapter
	if not _adapter.intent_emitted.is_connected(_on_intent_emitted):
		_adapter.intent_emitted.connect(_on_intent_emitted)


## 只读返回当前绑定的 InputAdapter 实例；不提供 setter，也不转发选择请求。
func get_adapter() -> InputAdapter:
	return _adapter


func _process(_delta: float) -> void:
	if _pending_look_delta.is_zero_approx():
		return

	var delta := _pending_look_delta
	var sequence := _pending_look_sequence
	_pending_look_delta = Vector2.ZERO
	_pending_look_sequence = 0
	look_delta_ready.emit(delta, sequence)


func _physics_process(_delta: float) -> void:
	if _move_dirty:
		move_intent_changed.emit(_latest_move, _move_sequence)
		_move_dirty = false

	if _pending_discrete.is_empty():
		return

	var events := _pending_discrete
	_pending_discrete = []

	for intent in events:
		_route_discrete_intent(intent)


## 场景切换、模态 UI 或玩家控制权变化时可由上层主动清理路由缓存。
func reset_router(reason: int = InputIntent.CancelReason.INPUT_DISABLED) -> void:
	if reason <= InputIntent.CancelReason.NONE or reason > InputIntent.CancelReason.OWNER_REMOVED:
		reason = InputIntent.CancelReason.INPUT_DISABLED

	_cancel_active_discrete(reason)
	_pending_discrete.clear()
	_pending_look_delta = Vector2.ZERO
	_pending_look_sequence = 0
	_latest_move = Vector2.ZERO
	_move_dirty = true
	cancel_all_requested.emit(reason)


func _cancel_active_discrete(reason: int) -> void:
	var pending_terminals: Dictionary = {}
	for intent in _pending_discrete:
		if intent.action != InputIntent.Action.JUMP and intent.action != InputIntent.Action.EXPRESSION and intent.action != InputIntent.Action.TETHER:
			continue
		if intent.phase != InputIntent.Phase.END and intent.phase != InputIntent.Phase.CANCEL:
			continue

		var key := _discrete_key(intent)
		if _active_discrete.has(key):
			pending_terminals[key] = intent

	var active_keys: Array = _active_discrete.keys()
	for key in active_keys:
		if pending_terminals.has(key):
			_route_discrete_intent(pending_terminals[key])
			continue

		# No terminal event was queued. The global cancel signal below is the
		# authoritative cancellation path for consumers that still hold state.
		_active_discrete.erase(key)


func _on_intent_emitted(intent: InputIntent) -> void:
	if not is_instance_valid(intent):
		_diagnostic(&"null_intent", {})
		return

	if not intent.is_valid():
		_diagnostic(&"invalid_intent", {
			"sequence": intent.sequence,
			"action": intent.action,
			"phase": intent.phase,
		})
		return

	if intent.sequence <= _last_received_sequence:
		_diagnostic(&"non_monotonic_sequence", {
			"received": intent.sequence,
			"last_received": _last_received_sequence,
		})
		return

	_last_received_sequence = intent.sequence

	match intent.action:
		InputIntent.Action.MOVE:
			_latest_move = intent.vector2
			_move_sequence = intent.sequence
			_move_dirty = true

		InputIntent.Action.LOOK:
			if intent.phase == InputIntent.Phase.UPDATE:
				_pending_look_delta += intent.vector2
				_pending_look_sequence = intent.sequence

		InputIntent.Action.JUMP:
			_enqueue_discrete(intent)

		InputIntent.Action.INTERACT:
			if intent.phase == InputIntent.Phase.BEGIN:
				_enqueue_discrete(intent)

		InputIntent.Action.EXPRESSION, InputIntent.Action.TETHER:
			_enqueue_discrete(intent)

		InputIntent.Action.CANCEL_ALL:
			reset_router(intent.cancel_reason)


func _enqueue_discrete(intent: InputIntent) -> void:
	if _pending_discrete.size() >= max_pending_discrete_events:
		var is_terminal := intent.phase == InputIntent.Phase.END or intent.phase == InputIntent.Phase.CANCEL
		_diagnostic(&"discrete_queue_overflow", {
			"sequence": intent.sequence,
			"action": intent.action,
			"phase": intent.phase,
			"queue_size": _pending_discrete.size(),
			"terminal_reserved": is_terminal,
		})
		# The configured limit is soft for terminal edges. Losing END/CANCEL can
		# strand a held action; reject new starts rather than terminal events.
		if not is_terminal:
			return

	_pending_discrete.append(intent.duplicate_intent())


func _route_discrete_intent(intent: InputIntent) -> void:
	match intent.action:
		InputIntent.Action.JUMP:
			_track_discrete_lifecycle(intent)
			jump_phase_received.emit(intent)

		InputIntent.Action.INTERACT:
			if intent.phase == InputIntent.Phase.BEGIN:
				interact_requested.emit(intent)

		InputIntent.Action.EXPRESSION:
			_track_discrete_lifecycle(intent)
			expression_phase_received.emit(intent)

		InputIntent.Action.TETHER:
			_track_discrete_lifecycle(intent)
			tether_phase_received.emit(intent)


func _track_discrete_lifecycle(intent: InputIntent) -> void:
	var key := _discrete_key(intent)
	if intent.phase == InputIntent.Phase.BEGIN:
		_active_discrete[key] = intent.duplicate_intent()
	elif intent.phase == InputIntent.Phase.END or intent.phase == InputIntent.Phase.CANCEL:
		_active_discrete.erase(key)


func _discrete_key(intent: InputIntent) -> String:
	return "%d:%d:%d:%d" % [
		intent.action,
		intent.source,
		intent.device_id,
		intent.pointer_id,
	]


func _diagnostic(code: StringName, details: Dictionary) -> void:
	input_diagnostic.emit(code, details)
