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

var _router: InputRouter
var _player_state: PlayerState
var _camera_controller: Node
var _motor: CharacterMotor
var _interaction_system: Node
var _expression_system: Node


func _ready() -> void:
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
	_router.move_intent_changed.connect(_on_move_intent)
	_router.look_delta_ready.connect(_on_look_delta)
	_router.jump_phase_received.connect(_on_jump_phase)
	_router.interact_requested.connect(_on_interact_requested)
	_router.expression_phase_received.connect(_on_expression_phase)
	_router.cancel_all_requested.connect(_on_cancel_all)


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
	match intent.phase:
		InputIntent.Phase.BEGIN:
			_player_state.request_jump(intent.sequence)
		InputIntent.Phase.END:
			_player_state.end_or_cancel_jump(intent.sequence, false)
		InputIntent.Phase.CANCEL:
			_player_state.end_or_cancel_jump(intent.sequence, true)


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
	if _expression_system.has_method("handle_expression_intent"):
		_expression_system.handle_expression_intent(intent)
	else:
		_diagnostic(&"expression_api_missing", {})


func _on_cancel_all(reason: int) -> void:
	if is_instance_valid(_player_state):
		_player_state.cancel_input(reason)
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("cancel_input"):
		_camera_controller.cancel_input(reason)
	if is_instance_valid(_interaction_system) and _interaction_system.has_method("cancel_input"):
		_interaction_system.cancel_input(reason)
	if is_instance_valid(_expression_system) and _expression_system.has_method("cancel_input"):
		_expression_system.cancel_input(reason)
	if is_instance_valid(_motor):
		_motor.cancel_pending_input()


func _resolve_node(path: NodePath) -> Node:
	if path.is_empty():
		return null
	return get_node_or_null(path)


func _diagnostic(code: StringName, details: Dictionary) -> void:
	bridge_diagnostic.emit(code, details)
