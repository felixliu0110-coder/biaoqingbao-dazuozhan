extends Node3D
class_name EchoForestEncounter
## First authored echo experiment: a real branch reacts now; a distant branch
## repeats the same visible movement later without affecting physics.

signal real_event_triggered(pulse_token: StringName)
signal echo_replayed(pulse_token: StringName)

@export var player_path: NodePath = NodePath("../../../Player")
@export var expression_system_path: NodePath = NodePath("../../../ExpressionSystem")
@export_range(2.0, 20.0, 0.5) var activation_radius: float = 9.0
@export_range(0.2, 2.0, 0.05) var echo_delay: float = 0.85
@export_range(0.2, 3.0, 0.05) var response_duration: float = 0.65

var _player: Node3D
var _expression_system: ExpressionSystem
var _real_branch: Node3D
var _echo_branch: Node3D
var _false_leaf_pivot: Node3D
var _real_leaf_pivot: Node3D
var _echo_leaf_pivot: Node3D
var _echo_timer: float = -1.0
var _real_time: float = 0.0
var _echo_time: float = 0.0
var _last_token: StringName = &""
var _echo_token: StringName = &""
var _real_base := Vector3.ZERO
var _echo_base := Vector3.ZERO
var _false_leaf_base := Vector3.ZERO
var _real_leaf_base := Vector3.ZERO
var _echo_leaf_base := Vector3.ZERO
var _ambient_elapsed := 0.0
var _real_active := false
var _echo_active := false
var _accepted_count := 0


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_real_branch = get_node_or_null("RealEvent/BranchPivot") as Node3D
	_echo_branch = get_node_or_null("EchoEvent/BranchPivot") as Node3D
	_false_leaf_pivot = get_node_or_null("WindlessLeaves/FalseLeafPivot") as Node3D
	_real_leaf_pivot = get_node_or_null("WindlessLeaves/RealLeafPivot") as Node3D
	_echo_leaf_pivot = get_node_or_null("WindlessLeaves/EchoLeafPivot") as Node3D
	if is_instance_valid(_real_branch):
		_real_base = _real_branch.rotation
	if is_instance_valid(_echo_branch):
		_echo_base = _echo_branch.rotation
	if is_instance_valid(_false_leaf_pivot):
		_false_leaf_base = _false_leaf_pivot.rotation
	if is_instance_valid(_real_leaf_pivot):
		_real_leaf_base = _real_leaf_pivot.rotation
	if is_instance_valid(_echo_leaf_pivot):
		_echo_leaf_base = _echo_leaf_pivot.rotation
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("EchoForestEncounter: ExpressionSystem is not bound.")


func _exit_tree() -> void:
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)


func _process(delta: float) -> void:
	_ambient_elapsed += delta
	if is_instance_valid(_false_leaf_pivot):
		_false_leaf_pivot.rotation = _false_leaf_base + Vector3(0.0, 0.0, sin(_ambient_elapsed * 2.3) * 0.18)
	if _real_active:
		_real_time += delta
		_apply_branch_pose(_real_branch, _real_base, _real_time, response_duration)
		_apply_branch_pose(_real_leaf_pivot, _real_leaf_base, _real_time, response_duration)
		if _real_time >= response_duration:
			_real_active = false
			_real_branch.rotation = _real_base
			if is_instance_valid(_real_leaf_pivot):
				_real_leaf_pivot.rotation = _real_leaf_base
	if _echo_timer >= 0.0:
		_echo_timer -= delta
		if _echo_timer <= 0.0:
			_start_echo_replay()
	if _echo_active:
		_echo_time += delta
		_apply_branch_pose(_echo_branch, _echo_base, _echo_time, response_duration)
		_apply_branch_pose(_echo_leaf_pivot, _echo_leaf_base, _echo_time, response_duration)
		if _echo_time >= response_duration:
			_echo_active = false
			_echo_branch.rotation = _echo_base
			if is_instance_valid(_echo_leaf_pivot):
				_echo_leaf_pivot.rotation = _echo_leaf_base


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int
) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty():
		return
	if not is_instance_valid(_player) or global_position.distance_to(_player.global_position) > activation_radius:
		return
	# A single pulse produces one real event and exactly one delayed echo.
	# A new pulse replaces a still-pending echo rather than stacking effects.
	_last_token = pulse_token
	_accepted_count += 1
	_real_time = 0.0
	_real_active = true
	_real_branch.rotation = _real_base
	if is_instance_valid(_real_leaf_pivot):
		_real_leaf_pivot.rotation = _real_leaf_base
	_echo_timer = echo_delay
	_echo_token = pulse_token
	real_event_triggered.emit(pulse_token)


func _start_echo_replay() -> void:
	_echo_timer = -1.0
	_echo_time = 0.0
	_echo_active = true
	_echo_branch.rotation = _echo_base
	if is_instance_valid(_echo_leaf_pivot):
		_echo_leaf_pivot.rotation = _echo_leaf_base
	echo_replayed.emit(_echo_token)


func _apply_branch_pose(branch: Node3D, base_rotation: Vector3, elapsed: float, duration: float) -> void:
	if not is_instance_valid(branch):
		return
	var progress := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var envelope := sin(progress * PI)
	branch.rotation = base_rotation + Vector3(0.0, 0.0, -0.58 * envelope)


func get_accepted_event_count() -> int:
	return _accepted_count


func is_echo_pending() -> bool:
	return _echo_timer >= 0.0


func is_echo_active() -> bool:
	return _echo_active
