extends Node3D
class_name AXiaoPlayerMotionVisual
## Pure presentation layer: reads MotorSnapshot and animates the existing A-Xiao model.
## It never writes CharacterBody3D velocity, transform, or collision state.

@export var motor_path: NodePath = NodePath("../CharacterMotor")
@export var model_path: NodePath = NodePath("AxiaoModel")
@export_range(0.1, 30.0, 0.1) var blend_speed: float = 14.0
@export_range(0.0, 0.2, 0.005) var walk_bob_height: float = 0.045

const GESTURE_POSES := {
	&"laugh": {
		"left_arm": Vector3(0.0, 0.0, -0.95),
		"right_arm": Vector3(0.0, 0.0, 0.95),
		"left_hand": Vector3(-0.08, 0.0, -0.12),
		"right_hand": Vector3(0.08, 0.0, 0.12),
		"head": Vector3(-0.10, 0.0, 0.0),
		"body_rotation": Vector3(0.0, 0.0, -0.04),
		"body_position": Vector3(0.0, 0.025, 0.0),
		"finger_spread": 0.12,
		"attack": 0.16, "hold": 0.42, "release": 0.24
	},
	&"skeptic": {
		"left_arm": Vector3(-0.04, 0.0, -0.18),
		"right_arm": Vector3(-0.18, 0.0, 0.58),
		"left_hand": Vector3(-0.10, 0.0, -0.06),
		"right_hand": Vector3(-0.72, 0.0, 0.10),
		"head": Vector3(-0.20, 0.0, 0.18),
		"body_rotation": Vector3(0.0, 0.0, -0.13),
		"body_position": Vector3(0.0, 0.0, -0.06),
		"finger_spread": 0.04,
		"attack": 0.20, "hold": 0.52, "release": 0.30
	},
	&"curiosity": {
		"left_arm": Vector3(-0.08, 0.0, -0.78),
		"right_arm": Vector3(0.12, 0.0, 0.20),
		"left_hand": Vector3(-0.72, 0.0, -0.18),
		"right_hand": Vector3(0.28, 0.0, 0.12),
		"head": Vector3(-0.22, 0.0, 0.16),
		"body_rotation": Vector3(0.0, 0.0, 0.24),
		"body_position": Vector3(0.0, 0.0, 0.0),
		"finger_spread": 0.08,
		"attack": 0.28, "hold": 0.48, "release": 0.30
	},
	&"startle": {
		"left_arm": Vector3(-0.12, 0.0, 0.66),
		"right_arm": Vector3(-0.12, 0.0, -0.66),
		"left_hand": Vector3(-0.18, 0.0, 0.0),
		"right_hand": Vector3(0.18, 0.0, 0.0),
		"head": Vector3(0.18, 0.0, 0.0),
		"body_rotation": Vector3(0.0, 0.0, -0.10),
		"body_position": Vector3(0.0, 0.0, 0.10),
		"finger_spread": 0.30,
		"attack": 0.08, "hold": 0.34, "release": 0.28
	},
	&"sharing": {
		"left_arm": Vector3(0.0, 0.0, -0.48),
		"right_arm": Vector3(-0.10, 0.0, 0.78),
		"left_hand": Vector3(-0.34, 0.0, -0.10),
		"right_hand": Vector3(0.92, 0.0, 0.18),
		"head": Vector3(-0.08, 0.0, -0.10),
		"body_rotation": Vector3(0.0, 0.0, 0.16),
		"body_position": Vector3(0.0, 0.0, -0.12),
		"finger_spread": 0.18,
		"attack": 0.24, "hold": 0.46, "release": 0.30
	}
}

const PREPARING_POSES := {
	&"laugh": {
		"left_arm": Vector3(0.0, 0.0, -0.22),
		"right_arm": Vector3(0.0, 0.0, 0.22),
		"left_hand": Vector3(-0.02, 0.0, -0.02),
		"right_hand": Vector3(0.02, 0.0, 0.02),
		"head": Vector3(-0.035, 0.0, 0.0),
		"body_rotation": Vector3.ZERO,
		"body_position": Vector3.ZERO,
		"finger_spread": 0.03
	},
	&"skeptic": {
		"left_arm": Vector3(0.0, 0.0, -0.12),
		"right_arm": Vector3(-0.04, 0.0, 0.28),
		"left_hand": Vector3.ZERO,
		"right_hand": Vector3(-0.30, 0.0, 0.04),
		"head": Vector3(-0.10, 0.0, 0.08),
		"body_rotation": Vector3(0.0, 0.0, -0.04),
		"body_position": Vector3.ZERO,
		"finger_spread": 0.0
	}
}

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
var _preparing_expression_id: StringName = &""
var _preparing_weight: float = 0.0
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
	_head = _model.get_node_or_null("Head") as Node3D
	_left_hand = _model.get_node_or_null("LeftArm/Hand") as Node3D
	_right_hand = _model.get_node_or_null("RightArm/Hand") as Node3D
	if not is_instance_valid(_left_arm) or not is_instance_valid(_right_arm) or not is_instance_valid(_head) or not is_instance_valid(_left_hand) or not is_instance_valid(_right_hand):
		push_error("AXiaoPlayerMotionVisual requires the complete A-Xiao gesture rig.")
		set_process(false)
		return
	for finger_name in [&"Finger01", &"Finger02", &"Finger03", &"Finger04", &"Thumb"]:
		var left_finger := _left_hand.get_node_or_null(NodePath(String(finger_name))) as Node3D
		var right_finger := _right_hand.get_node_or_null(NodePath(String(finger_name))) as Node3D
		if is_instance_valid(left_finger):
			_left_fingers.append(left_finger)
			_base_left_finger_rotations.append(left_finger.rotation)
		if is_instance_valid(right_finger):
			_right_fingers.append(right_finger)
			_base_right_finger_rotations.append(right_finger.rotation)
	_base_model_position = _model.position
	_base_model_rotation = _model.rotation
	_base_model_scale = _model.scale
	_base_left_arm_rotation = _left_arm.rotation
	_base_right_arm_rotation = _right_arm.rotation
	_base_head_rotation = _head.rotation
	_base_left_hand_rotation = _left_hand.rotation
	_base_right_hand_rotation = _right_hand.rotation
	_motor.snapshot_updated.connect(_on_snapshot_updated)
	_on_snapshot_updated(_motor.get_snapshot())


func play_pose(pose_id: StringName) -> bool:
	if not GESTURE_POSES.has(pose_id):
		return false
	var pose: Dictionary = GESTURE_POSES[pose_id]
	_active_gesture = pose_id
	_gesture_elapsed = 0.0
	_gesture_attack = float(pose["attack"])
	_gesture_hold = float(pose["hold"])
	_gesture_release = float(pose["release"])
	return true


func clear_pose() -> void:
	_active_gesture = &""
	_gesture_elapsed = 0.0


func set_preparing_pose(expression_id: StringName) -> bool:
	if not PREPARING_POSES.has(expression_id):
		return false
	_preparing_expression_id = expression_id
	return true


func clear_preparing_pose() -> void:
	_preparing_expression_id = &""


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
	_preparing_weight = move_toward(
		_preparing_weight,
		1.0 if not _preparing_expression_id.is_empty() else 0.0,
		delta * 8.0
	)
	# Advance the emission clock before sampling its weight.
	if not _active_gesture.is_empty():
		_gesture_elapsed += delta
	var gesture_weight := _get_gesture_weight()
	var preparing_pose: Dictionary = PREPARING_POSES.get(_preparing_expression_id, {})
	var gesture_pose: Dictionary = GESTURE_POSES.get(_active_gesture, {})

	# Layer 1: ordinary movement pose.
	var base_left_arm := _base_left_arm_rotation + Vector3(target_left_x, 0.0, target_left_z)
	var base_right_arm := _base_right_arm_rotation + Vector3(target_right_x, 0.0, target_right_z)
	# Layer 2: persistent preparation pose. It has no animation clock.
	var preparing_left_arm := base_left_arm
	var preparing_right_arm := base_right_arm
	if not preparing_pose.is_empty():
		preparing_left_arm = base_left_arm + Vector3(preparing_pose["left_arm"]) * _preparing_weight
		preparing_right_arm = base_right_arm + Vector3(preparing_pose["right_arm"]) * _preparing_weight
	# Layer 3: one-shot emission pose takes priority over preparation.
	var final_left_arm := preparing_left_arm
	var final_right_arm := preparing_right_arm
	if not gesture_pose.is_empty() and gesture_weight > 0.0:
		final_left_arm = preparing_left_arm.lerp(
			_base_left_arm_rotation + Vector3(gesture_pose["left_arm"]), gesture_weight
		)
		final_right_arm = preparing_right_arm.lerp(
			_base_right_arm_rotation + Vector3(gesture_pose["right_arm"]), gesture_weight
		)
	_left_arm.rotation = _left_arm.rotation.lerp(final_left_arm, weight)
	_right_arm.rotation = _right_arm.rotation.lerp(final_right_arm, weight)

	_apply_layered_parts(preparing_pose, _preparing_weight, gesture_pose, gesture_weight)

	var bob := sin(_phase_time * 2.0) * walk_bob_height * speed_ratio if moving else 0.0
	var lean := clampf(-local_velocity.x / maxf(_motor.move_speed, 0.01), -1.0, 1.0) * 0.07
	var preparing_body_position: Vector3 = preparing_pose.get("body_position", Vector3.ZERO) * _preparing_weight
	var preparing_body_rotation: Vector3 = preparing_pose.get("body_rotation", Vector3.ZERO) * _preparing_weight
	var gesture_body_position: Vector3 = gesture_pose.get("body_position", Vector3.ZERO)
	var gesture_body_rotation: Vector3 = gesture_pose.get("body_rotation", Vector3.ZERO)
	var layered_body_position := preparing_body_position.lerp(
		gesture_body_position, gesture_weight if not gesture_pose.is_empty() else 0.0
	)
	var layered_body_rotation := preparing_body_rotation.lerp(
		gesture_body_rotation, gesture_weight if not gesture_pose.is_empty() else 0.0
	)
	_model.position = _base_model_position + Vector3(0.0, bob, 0.0) + layered_body_position
	_model.rotation = _base_model_rotation + Vector3(0.0, 0.0, lean) + layered_body_rotation
	var squash := 1.0 - _landing_pulse * 0.16
	_model.scale = _base_model_scale * Vector3(1.0 + _landing_pulse * 0.08, squash, 1.0 + _landing_pulse * 0.08)

	if not _active_gesture.is_empty() and _gesture_elapsed >= _gesture_attack + _gesture_hold + _gesture_release:
		clear_pose()


func _apply_layered_parts(
	preparing_pose: Dictionary,
	preparing_weight: float,
	gesture_pose: Dictionary,
	gesture_weight: float
) -> void:
	var prepared_left_hand := _base_left_hand_rotation
	var prepared_right_hand := _base_right_hand_rotation
	var prepared_head := _base_head_rotation
	if not preparing_pose.is_empty():
		prepared_left_hand = _base_left_hand_rotation.lerp(
			_base_left_hand_rotation + Vector3(preparing_pose["left_hand"]), preparing_weight
		)
		prepared_right_hand = _base_right_hand_rotation.lerp(
			_base_right_hand_rotation + Vector3(preparing_pose["right_hand"]), preparing_weight
		)
		prepared_head = _base_head_rotation.lerp(
			_base_head_rotation + Vector3(preparing_pose["head"]), preparing_weight
		)
	var final_left_hand := prepared_left_hand
	var final_right_hand := prepared_right_hand
	var final_head := prepared_head
	var finger_spread := float(preparing_pose.get("finger_spread", 0.0)) * preparing_weight
	if not gesture_pose.is_empty() and gesture_weight > 0.0:
		final_left_hand = prepared_left_hand.lerp(
			_base_left_hand_rotation + Vector3(gesture_pose["left_hand"]), gesture_weight
		)
		final_right_hand = prepared_right_hand.lerp(
			_base_right_hand_rotation + Vector3(gesture_pose["right_hand"]), gesture_weight
		)
		final_head = prepared_head.lerp(
			_base_head_rotation + Vector3(gesture_pose["head"]), gesture_weight
		)
		finger_spread = lerpf(
			finger_spread, float(gesture_pose["finger_spread"]), gesture_weight
		)
	_left_hand.rotation = final_left_hand
	_right_hand.rotation = final_right_hand
	_head.rotation = final_head
	for index in range(_left_fingers.size()):
		var direction := -1.0 if index < 2 else 1.0
		_left_fingers[index].rotation = _base_left_finger_rotations[index] + Vector3(0.0, 0.0, direction * finger_spread)
	for index in range(_right_fingers.size()):
		var direction := 1.0 if index < 2 else -1.0
		_right_fingers[index].rotation = _base_right_finger_rotations[index] + Vector3(0.0, 0.0, direction * finger_spread)


func _get_gesture_weight() -> float:
	if _active_gesture.is_empty():
		return 0.0
	if _gesture_elapsed < _gesture_attack:
		return _ease_out(_gesture_elapsed / maxf(_gesture_attack, 0.001))
	var release_start := _gesture_attack + _gesture_hold
	if _gesture_elapsed < release_start:
		return 1.0
	return 1.0 - _ease_in(clampf((_gesture_elapsed - release_start) / maxf(_gesture_release, 0.001), 0.0, 1.0))


func _ease_out(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


func _ease_in(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * t


func _apply_gesture_parts(pose: Dictionary, weight: float) -> void:
	_left_hand.rotation = _base_left_hand_rotation.lerp(_base_left_hand_rotation + pose["left_hand"], weight)
	_right_hand.rotation = _base_right_hand_rotation.lerp(_base_right_hand_rotation + pose["right_hand"], weight)
	_head.rotation = _base_head_rotation.lerp(_base_head_rotation + pose["head"], weight)
	var spread: float = float(pose["finger_spread"]) * weight
	for index in range(_left_fingers.size()):
		var direction := -1.0 if index < 2 else 1.0
		_left_fingers[index].rotation = _base_left_finger_rotations[index] + Vector3(0.0, 0.0, direction * spread)
	for index in range(_right_fingers.size()):
		var direction := 1.0 if index < 2 else -1.0
		_right_fingers[index].rotation = _base_right_finger_rotations[index] + Vector3(0.0, 0.0, direction * spread)


func _reset_gesture_parts() -> void:
	if is_instance_valid(_head):
		_head.rotation = _base_head_rotation
	if is_instance_valid(_left_hand):
		_left_hand.rotation = _base_left_hand_rotation
	if is_instance_valid(_right_hand):
		_right_hand.rotation = _base_right_hand_rotation
	for index in range(_left_fingers.size()):
		if is_instance_valid(_left_fingers[index]):
			_left_fingers[index].rotation = _base_left_finger_rotations[index]
	for index in range(_right_fingers.size()):
		if is_instance_valid(_right_fingers[index]):
			_right_fingers[index].rotation = _base_right_finger_rotations[index]


func _on_snapshot_updated(snapshot: MotorSnapshot) -> void:
	if not is_instance_valid(snapshot):
		return
	_snapshot = snapshot.duplicate_snapshot()
	if _snapshot.landed_event:
		_landing_pulse = 1.0
