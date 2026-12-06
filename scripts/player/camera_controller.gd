extends Node3D
class_name CameraController
## 第三人称观察控制器；只管理相机朝向与跟随，不写玩家运动状态。

@export var follow_target_path: NodePath
@export var follow_offset: Vector3 = Vector3(0.0, 1.4, 0.0)
@export_range(30.0, 360.0, 5.0) var look_sensitivity_degrees: float = 180.0
@export_range(10.0, 80.0, 1.0) var pitch_up_limit_degrees: float = 55.0
@export_range(10.0, 80.0, 1.0) var pitch_down_limit_degrees: float = 40.0
@export_range(0.0, 30.0, 0.5) var follow_sharpness: float = 18.0

var _follow_target: Node3D
var _composition_target: Node3D
var _composition_weight: float = 0.0
var _composition_turn_speed: float = 2.8
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-10.0)
var _pending_look_delta: Vector2 = Vector2.ZERO
var _last_look_sequence: int = 0
var _look_enabled: bool = true


func _ready() -> void:
	if not follow_target_path.is_empty():
		var candidate := get_node_or_null(follow_target_path)
		if candidate is Node3D:
			_follow_target = candidate as Node3D
	_yaw = global_rotation.y
	_pitch = global_rotation.x
	_apply_camera_rotation()


func _process(delta: float) -> void:
	if is_instance_valid(_follow_target):
		var target_position := _follow_target.global_position + follow_offset
		if is_instance_valid(_composition_target) and _composition_weight > 0.0:
			target_position = target_position.lerp(
				_composition_target.global_position,
				_composition_weight
			)
		var weight := 1.0 - exp(-follow_sharpness * delta)
		global_position = global_position.lerp(target_position, weight)

	# During a scripted encounter, gently turn the camera toward the composition
	# target. A positional bias alone cannot make off-center actors visible.
	if is_instance_valid(_composition_target) and _composition_weight > 0.0:
		var to_composition := _composition_target.global_position - global_position
		if to_composition.length_squared() > 0.01:
			var horizontal_distance := Vector2(to_composition.x, to_composition.z).length()
			var target_yaw := atan2(-to_composition.x, -to_composition.z)
			var target_pitch := atan2(to_composition.y, maxf(horizontal_distance, 0.01))
			var turn_weight := 1.0 - exp(-_composition_turn_speed * delta * maxf(_composition_weight, 0.75))
			_yaw = lerp_angle(_yaw, target_yaw, turn_weight)
			_pitch = lerp_angle(_pitch, target_pitch, turn_weight)
			_pitch = clampf(_pitch, -deg_to_rad(pitch_up_limit_degrees), deg_to_rad(pitch_down_limit_degrees))
			_apply_camera_rotation()

	if not _look_enabled or _pending_look_delta.is_zero_approx():
		return

	_yaw = wrapf(
		_yaw - _pending_look_delta.x * deg_to_rad(look_sensitivity_degrees),
		-PI,
		PI
	)
	_pitch -= _pending_look_delta.y * deg_to_rad(look_sensitivity_degrees)
	_pitch = clampf(
		_pitch,
		-deg_to_rad(pitch_up_limit_degrees),
		deg_to_rad(pitch_down_limit_degrees)
	)
	_pending_look_delta = Vector2.ZERO
	_apply_camera_rotation()


func add_look_delta(delta: Vector2, sequence: int) -> void:
	if not _look_enabled or sequence <= 0 or sequence <= _last_look_sequence:
		return
	if not is_finite(delta.x) or not is_finite(delta.y):
		return
	_last_look_sequence = sequence
	_pending_look_delta += delta


func get_flat_basis() -> Basis:
	return Basis(Vector3.UP, _yaw)


func get_flat_forward() -> Vector3:
	return -get_flat_basis().z


func get_flat_right() -> Vector3:
	return get_flat_basis().x


func get_aim_forward() -> Vector3:
	return -global_basis.z.normalized()


func set_follow_target(target: Node3D) -> void:
	_follow_target = target


## Adds a small positional framing bias without changing player-controlled yaw or pitch.
func set_composition_target(target: Node3D, weight: float = 0.22) -> void:
	_composition_target = target
	_composition_weight = clampf(weight, 0.0, 0.35)


func clear_composition_target(target: Node3D = null) -> void:
	if target != null and is_instance_valid(_composition_target) and _composition_target != target:
		return
	_composition_target = null
	_composition_weight = 0.0


func get_composition_target() -> Node3D:
	return _composition_target


func get_composition_weight() -> float:
	return _composition_weight


func cancel_input(_reason: int = InputIntent.CancelReason.INPUT_DISABLED) -> void:
	_pending_look_delta = Vector2.ZERO


func set_look_enabled(enabled: bool) -> void:
	_look_enabled = enabled
	if not enabled:
		_pending_look_delta = Vector2.ZERO


func _apply_camera_rotation() -> void:
	global_rotation = Vector3(_pitch, _yaw, 0.0)
