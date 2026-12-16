extends Node
class_name PlayerInputBridge
## 只负责输入信号接线；不拥有动作状态，不写物理属性或世界对象。

signal bridge_diagnostic(code: StringName, details: Dictionary)

@export var router_path: NodePath
@export var player_state_path: NodePath
@export var camera_controller_path: NodePath
@export var motor_path: NodePath
@export var interaction_system_path: NodePath
@export var expression_system_path: NodePath
@export var tether_session_controller_path: NodePath
@export var actor_identity_path: NodePath

var _router: InputRouter
var _player_state: PlayerState
var _camera_controller: Node
var _motor: CharacterMotor
var _interaction_system: Node
var _expression_system: Node
var _adapter: InputAdapter
var _tether_session_controller: Node
var _has_completed_ready: bool = false


func _ready() -> void:
	_has_completed_ready = true
	_router = _resolve_node(router_path) as InputRouter
	_player_state = _resolve_node(player_state_path) as PlayerState
	_camera_controller = _resolve_node(camera_controller_path)
	_motor = _resolve_node(motor_path) as CharacterMotor
	_interaction_system = _resolve_node(interaction_system_path)
	_expression_system = _resolve_node(expression_system_path)
	_tether_session_controller = _resolve_node(tether_session_controller_path)

	if not is_instance_valid(_router):
		_diagnostic(&"router_missing", {"path": str(router_path)})
		return
	if not is_instance_valid(_player_state) or not is_instance_valid(_motor):
		_diagnostic(&"player_runtime_missing", {
			"player_state": is_instance_valid(_player_state),
			"motor": is_instance_valid(_motor),
		})
		return

	_player_state.bind_runtime(_motor, _camera_controller)
	_connect_router_signals()
	_bind_adapter()


func _enter_tree() -> void:
	# _ready() is one-shot for a Node instance. A detached bridge must rebind
	# after it re-enters the tree, once its sibling services are available.
	if _has_completed_ready:
		call_deferred("_rebind_after_enter_tree")


func _exit_tree() -> void:
	if is_instance_valid(_router):
		# Clear queued intents before detaching; otherwise a pending MOVE or
		# discrete action could be delivered to a later bridge incarnation.
		_router.reset_router(InputIntent.CancelReason.INPUT_DISABLED)
	else:
		cancel_all(InputIntent.CancelReason.INPUT_DISABLED)
	_disconnect_router_signals()
	_disconnect_adapter_signal()


func _rebind_after_enter_tree() -> void:
	if not is_inside_tree():
		return
	_router = _resolve_node(router_path) as InputRouter
	_player_state = _resolve_node(player_state_path) as PlayerState
	_camera_controller = _resolve_node(camera_controller_path)
	_motor = _resolve_node(motor_path) as CharacterMotor
	_interaction_system = _resolve_node(interaction_system_path)
	_expression_system = _resolve_node(expression_system_path)
	if not is_instance_valid(_router):
		_diagnostic(&"router_missing", {"path": str(router_path)})
		return
	if not is_instance_valid(_player_state) or not is_instance_valid(_motor):
		_diagnostic(&"player_runtime_missing", {
			"player_state": is_instance_valid(_player_state),
			"motor": is_instance_valid(_motor),
		})
		return
	_player_state.bind_runtime(_motor, _camera_controller)
	_connect_router_signals()
	_bind_adapter()


func _connect_router_signals() -> void:
	if not is_instance_valid(_router):
		return
	if not _router.move_intent_changed.is_connected(_on_move_intent):
		_router.move_intent_changed.connect(_on_move_intent)
	if not _router.look_delta_ready.is_connected(_on_look_delta):
		_router.look_delta_ready.connect(_on_look_delta)
	if not _router.jump_phase_received.is_connected(_on_jump_phase):
		_router.jump_phase_received.connect(_on_jump_phase)
	if not _router.interact_requested.is_connected(_on_interact_requested):
		_router.interact_requested.connect(_on_interact_requested)
	if not _router.expression_phase_received.is_connected(_on_expression_phase):
		_router.expression_phase_received.connect(_on_expression_phase)
	if not _router.tether_phase_received.is_connected(_on_tether_phase):
		_router.tether_phase_received.connect(_on_tether_phase)
	if not _router.cancel_all_requested.is_connected(_on_cancel_all):
		_router.cancel_all_requested.connect(_on_cancel_all)


func _disconnect_router_signals() -> void:
	if not is_instance_valid(_router):
		return
	if _router.move_intent_changed.is_connected(_on_move_intent):
		_router.move_intent_changed.disconnect(_on_move_intent)
	if _router.look_delta_ready.is_connected(_on_look_delta):
		_router.look_delta_ready.disconnect(_on_look_delta)
	if _router.jump_phase_received.is_connected(_on_jump_phase):
		_router.jump_phase_received.disconnect(_on_jump_phase)
	if _router.interact_requested.is_connected(_on_interact_requested):
		_router.interact_requested.disconnect(_on_interact_requested)
	if _router.expression_phase_received.is_connected(_on_expression_phase):
		_router.expression_phase_received.disconnect(_on_expression_phase)
	if _router.tether_phase_received.is_connected(_on_tether_phase):
		_router.tether_phase_received.disconnect(_on_tether_phase)
	if _router.cancel_all_requested.is_connected(_on_cancel_all):
		_router.cancel_all_requested.disconnect(_on_cancel_all)


## 经 Router 只读 getter 取 Adapter 引用，直连其选择请求信号；不经 Router 转发。
func _bind_adapter() -> void:
	if not is_instance_valid(_router):
		return
	var candidate := _router.get_adapter()
	if is_instance_valid(_adapter) and _adapter != candidate:
		_disconnect_adapter_signal()
	_adapter = candidate
	if not is_instance_valid(_adapter):
		_diagnostic(&"adapter_reference_missing", {})
		return
	if not _adapter.expression_selection_requested.is_connected(_on_expression_selection_requested):
		_adapter.expression_selection_requested.connect(_on_expression_selection_requested)


func _disconnect_adapter_signal() -> void:
	if is_instance_valid(_adapter) and _adapter.expression_selection_requested.is_connected(_on_expression_selection_requested):
		_adapter.expression_selection_requested.disconnect(_on_expression_selection_requested)


func cancel_all(reason: int) -> void:
	_on_cancel_all(reason)


func _on_move_intent(direction: Vector2, sequence: int) -> void:
	_player_state.submit_move_intent(direction, sequence)


func _on_look_delta(delta: Vector2, sequence: int) -> void:
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("add_look_delta"):
		_camera_controller.add_look_delta(delta, sequence)


func _on_jump_phase(intent: InputIntent) -> void:
	if not is_instance_valid(intent):
		return
	_player_state.handle_jump_intent(intent)


func _on_interact_requested(intent: InputIntent) -> void:
	if not is_instance_valid(_interaction_system):
		_diagnostic(&"interaction_system_missing", {"sequence": intent.sequence})
		return
	if _interaction_system.has_method("request_interaction"):
		_interaction_system.request_interaction(intent.sequence)
	else:
		_diagnostic(&"interaction_api_missing", {})


func _on_expression_phase(intent: InputIntent) -> void:
	if not is_instance_valid(_expression_system):
		_diagnostic(&"expression_system_missing", {
			"sequence": intent.sequence,
			"phase": intent.phase,
		})
		return
	var actor_id := ""
	if intent.phase == InputIntent.Phase.BEGIN:
		var actor_node := _resolve_node(actor_identity_path)
		if not is_instance_valid(actor_node) or not actor_node.has_meta("actor_id"):
			_diagnostic(&"actor_identity_missing", {
				"sequence": intent.sequence,
				"phase": intent.phase,
			})
			return
		var actor_value: Variant = actor_node.get_meta("actor_id")
		if not actor_value is String or actor_value.is_empty():
			_diagnostic(&"actor_identity_invalid", {
				"sequence": intent.sequence,
				"phase": intent.phase,
			})
			return
		actor_id = actor_value
	if _expression_system.has_method("handle_expression_intent"):
		_expression_system.handle_expression_intent(intent, actor_id)
	else:
		_diagnostic(&"expression_api_missing", {})


## Adapter 选择请求直连回调；身份解析失败返回空串，交由 System 拒绝并记录事件。
func _on_expression_selection_requested(expression_id: StringName) -> void:
	var actor_id := _resolve_actor_id_for_selection()
	if not is_instance_valid(_expression_system):
		_diagnostic(&"expression_system_missing", {"expression_id": String(expression_id)})
		return
	if _expression_system.has_method("request_expression_selection"):
		_expression_system.call("request_expression_selection", expression_id, actor_id)
	else:
		_diagnostic(&"expression_api_missing", {})


func _resolve_actor_id_for_selection() -> String:
	var actor_node := _resolve_node(actor_identity_path)
	if not is_instance_valid(actor_node) or not actor_node.has_meta("actor_id"):
		return ""
	var actor_value: Variant = actor_node.get_meta("actor_id")
	if not actor_value is String or actor_value.is_empty():
		return ""
	return actor_value


func _on_tether_phase(intent: InputIntent) -> void:
	if not is_instance_valid(_tether_session_controller):
		_diagnostic(&"tether_session_controller_missing", {
			"sequence": intent.sequence,
			"phase": intent.phase,
		})
		return
	if _tether_session_controller.has_method("handle_tether_intent"):
		_tether_session_controller.handle_tether_intent(intent)
	else:
		_diagnostic(&"tether_api_missing", {})


func _on_cancel_all(reason: int) -> void:
	if is_instance_valid(_player_state):
		_player_state.cancel_input(reason)
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("cancel_input"):
		_camera_controller.cancel_input(reason)
	if is_instance_valid(_interaction_system) and _interaction_system.has_method("cancel_input"):
		_interaction_system.cancel_input(reason)
	if is_instance_valid(_expression_system) and _expression_system.has_method("cancel_input"):
		_expression_system.cancel_input(reason)
	if is_instance_valid(_tether_session_controller) and _tether_session_controller.has_method("cancel_input"):
		_tether_session_controller.cancel_input(reason)
	if is_instance_valid(_motor):
		_motor.cancel_pending_input()


func _resolve_node(path: NodePath) -> Node:
	if path.is_empty():
		return null
	return get_node_or_null(path)


func _diagnostic(code: StringName, details: Dictionary) -> void:
	bridge_diagnostic.emit(code, details)
