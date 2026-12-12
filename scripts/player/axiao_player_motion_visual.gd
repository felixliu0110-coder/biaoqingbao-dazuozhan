extends Node3D
class_name AXiaoPlayerMotionVisual
## Pure presentation layer: reads MotorSnapshot and animates the existing A-Xiao model.
## It never writes CharacterBody3D velocity, transform, or collision state.

@export var motor_path: NodePath = NodePath("../CharacterMotor")
@export var model_path: NodePath = NodePath("AxiaoModel")
@export_range(0.1, 30.0, 0.1) var blend_speed: float = 14.0
@export_range(0.0, 0.2, 0.005) var walk_bob_height: float = 0.045

var _motor: CharacterMotor
var _model: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _head: Node3D
var _left_hand: Node3D
var _right_hand: Node3D
var _left_fingers: Array[Node3D] = []
var _right_fingers: Array[Node3D] = []
var _base_head_rotation: Vector3
var _base_left_hand_rotation: Vector3
var _base_right_hand_rotation: Vector3
var _base_left_finger_rotations: Array[Vector3] = []
var _base_right_finger_rotations: Array[Vector3] = []
var _active_gesture: StringName = &""
var _gesture_elapsed: float = 0.0
var _gesture_attack: float = 0.2
var _gesture_hold: float = 0.3
var _gesture_release: float = 0.25
var _snapshot: MotorSnapshot
var _base_model_position: Vector3
var _base_model_rotation: Vector3
var _base_model_scale: Vector3
var _base_left_arm_rotation: Vector3
var _base_right_arm_rotation: Vector3
var _phase_time: float = 0.0
var _landing_pulse: float = 0.0


func _ready() -> void:
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_model = get_node_or_null(model_path) as Node3D
	if not is_instance_valid(_motor) or not is_instance_valid(_model):
		push_error("AXiaoPlayerMotionVisual requires a CharacterMotor and A-Xiao model.")
		set_process(false)
		return
	_left_arm = _model.get_node_or_null("LeftArm") as Node3D
	_right_arm = _model.get_node_or_null("RightArm") as Node3D
	if not is_instance_valid(_left_arm) or not is_instance_valid(_right_arm):
		push_error("AXiaoPlayerMotionVisual requires both A-Xiao arms.")
		set_process(false)
		return
	_base_model_position = _model.position
	_base_model_scale = _model.scale
	_base_left_arm_rotation = _left_arm.rotation
	_base_right_arm_rotation = _right_arm.rotation
	_motor.snapshot_updated.connect(_on_snapshot_updated)
	_on_snapshot_updated(_motor.get_snapshot())


func _process(delta: float) -> void:
	if not is_instance_valid(_motor) or not is_instance_valid(_model) or not is_instance_valid(_snapshot):
		return
	var velocity := _snapshot.velocity_snapshot
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var speed_ratio := clampf(horizontal_speed / maxf(_motor.move_speed, 0.01), 0.0, 1.0)
	var actor := _motor.get_parent() as Node3D
	if not is_instance_valid(actor):
		return
	var local_velocity := actor.global_basis.inverse() * velocity
	var moving := _snapshot.grounded and speed_ratio > 0.08
	_phase_time += delta * lerpf(2.0, 11.0, speed_ratio)
	_landing_pulse = move_toward(_landing_pulse, 0.0, delta * 3.8)

	var target_left_x := 0.0
	var target_right_x := 0.0
	var target_left_z := 0.0
	var target_right_z := 0.0
	if _snapshot.vertical_phase == MotorSnapshot.VerticalPhase.RISING:
		# Arms are built hanging down along -Y, so mirrored Z rotation is what
		# visibly lifts both hands out and upward rather than merely pitching them.
		target_left_x = -0.18
		target_right_x = -0.18
		target_left_z = -2.15
		target_right_z = 2.15
	elif _snapshot.vertical_phase == MotorSnapshot.VerticalPhase.FALLING:
		target_left_x = 0.16
		target_right_x = 0.16
		target_left_z = -0.32
		target_right_z = 0.32
	elif moving:
		var swing := sin(_phase_time) * 0.38 * speed_ratio
		target_left_x = swing
		target_right_x = -swing
		target_left_z = -0.08
		target_right_z = 0.08

	var weight := 1.0 - exp(-blend_speed * delta)
	_left_arm.rotation.x = lerpf(_left_arm.rotation.x, _base_left_arm_rotation.x + target_left_x, weight)
	_right_arm.rotation.x = lerpf(_right_arm.rotation.x, _base_right_arm_rotation.x + target_right_x, weight)
	_left_arm.rotation.z = lerpf(_left_arm.rotation.z, _base_left_arm_rotation.z + target_left_z, weight)
	_right_arm.rotation.z = lerpf(_right_arm.rotation.z, _base_right_arm_rotation.z + target_right_z, weight)

	var bob := sin(_phase_time * 2.0) * walk_bob_height * speed_ratio if moving else 0.0
	_model.position.y = lerpf(_model.position.y, _base_model_position.y + bob, weight)
	var lean := clampf(-local_velocity.x / maxf(_motor.move_speed, 0.01), -1.0, 1.0) * 0.07
	_model.rotation.z = lerpf(_model.rotation.z, lean, weight)
	var squash := 1.0 - _landing_pulse * 0.16
	_model.scale = _base_model_scale * Vector3(1.0 + _landing_pulse * 0.08, squash, 1.0 + _landing_pulse * 0.08)


func _on_snapshot_updated(snapshot: MotorSnapshot) -> void:
	if not is_instance_valid(snapshot):
		return
	_snapshot = snapshot.duplicate_snapshot()
	if _snapshot.landed_event:
		_landing_pulse = 1.0
