extends CharacterBody3D

@export var move_speed: float = 4.0
@export var acceleration: float = 18.0
@export var gravity: float = 18.0
@export var look_sensitivity: float = 0.006
@export var min_pitch_degrees: float = -45.0
@export var max_pitch_degrees: float = 35.0

@onready var camera_pivot: Node3D = $CameraPivot

var move_input: Vector2 = Vector2.ZERO
var camera_yaw: float = 0.0
var camera_pitch: float = deg_to_rad(-10.0)

func set_move_input(value: Vector2) -> void:
	move_input = value.limit_length(1.0)

func add_look_delta(delta: Vector2) -> void:
	camera_yaw -= delta.x * look_sensitivity
	camera_pitch = clamp(
		camera_pitch - delta.y * look_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)
	rotation.y = camera_yaw
	camera_pivot.rotation.x = camera_pitch

func _physics_process(delta: float) -> void:
	var local_direction := Vector3(move_input.x, 0.0, move_input.y)
	var world_direction := (global_transform.basis * local_direction).normalized()
	var target_velocity := world_direction * move_speed

	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()
