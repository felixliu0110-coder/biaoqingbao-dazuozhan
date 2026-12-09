extends CharacterBody3D
class_name InputLabPlayer
## Disposable player controller used only by the input validation scene.
## It consumes semantic signals and is not the production CharacterMotor.

signal expression_feedback(message: String)

@export var move_speed: float = 4.2
@export var acceleration: float = 18.0
@export var gravity: float = 20.0
@export var jump_velocity: float = 5.2
@export var turn_speed: float = 12.0
@export var look_sensitivity: float = 7.0
@export var min_pitch_degrees: float = -45.0
@export var max_pitch_degrees: float = 35.0

@onready var _camera_pivot: Node3D = $CameraPivot

var _move_intent: Vector2 = Vector2.ZERO
var _camera_yaw: float = 0.0
var _camera_pitch: float = deg_to_rad(-12.0)
var _jump_requested: bool = false
var _expression_active: bool = false


func _ready() -> void:
	_sync_camera_pivot()


func set_move_intent(direction: Vector2, _sequence: int = 0) -> void:
	_move_intent = direction.limit_length(1.0)


func add_look_delta(delta: Vector2) -> void:
	_camera_yaw = wrapf(_camera_yaw - delta.x * look_sensitivity, -PI, PI)
	_camera_pitch = clampf(
		_camera_pitch - delta.y * look_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)
	_sync_camera_pivot()


func handle_jump_phase(intent: InputIntent) -> void:
	match intent.phase:
		InputIntent.Phase.BEGIN:
			_jump_requested = true
		InputIntent.Phase.CANCEL:
			_jump_requested = false
		_:
			pass


func handle_expression_phase(intent: InputIntent) -> void:
	match intent.phase:
		InputIntent.Phase.BEGIN:
			_expression_active = true
			expression_feedback.emit("表达按住中")
		InputIntent.Phase.END:
			if _expression_active:
				expression_feedback.emit("欢笑释放（输入测试）")
			_expression_active = false
		InputIntent.Phase.CANCEL:
			if _expression_active:
				expression_feedback.emit("表达已取消")
			_expression_active = false


func cancel_input(_reason: int) -> void:
	_move_intent = Vector2.ZERO
	_jump_requested = false
	if _expression_active:
		expression_feedback.emit("表达已取消")
	_expression_active = false


func _physics_process(delta: float) -> void:
	var forward := Vector3(-sin(_camera_yaw), 0.0, -cos(_camera_yaw))
	var right := Vector3(cos(_camera_yaw), 0.0, -sin(_camera_yaw))
	var direction := right * _move_intent.x + forward * _move_intent.y
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	if direction.length_squared() > 0.0001:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(
			rotation.y,
			target_yaw,
			minf(turn_speed * delta, 1.0)
		)
		_sync_camera_pivot()

	var target_horizontal_velocity := direction * move_speed
	velocity.x = move_toward(
		velocity.x,
		target_horizontal_velocity.x,
		acceleration * delta
	)
	velocity.z = move_toward(
		velocity.z,
		target_horizontal_velocity.z,
		acceleration * delta
	)

	if is_on_floor():
		if _jump_requested:
			velocity.y = jump_velocity
		else:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	_jump_requested = false
	move_and_slide()


func _sync_camera_pivot() -> void:
	if not is_instance_valid(_camera_pivot):
		return
	_camera_pivot.rotation.x = _camera_pitch
	_camera_pivot.rotation.y = _camera_yaw - rotation.y
