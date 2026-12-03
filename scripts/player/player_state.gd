extends Node
class_name PlayerState
## 动作许可与输入意图协调器；不写入 CharacterBody3D 的任何物理属性。

signal motor_move_requested(world_direction: Vector3)
signal motor_facing_requested(world_direction: Vector3)
signal motor_jump_requested(sequence: int)
signal motor_jump_cancel_requested(sequence: int)
signal motor_stop_requested()
signal state_diagnostic(code: StringName, details: Dictionary)

@export var movement_enabled: bool = true
@export var jumping_enabled: bool = true

var _motor: CharacterMotor
var _camera_controller: Node
var _snapshot: MotorSnapshot = MotorSnapshot.new()
var _latest_move_intent: Vector2 = Vector2.ZERO
var _latest_move_sequence: int = 0
var _active_jump_sequence: int = 0
var _active_jump_owner_key: String = ""


func bind_runtime(motor: CharacterMotor, camera_controller: Node) -> void:
	if is_instance_valid(_motor):
		if _motor.snapshot_updated.is_connected(consume_motor_snapshot):
			_motor.snapshot_updated.disconnect(consume_motor_snapshot)

	_motor = motor
	_camera_controller = camera_controller

	if is_instance_valid(_motor):
		if not _motor.snapshot_updated.is_connected(consume_motor_snapshot):
			_motor.snapshot_updated.connect(consume_motor_snapshot)
		consume_motor_snapshot(_motor.get_snapshot())

	if not motor_move_requested.is_connected(_on_motor_move_requested):
		motor_move_requested.connect(_on_motor_move_requested)
	if not motor_facing_requested.is_connected(_on_motor_facing_requested):
		motor_facing_requested.connect(_on_motor_facing_requested)
	if not motor_jump_requested.is_connected(_on_motor_jump_requested):
		motor_jump_requested.connect(_on_motor_jump_requested)
	if not motor_jump_cancel_requested.is_connected(_on_motor_jump_cancel_requested):
		motor_jump_cancel_requested.connect(_on_motor_jump_cancel_requested)
	if not motor_stop_requested.is_connected(_on_motor_stop_requested):
		motor_stop_requested.connect(_on_motor_stop_requested)


func submit_move_intent(direction: Vector2, sequence: int) -> void:
	if sequence <= 0 or sequence < _latest_move_sequence:
		return
	_latest_move_sequence = sequence
	_latest_move_intent = direction.limit_length(1.0)

	if not movement_enabled or _snapshot.motion_locked:
		motor_stop_requested.emit()
		return

	var world_direction := _resolve_world_move(_latest_move_intent)
	motor_move_requested.emit(world_direction)
	if not world_direction.is_zero_approx():
		motor_facing_requested.emit(world_direction)


func request_jump(sequence: int, owner_key: String = "") -> bool:
	if sequence <= 0 or not jumping_enabled:
		return false
	if _snapshot.motion_locked or not _snapshot.grounded:
		return false
	if _active_jump_sequence != 0:
		return false

	_active_jump_sequence = sequence
	_active_jump_owner_key = owner_key if not owner_key.is_empty() else str(sequence)
	motor_jump_requested.emit(sequence)
	return true


func end_or_cancel_jump(owner_key: String, cancelled: bool) -> void:
	if owner_key.is_empty() or owner_key != _active_jump_owner_key:
		return
	if cancelled:
		motor_jump_cancel_requested.emit(_active_jump_sequence)
	_active_jump_sequence = 0
	_active_jump_owner_key = ""


func handle_jump_intent(intent: InputIntent) -> void:
	if not is_instance_valid(intent) or intent.action != InputIntent.Action.JUMP:
		return
	var owner_key := _input_owner_key(intent)
	match intent.phase:
		InputIntent.Phase.BEGIN:
			request_jump(intent.sequence, owner_key)
		InputIntent.Phase.END:
			end_or_cancel_jump(owner_key, false)
		InputIntent.Phase.CANCEL:
			end_or_cancel_jump(owner_key, true)


func consume_motor_snapshot(snapshot: MotorSnapshot) -> void:
	if not is_instance_valid(snapshot):
		return
	_snapshot = snapshot.duplicate_snapshot()
	if _snapshot.motion_locked or _snapshot.falling_out_of_bounds:
		_latest_move_intent = Vector2.ZERO
		motor_stop_requested.emit()


func cancel_input(_reason: int) -> void:
	_latest_move_intent = Vector2.ZERO
	_active_jump_sequence = 0
	_active_jump_owner_key = ""
	motor_stop_requested.emit()
	motor_jump_cancel_requested.emit(0)


func resume_input() -> void:
	_latest_move_intent = Vector2.ZERO
	motor_stop_requested.emit()


func set_movement_enabled(enabled: bool) -> void:
	movement_enabled = enabled
	if not enabled:
		_latest_move_intent = Vector2.ZERO
		motor_stop_requested.emit()


func set_jumping_enabled(enabled: bool) -> void:
	jumping_enabled = enabled
	if not enabled and _active_jump_sequence != 0:
		motor_jump_cancel_requested.emit(_active_jump_sequence)
		_active_jump_sequence = 0
		_active_jump_owner_key = ""


func get_snapshot() -> MotorSnapshot:
	return _snapshot.duplicate_snapshot()


func _resolve_world_move(direction: Vector2) -> Vector3:
	if direction.is_zero_approx():
		return Vector3.ZERO

	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("get_flat_forward"):
		forward = _camera_controller.get_flat_forward()
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("get_flat_right"):
		right = _camera_controller.get_flat_right()

	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	var world_direction := right * direction.x + forward * -direction.y
	return world_direction.limit_length(1.0)


func _input_owner_key(intent: InputIntent) -> String:
	return "%d:%d:%d" % [intent.source, intent.device_id, intent.pointer_id]


func _on_motor_move_requested(world_direction: Vector3) -> void:
	if is_instance_valid(_motor):
		_motor.set_move_direction(world_direction)



func _on_motor_facing_requested(world_direction: Vector3) -> void:
	if is_instance_valid(_motor):
		_motor.set_facing_direction(world_direction)


func _on_motor_jump_requested(sequence: int) -> void:
	if is_instance_valid(_motor):
		if not _motor.request_jump(sequence):
			_active_jump_sequence = 0
			_active_jump_owner_key = ""


func _on_motor_jump_cancel_requested(sequence: int) -> void:
	if is_instance_valid(_motor):
		_motor.cancel_jump_request(sequence)


func _on_motor_stop_requested() -> void:
	if is_instance_valid(_motor):
		_motor.stop_horizontal_motion()
