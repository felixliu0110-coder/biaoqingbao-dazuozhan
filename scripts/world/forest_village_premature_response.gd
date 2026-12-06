extends Node3D
class_name ForestVillagePrematureResponse
## 只编排本遭遇的事实顺序；种荚物理、居民表演与阿笑观察互不写入对方状态。

signal mismatch_observed
signal encounter_ready_to_leave

enum Phase { WAITING, RESPONSE_PLAYED, MISMATCH_CONFIRMED, COMPLETE }

@export var player_path: NodePath = NodePath("../../../Player")
@export var pod_path: NodePath = NodePath("SeedPod")
@export var resident_path: NodePath = NodePath("ResidentReceiver")
@export var second_resident_path: NodePath = NodePath("ResidentWorker")
@export var axiao_path: NodePath = NodePath("AxiaoObserver")
@export var catch_point_path: NodePath = NodePath("CatchPoint")
@export var bell_tree_path: NodePath = NodePath("BellTree")
@export var village_exit_marker_path: NodePath = NodePath("VillageExit/Marker")
@export var axiao_left_arm_path: NodePath = NodePath("AxiaoObserver/LeftArm")
@export var axiao_right_arm_path: NodePath = NodePath("AxiaoObserver/RightArm")
@export var camera_controller_path: NodePath = NodePath("../../../Player/CameraRig/CameraController")
@export var camera_composition_target_path: NodePath = NodePath("CameraCompositionTarget")
@export_range(4.0, 14.0, 0.5) var camera_assist_radius: float = 8.0
@export_range(0.05, 0.35, 0.01) var camera_composition_weight: float = 0.22
@export_range(1.0, 8.0, 0.1) var bell_tree_exit_radius: float = 1.55
@export_range(2.0, 12.0, 0.1) var approach_radius: float = 7.0
@export var response_check_delay: float = 2.1
@export var mismatch_distance: float = 1.35
@export var reset_height: float = -3.0

var phase: Phase = Phase.WAITING
var _player: CharacterBody3D
var _pod: RigidBody3D
var _resident: PrematureResponseResident
var _second_resident: Node3D
var _axiao: Node3D
var _catch_point: Marker3D
var _bell_tree: Node3D
var _village_exit_marker: Node3D
var _axiao_left_arm: Node3D
var _axiao_right_arm: Node3D
var _camera_controller: CameraController
var _camera_composition_target: Node3D
var _axiao_left_base := Vector3.ZERO
var _axiao_right_base := Vector3.ZERO
var _elapsed := 0.0
var _response_started := false
var _approach_armed := false
var _last_player_position := Vector3.ZERO
var _has_last_player_position := false
@export_range(5.0, 20.0, 0.5) var respawn_teleport_threshold: float = 8.0
var _player_changed_pod_route := false
var _push_controller: SeedPodPushController
var _pod_start_transform: Transform3D


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	if is_instance_valid(_player):
		_last_player_position = _player.global_position
		_has_last_player_position = true
	_pod = get_node_or_null(pod_path) as RigidBody3D
	_resident = get_node_or_null(resident_path) as PrematureResponseResident
	_second_resident = get_node_or_null(second_resident_path) as Node3D
	_axiao = get_node_or_null(axiao_path) as Node3D
	_catch_point = get_node_or_null(catch_point_path) as Marker3D
	_bell_tree = get_node_or_null(bell_tree_path) as Node3D
	_village_exit_marker = get_node_or_null(village_exit_marker_path) as Node3D
	_axiao_left_arm = get_node_or_null(axiao_left_arm_path) as Node3D
	_axiao_right_arm = get_node_or_null(axiao_right_arm_path) as Node3D
	_camera_controller = get_node_or_null(camera_controller_path) as CameraController
	_camera_composition_target = get_node_or_null(camera_composition_target_path) as Node3D
	if is_instance_valid(_axiao_left_arm):
		_axiao_left_base = _axiao_left_arm.rotation
	if is_instance_valid(_axiao_right_arm):
		_axiao_right_base = _axiao_right_arm.rotation
	if is_instance_valid(_pod):
		_pod_start_transform = _pod.global_transform
	if is_instance_valid(_player) and is_instance_valid(_resident):
		# A scene that loads with the player already inside the trigger radius
		# must not play the whole gesture on the loading frame. Arm only after
		# the player has been outside, then let a real approach start the beat.
		_approach_armed = (
			_player.global_position.distance_to(_resident.global_position)
			> approach_radius
		)
	if is_instance_valid(_player):
		_push_controller = _player.get_node_or_null("SeedPodPushController") as SeedPodPushController
		if not is_instance_valid(_push_controller):
			_push_controller = SeedPodPushController.new()
			_push_controller.name = "SeedPodPushController"
			_player.add_child(_push_controller)
		if not _push_controller.pod_pushed.is_connected(_on_seed_pod_pushed):
			_push_controller.pod_pushed.connect(_on_seed_pod_pushed)
	if not _has_required_nodes():
		push_error("ForestVillagePrematureResponse: required encounter nodes are missing.")
		set_process(false)


func _process(delta: float) -> void:
	if phase == Phase.COMPLETE:
		_clear_camera_composition()
		return
	_detect_player_respawn()
	var exit_target := _village_exit_marker if is_instance_valid(_village_exit_marker) else _bell_tree
	if is_instance_valid(_player) and is_instance_valid(exit_target):
		if _player.global_position.distance_to(exit_target.global_position) <= bell_tree_exit_radius:
			continue_to_bell_tree()
			return
	_update_camera_composition()
	if not _response_started:
		if not is_instance_valid(_player) or not is_instance_valid(_resident):
			return
		var player_distance := _player.global_position.distance_to(_resident.global_position)
		if player_distance > approach_radius:
			_approach_armed = true
			return
		if not _approach_armed:
			return
		_begin_responses()
	_elapsed += delta
	if is_instance_valid(_pod) and _pod.global_position.y < reset_height:
		reset_seed_pod()
	if phase == Phase.WAITING and _elapsed >= response_check_delay:
		phase = Phase.RESPONSE_PLAYED
	if phase == Phase.RESPONSE_PLAYED and is_instance_valid(_resident):
		if _resident.state == PrematureResponseResident.State.OBSERVING:
			_confirm_or_retry_observation()
	_update_axiao_gesture()



func _detect_player_respawn() -> void:
	if not is_instance_valid(_player):
		return
	var current_position := _player.global_position
	if not _has_last_player_position:
		_last_player_position = current_position
		_has_last_player_position = true
		return
	var displacement := current_position.distance_to(_last_player_position)
	_last_player_position = current_position
	# A checkpoint respawn is a discontinuous position change, not a normal
	# approach-distance transition. Restore the encounter before the player
	# walks back into the village.
	if displacement >= respawn_teleport_threshold:
		_recover_after_player_respawn()


func _recover_after_player_respawn() -> void:
	if phase == Phase.COMPLETE:
		return
	reset_seed_pod()
	# Respawn is an explicit new attempt. Do not require an extra walk-out /
	# walk-in cycle if the checkpoint happens to be inside the approach radius.
	_approach_armed = true
	if is_instance_valid(_player):
		_last_player_position = _player.global_position
		_has_last_player_position = true


func _update_camera_composition() -> void:
	if not is_instance_valid(_camera_controller):
		return
	if (
		is_instance_valid(_player)
		and is_instance_valid(_camera_composition_target)
		and _player.global_position.distance_to(_camera_composition_target.global_position)
		<= camera_assist_radius
	):
		_camera_controller.set_composition_target(
			_camera_composition_target,
			camera_composition_weight
		)
	else:
		_clear_camera_composition()


func _clear_camera_composition() -> void:
	if is_instance_valid(_camera_controller):
		_camera_controller.clear_composition_target(_camera_composition_target)


func _begin_responses() -> void:
	if _response_started:
		return
	_response_started = true
	_player_changed_pod_route = false
	_elapsed = 0.0
	phase = Phase.WAITING
	_resident.begin_response()
	if is_instance_valid(_second_resident):
		_second_resident.begin_response()


func _on_seed_pod_pushed(pod: RigidBody3D, _impulse: Vector3) -> void:
	if pod == _pod and phase != Phase.COMPLETE:
		_player_changed_pod_route = true


func _update_axiao_gesture() -> void:
	if not is_instance_valid(_resident):
		return
	var is_copying_reach := (
		phase != Phase.MISMATCH_CONFIRMED
		and phase != Phase.COMPLETE
		and _resident.state == PrematureResponseResident.State.REACHING
	)
	var left_target := _axiao_left_base
	var right_target := _axiao_right_base
	if is_copying_reach:
		left_target.x = 1.0
		left_target.z = -0.48
		right_target.x = 1.0
		right_target.z = 0.48
	if is_instance_valid(_axiao_left_arm):
		_axiao_left_arm.rotation = _axiao_left_arm.rotation.lerp(left_target, 0.16)
	if is_instance_valid(_axiao_right_arm):
		_axiao_right_arm.rotation = _axiao_right_arm.rotation.lerp(right_target, 0.16)


func _confirm_or_retry_observation() -> void:
	if not _player_changed_pod_route:
		return
	if not is_instance_valid(_pod) or not is_instance_valid(_catch_point):
		return
	var distance := _pod.global_position.distance_to(_catch_point.global_position)
	if distance <= mismatch_distance:
		return
	phase = Phase.MISMATCH_CONFIRMED
	if is_instance_valid(_axiao):
		_axiao.set_meta("has_observed_mismatch", true)
		_axiao.rotation.y = lerp_angle(_axiao.rotation.y, 0.7, 0.35)
	mismatch_observed.emit()


func reset_seed_pod() -> void:
	if not is_instance_valid(_pod):
		return
	_pod.freeze = true
	_pod.global_transform = _pod_start_transform
	_pod.linear_velocity = Vector3.ZERO
	_pod.angular_velocity = Vector3.ZERO
	_pod.sleeping = false
	_pod.freeze = false
	if is_instance_valid(_resident):
		_resident.reset_response()
	if is_instance_valid(_second_resident):
		_second_resident.reset_response()
	_response_started = false
	_approach_armed = false
	_player_changed_pod_route = false
	phase = Phase.WAITING
	_elapsed = 0.0


func _has_required_nodes() -> bool:
	return (
		is_instance_valid(_pod)
		and is_instance_valid(_resident)
		and is_instance_valid(_second_resident)
		and is_instance_valid(_catch_point)
	)


func continue_to_bell_tree() -> void:
	if phase == Phase.COMPLETE:
		return
	phase = Phase.COMPLETE
	_clear_camera_composition()
	encounter_ready_to_leave.emit()
