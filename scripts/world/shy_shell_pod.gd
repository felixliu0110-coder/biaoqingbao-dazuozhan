extends Node3D
class_name ShyShellPod

signal startled
## Optional, reversible laugh feedback. It is deliberately not a progression target.

@export var player_path: NodePath = NodePath("../../Player")
@export var expression_system_path: NodePath = NodePath("../../ExpressionSystem")
@export_range(2.0, 10.0, 0.1) var activation_radius: float = 6.0
@export_range(0.5, 4.0, 0.1) var startle_radius: float = 1.35
@export_range(0.5, 6.0, 0.1) var open_duration: float = 2.8

var _player: Node3D
var _expression_system: ExpressionSystem
var _left_shell: Node3D
var _right_shell: Node3D
var _inner_pod: Node3D
var _open_amount: float = 0.0
var _target_open: float = 0.0
var _open_time_left: float = 0.0
var _startled_this_cycle: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_left_shell = get_node_or_null("LeftShellPivot") as Node3D
	_right_shell = get_node_or_null("RightShellPivot") as Node3D
	_inner_pod = get_node_or_null("InnerPod") as Node3D
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("ShyShellPod: ExpressionSystem is not bound.")


func _exit_tree() -> void:
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)


func _process(delta: float) -> void:
	if _target_open > 0.5:
		if (
			is_instance_valid(_player)
			and _player.global_position.distance_to(global_position) <= startle_radius
		):
			_target_open = 0.0
			_open_time_left = 0.0
			_startled_this_cycle = true
			startled.emit()
		else:
			_open_time_left = maxf(0.0, _open_time_left - delta)
			if _open_time_left <= 0.0:
				_target_open = 0.0
	_open_amount = move_toward(_open_amount, _target_open, delta * 3.2)
	if is_instance_valid(_left_shell):
		_left_shell.rotation.z = lerpf(0.0, -0.92, _open_amount)
	if is_instance_valid(_right_shell):
		_right_shell.rotation.z = lerpf(0.0, 0.92, _open_amount)
	if is_instance_valid(_inner_pod):
		_inner_pod.scale = Vector3.ONE * maxf(0.04, _open_amount)
		_inner_pod.position.y = lerpf(0.12, 0.34, _open_amount)
	if _open_amount <= 0.01 and _target_open <= 0.01:
		_startled_this_cycle = false


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int
) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty():
		return
	if not is_instance_valid(_player):
		return
	if _player.global_position.distance_to(global_position) > activation_radius:
		return
	_target_open = 1.0
	_open_time_left = open_duration
	_startled_this_cycle = false


func get_open_amount() -> float:
	return _open_amount


func is_open() -> bool:
	return _target_open > 0.5 or _open_amount > 0.5


func was_startled_this_cycle() -> bool:
	return _startled_this_cycle
