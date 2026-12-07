extends Node3D
class_name PrematureResponseResident
## 本遭遇专用居民：只按固定节拍表演，不读取或写入种荚物理状态。

enum State { WORKING, ANTICIPATING, REACHING, EMPTY_HANDED, OBSERVING }

@export var anticipation_delay: float = 1.2
@export var reach_duration: float = 0.55
@export var empty_duration: float = 0.8
@export var visual_root_path: NodePath = NodePath("VisualRoot")
@export var left_arm_path: NodePath = NodePath("VisualRoot/LeftArm")
@export var right_arm_path: NodePath = NodePath("VisualRoot/RightArm")

var state: State = State.WORKING
var _started := false
var _elapsed := 0.0
var _visual_root: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _base_left_rotation := Vector3.ZERO
var _base_right_rotation := Vector3.ZERO
var _base_yaw := 0.0
var _base_position := Vector3.ZERO
var _inspection_target_position := Vector3.ZERO
var _inspection_active := false
var _inspection_speed := 0.85
var _noticed_actual_pod := false
var _noticed_colleague := false
var _colleague_gesture_side := 1.0


func _ready() -> void:
	_visual_root = get_node_or_null(visual_root_path) as Node3D
	_left_arm = get_node_or_null(left_arm_path) as Node3D
	_right_arm = get_node_or_null(right_arm_path) as Node3D
	if is_instance_valid(_left_arm):
		_base_left_rotation = _left_arm.rotation
	if is_instance_valid(_right_arm):
		_base_right_rotation = _right_arm.rotation
	_base_yaw = rotation.y
	_base_position = position


func _process(delta: float) -> void:
	_update_inspection_motion(delta)
	if not _started:
		_update_pose()
		return
	_elapsed += delta
	match state:
		State.WORKING:
			if _elapsed >= anticipation_delay:
				_set_state(State.ANTICIPATING)
		State.ANTICIPATING:
			if _elapsed >= 0.32:
				_set_state(State.REACHING)
		State.REACHING:
			if _elapsed >= reach_duration:
				_set_state(State.EMPTY_HANDED)
		State.EMPTY_HANDED:
			if _elapsed >= empty_duration:
				_set_state(State.OBSERVING)
		State.OBSERVING:
			pass
	_update_pose()


func begin_response() -> void:
	if _started:
		return
	_started = true
	_elapsed = 0.0


func restore_shared_correction_memory(face_target: Vector3, noticed_pod: bool, noticed_colleague: bool) -> void:
	_started = true
	_elapsed = 0.0
	state = State.OBSERVING
	_noticed_actual_pod = noticed_pod
	_noticed_colleague = noticed_colleague
	_inspection_active = false
	var direction := face_target - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		rotation.y = atan2(-direction.x, -direction.z)
	_update_pose()


func notice_actual_pod(world_position: Vector3) -> void:
	var direction := world_position - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.001:
		return
	var distance := direction.length()
	var flat_direction := direction / distance
	rotation.y = atan2(-flat_direction.x, -flat_direction.z)
	# The worker takes only a short, non-blocking step toward the real pod.
	# This is presentation movement: it never pushes the physics object or
	# changes the player's route.
	var step_distance := minf(maxf(distance - 1.1, 0.0), 1.25)
	_inspection_target_position = global_position + flat_direction * step_distance
	_inspection_target_position.y = _base_position.y
	_inspection_active = step_distance > 0.05
	_noticed_actual_pod = true


func notice_colleague_inspecting(colleague_position: Vector3, actual_pod_position: Vector3) -> void:
	var local_pod_direction := global_transform.basis.inverse() * (actual_pod_position - global_position)
	_colleague_gesture_side = 1.0 if local_pod_direction.x >= 0.0 else -1.0
	var toward_colleague := colleague_position - global_position
	toward_colleague.y = 0.0
	if toward_colleague.length_squared() > 0.001:
		var target_yaw := atan2(-toward_colleague.x, -toward_colleague.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 0.72)
	_noticed_colleague = true
	# The receiver changes from an empty-handed wait to a small "oh, there it is"
	# gesture, indicating that the two workers are now comparing the real result.
	# The pod remains untouched; this is a social reaction, not a second physics push.


func _update_inspection_motion(delta: float) -> void:
	if not _inspection_active or delta <= 0.0:
		return
	global_position = global_position.move_toward(
		_inspection_target_position,
		_inspection_speed * delta
	)
	global_position.y = _base_position.y
	if global_position.distance_to(_inspection_target_position) <= 0.035:
		_inspection_active = false


func has_noticed_actual_pod() -> bool:
	return _noticed_actual_pod


func _set_state(next_state: State) -> void:
	state = next_state
	_elapsed = 0.0


func _update_pose() -> void:
	if is_instance_valid(_left_arm):
		var target_left := _base_left_rotation
		if state == State.REACHING:
			target_left.x = -1.12
			target_left.z = -0.58
		elif state == State.EMPTY_HANDED or state == State.OBSERVING:
			target_left.x = -0.42
			target_left.z = -0.24
		if _noticed_actual_pod:
			target_left.x = -0.28
			target_left.z = -0.12
		if _noticed_colleague:
			target_left.x = -0.18
			target_left.z = -0.08
		_left_arm.rotation = _left_arm.rotation.lerp(target_left, 0.18)
	if is_instance_valid(_right_arm):
		var target_right := _base_right_rotation
		if state == State.REACHING:
			target_right.x = -1.12
			target_right.z = 0.58
		elif state == State.EMPTY_HANDED or state == State.OBSERVING:
			target_right.x = -0.42
			target_right.z = 0.24
		if _noticed_actual_pod:
			target_right.x = -0.78
			target_right.z = 0.42
		if _noticed_colleague:
			target_right.x = -0.92
			target_right.z = 0.72 * _colleague_gesture_side
		_right_arm.rotation = _right_arm.rotation.lerp(target_right, 0.18)


func reset_response() -> void:
	_started = false
	state = State.WORKING
	_elapsed = 0.0
	_noticed_actual_pod = false
	_noticed_colleague = false
	_colleague_gesture_side = 1.0
	_inspection_active = false
	position = _base_position
	rotation.y = _base_yaw
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _base_left_rotation
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _base_right_rotation
