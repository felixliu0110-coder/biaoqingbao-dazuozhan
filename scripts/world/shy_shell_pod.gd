extends Node3D
class_name ShyShellPod

signal startled
signal peeked_for_companion
signal bell_resonated
## Optional, reversible laugh feedback. It is deliberately not a progression target.

@export var player_path: NodePath = NodePath("../../Player")
@export var expression_system_path: NodePath = NodePath("../../ExpressionSystem")
@export var companion_path: NodePath
@export var hollow_bell_fruit_path: NodePath
@export_range(2.0, 14.0, 0.5) var bell_resonance_radius: float = 9.0
@export_range(2.0, 10.0, 0.1) var activation_radius: float = 6.0
@export_range(0.5, 4.0, 0.1) var startle_radius: float = 1.35
@export_range(0.5, 6.0, 0.1) var open_duration: float = 2.8
@export_range(1.0, 6.0, 0.1) var companion_peek_radius: float = 3.8
@export_range(0.4, 3.0, 0.1) var companion_still_time: float = 1.1

var _player: Node3D
var _companion: Node3D
var _expression_system: ExpressionSystem
var _hollow_bell_fruit: HollowBellFruit
var _left_shell: Node3D
var _right_shell: Node3D
var _inner_pod: Node3D
var _open_amount: float = 0.0
var _target_open: float = 0.0
var _open_time_left: float = 0.0
var _startled_this_cycle: bool = false
var _companion_still_time: float = 0.0
var _companion_peeked: bool = false
var _bell_resonance_time_left: float = 0.0
var _bell_resonance_strength: float = 0.0
var _idle_elapsed: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_companion = get_node_or_null(companion_path) as Node3D if not companion_path.is_empty() else null
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_hollow_bell_fruit = get_node_or_null(hollow_bell_fruit_path) as HollowBellFruit if not hollow_bell_fruit_path.is_empty() else null
	_left_shell = get_node_or_null("LeftShellPivot") as Node3D
	_right_shell = get_node_or_null("RightShellPivot") as Node3D
	_inner_pod = get_node_or_null("InnerPod") as Node3D
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("ShyShellPod: ExpressionSystem is not bound.")
	if is_instance_valid(_hollow_bell_fruit):
		if not _hollow_bell_fruit.chimed.is_connected(_on_hollow_bell_chimed):
			_hollow_bell_fruit.chimed.connect(_on_hollow_bell_chimed)


func _exit_tree() -> void:
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_hollow_bell_fruit) and _hollow_bell_fruit.chimed.is_connected(_on_hollow_bell_chimed):
		_hollow_bell_fruit.chimed.disconnect(_on_hollow_bell_chimed)


func _process(delta: float) -> void:
	_idle_elapsed += delta
	_bell_resonance_time_left = maxf(0.0, _bell_resonance_time_left - delta)
	_update_companion_peek(delta)
	if _target_open > 0.05:
		var player_offset := Vector3.ZERO
		if is_instance_valid(_player):
			player_offset = _player.global_position - global_position
			# Startle is based on ground-plane approach. Character origins sit
			# above the ground, so vertical height must not hide a close approach.
			player_offset.y = 0.0
		if is_instance_valid(_player) and player_offset.length() <= startle_radius:
			_target_open = 0.0
			_open_time_left = 0.0
			_startled_this_cycle = true
			startled.emit()
		else:
			_open_time_left = maxf(0.0, _open_time_left - delta)
			if _open_time_left <= 0.0:
				_target_open = 0.0
	_open_amount = move_toward(_open_amount, _target_open, delta * 3.2)
	var resonance_envelope := clampf(_bell_resonance_time_left / 0.72, 0.0, 1.0)
	var shell_quiver := sin(_idle_elapsed * TAU * 7.0) * _bell_resonance_strength * resonance_envelope
	if is_instance_valid(_left_shell):
		_left_shell.rotation.z = lerpf(0.0, -0.92, _open_amount) + shell_quiver
	if is_instance_valid(_right_shell):
		_right_shell.rotation.z = lerpf(0.0, 0.92, _open_amount) - shell_quiver
	if is_instance_valid(_inner_pod):
		_inner_pod.scale = Vector3.ONE * maxf(0.04, _open_amount)
		_inner_pod.position.y = lerpf(0.12, 0.34, _open_amount)


func _update_companion_peek(delta: float) -> void:
	if _companion_peeked or _target_open > 0.05 or not is_instance_valid(_companion):
		return
	if not _companion.has_method("is_wandering"):
		return
	var companion_offset := _companion.global_position - global_position
	companion_offset.y = 0.0
	if companion_offset.length() > companion_peek_radius or bool(_companion.call("is_wandering")):
		_companion_still_time = 0.0
		return
	_companion_still_time += delta
	if _companion_still_time < companion_still_time:
		return
	# It opens only partway: this is a quiet response to patient company,
	# not the full, player-triggered reveal.
	_companion_peeked = true
	_target_open = 0.58
	_open_time_left = 2.8
	peeked_for_companion.emit()


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int,
	_actor_id: String
) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty():
		return
	if not is_instance_valid(_player):
		return
	if _player.global_position.distance_to(global_position) > activation_radius:
		return
	_target_open = 1.0
	_open_time_left = open_duration
	_companion_peeked = true
	_startled_this_cycle = false



func _on_hollow_bell_chimed(_pulse_token: StringName) -> void:
	# The bell's sound travels farther than the player's laugh. A closed pod
	# answers with a tiny sympathetic shiver, but the sound never opens it.
	if _target_open > 0.05 or _open_amount > 0.05:
		return
	if not is_instance_valid(_hollow_bell_fruit):
		return
	var sound_offset := _hollow_bell_fruit.global_position - global_position
	sound_offset.y = 0.0
	var distance := sound_offset.length()
	if distance > bell_resonance_radius:
		return
	_bell_resonance_strength = 0.085 * (1.0 - 0.35 * distance / maxf(bell_resonance_radius, 0.01))
	_bell_resonance_time_left = 0.72
	bell_resonated.emit(_hollow_bell_fruit.global_position)


func get_bell_resonance_amount() -> float:
	return _bell_resonance_strength * clampf(_bell_resonance_time_left / 0.72, 0.0, 1.0)


func get_open_amount() -> float:
	return _open_amount


func is_open() -> bool:
	return _target_open > 0.5 or _open_amount > 0.5


func was_startled_this_cycle() -> bool:
	return _startled_this_cycle
