extends Node3D
class_name ForestVillagePrematureResponse
## 只编排本遭遇的事实顺序；种荚物理、居民表演与阿笑观察互不写入对方状态。

signal mismatch_observed
signal encounter_ready_to_leave

enum Phase { WAITING, RESPONSE_PLAYED, MISMATCH_CONFIRMED, COMPLETE }

@export var player_path: NodePath = NodePath("../../../Player")
@export var level_flow_path: NodePath = NodePath("../../../LevelFlow")
@export var pod_path: NodePath = NodePath("SeedPod")
@export var resident_path: NodePath = NodePath("ResidentReceiver")
@export var second_resident_path: NodePath = NodePath("ResidentWorker")
@export var axiao_path: NodePath = NodePath("AxiaoObserver")
@export var catch_point_path: NodePath = NodePath("CatchPoint")
@export var bell_tree_path: NodePath = NodePath("BellTree")
@export var village_exit_marker_path: NodePath = NodePath("VillageExit/Marker")
@export_range(1.0, 8.0, 0.1) var bell_tree_exit_radius: float = 1.55
@export_range(2.0, 12.0, 0.1) var approach_radius: float = 7.0
@export var response_check_delay: float = 2.1
@export var mismatch_distance: float = 1.35
@export var reset_height: float = -3.0

var phase: Phase = Phase.WAITING
var _player: CharacterBody3D
var _level_flow: LevelFlow
var _pod: RigidBody3D
var _resident: PrematureResponseResident
var _second_resident: Node3D
var _axiao: Node3D
var _axiao_base_position := Vector3.ZERO
var _catch_point: Marker3D
var _bell_tree: Node3D
var _village_exit_marker: Node3D
var _axiao_base_rotation := Vector3.ZERO
var _axiao_left_arm: Node3D
var _axiao_right_arm: Node3D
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
var _canopy_pause_learned := false
var _pod_pause_hold := 0.0
const POD_PAUSE_LINEAR_SPEED := 0.16
const POD_PAUSE_ANGULAR_SPEED := 0.22
const POD_PAUSE_CONFIRM_TIME := 0.55


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	if is_instance_valid(_level_flow):
		var initial_snapshot := _level_flow.get_progress_snapshot()
		_canopy_pause_learned = (
			is_instance_valid(initial_snapshot)
			and initial_snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
		)
	if is_instance_valid(_player):
		_last_player_position = _player.global_position
		_has_last_player_position = true
	_pod = get_node_or_null(pod_path) as RigidBody3D
	_resident = get_node_or_null(resident_path) as PrematureResponseResident
	_second_resident = get_node_or_null(second_resident_path) as Node3D
	_axiao = get_node_or_null(axiao_path) as Node3D
	_axiao_left_arm = get_node_or_null(NodePath("AxiaoObserver/LeftArm")) as Node3D
	_axiao_right_arm = get_node_or_null(NodePath("AxiaoObserver/RightArm")) as Node3D
	if is_instance_valid(_axiao_left_arm):
		_axiao_left_base = _axiao_left_arm.rotation
	if is_instance_valid(_axiao_right_arm):
		_axiao_right_base = _axiao_right_arm.rotation
	_catch_point = get_node_or_null(catch_point_path) as Marker3D
	_bell_tree = get_node_or_null(bell_tree_path) as Node3D
	_village_exit_marker = get_node_or_null(village_exit_marker_path) as Node3D
	_configure_axiao_presentation()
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
	else:
		call_deferred("_restore_persistent_village_memory")


func _process(delta: float) -> void:
	if phase == Phase.COMPLETE:
		return
	_detect_player_respawn()
	var exit_target := _village_exit_marker if is_instance_valid(_village_exit_marker) else _bell_tree
	if is_instance_valid(_player) and is_instance_valid(exit_target):
		if _player.global_position.distance_to(exit_target.global_position) <= bell_tree_exit_radius:
			continue_to_bell_tree()
			return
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
	if _canopy_pause_learned:
		_update_pause_aware_response(delta)
		_update_axiao_gesture()
		return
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


func _configure_axiao_presentation() -> void:
	if not is_instance_valid(_axiao) or not is_instance_valid(_resident):
		return
	# Keep A-Xiao facing the receiver; visible arms and hands are separate scene meshes.
	_axiao.position = Vector3(-1.7, 0.0, -1.9)
	_axiao_base_position = _axiao.position
	var to_resident := _resident.position - _axiao.position
	to_resident.y = 0.0
	if to_resident.length_squared() > 0.01:
		_axiao.rotation.y = atan2(-to_resident.x, -to_resident.z)
	_axiao_base_rotation = _axiao.rotation


func _begin_responses() -> void:
	if _response_started:
		return
	_response_started = true
	_player_changed_pod_route = false
	_elapsed = 0.0
	phase = Phase.WAITING
	var current_snapshot: ProgressSnapshot
	if is_instance_valid(_level_flow):
		current_snapshot = _level_flow.get_progress_snapshot()
	_canopy_pause_learned = (
		is_instance_valid(current_snapshot)
		and current_snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	)
	_pod_pause_hold = 0.0
	if not _canopy_pause_learned:
		_resident.begin_response()
		if is_instance_valid(_second_resident):
			_second_resident.begin_response()


func _on_seed_pod_pushed(pod: RigidBody3D, _impulse: Vector3) -> void:
	if pod == _pod and phase != Phase.COMPLETE:
		_player_changed_pod_route = true


func _update_axiao_gesture() -> void:
	if not is_instance_valid(_resident) or not is_instance_valid(_axiao):
		return
	var can_copy := phase != Phase.MISMATCH_CONFIRMED and phase != Phase.COMPLETE
	var reach_amount := 0.0
	if can_copy:
		if _resident.state == PrematureResponseResident.State.ANTICIPATING:
			reach_amount = 0.42
		elif _resident.state == PrematureResponseResident.State.REACHING:
			reach_amount = 1.0
	# A-Xiao mirrors the resident with a short body lean and visible two-arm reach.
	var toward_resident := _resident.position - _axiao_base_position
	toward_resident.y = 0.0
	if toward_resident.length_squared() > 0.01:
		var step_target := _axiao_base_position + toward_resident.normalized() * 0.42 * reach_amount
		_axiao.position = _axiao.position.lerp(step_target, 0.16)
	var target_rotation := _axiao_base_rotation
	target_rotation.z = -0.08 * reach_amount
	_axiao.rotation = _axiao.rotation.lerp(target_rotation, 0.16)
	var left_target := _axiao_left_base
	var right_target := _axiao_right_base
	left_target.x = -0.95 * reach_amount
	right_target.x = -0.95 * reach_amount
	if is_instance_valid(_axiao_left_arm):
		_axiao_left_arm.rotation = _axiao_left_arm.rotation.lerp(left_target, 0.18)
	if is_instance_valid(_axiao_right_arm):
		_axiao_right_arm.rotation = _axiao_right_arm.rotation.lerp(right_target, 0.18)


func _update_pause_aware_response(delta: float) -> void:
	# The canopy lesson changes the residents' actual decision rule: they no
	# longer act on the old clock. They wait for the player's diverted seed pod
	# to become physically still, then inspect where it really came to rest.
	if phase == Phase.MISMATCH_CONFIRMED or not _player_changed_pod_route:
		return
	if not is_instance_valid(_pod) or not is_instance_valid(_second_resident) or not is_instance_valid(_resident):
		return
	if (
		_pod.linear_velocity.length() <= POD_PAUSE_LINEAR_SPEED
		and _pod.angular_velocity.length() <= POD_PAUSE_ANGULAR_SPEED
	):
		_pod_pause_hold += delta
	else:
		_pod_pause_hold = 0.0
	if _pod_pause_hold < POD_PAUSE_CONFIRM_TIME:
		return
	phase = Phase.MISMATCH_CONFIRMED
	_second_resident.notice_actual_pod(_pod.global_position)
	_resident.notice_colleague_inspecting(_second_resident.global_position, _pod.global_position)
	if is_instance_valid(_level_flow):
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	if is_instance_valid(_axiao):
		_axiao.set_meta("has_observed_mismatch", true)
	mismatch_observed.emit()


func _confirm_or_retry_observation() -> void:
	if not _player_changed_pod_route:
		return
	if not is_instance_valid(_pod) or not is_instance_valid(_catch_point):
		return
	var distance := _pod.global_position.distance_to(_catch_point.global_position)
	if distance <= mismatch_distance:
		return
	phase = Phase.MISMATCH_CONFIRMED
	# This is a durable chapter fact: the player changed the route, then both
	# residents abandoned the stale response and compared the real outcome.
	if is_instance_valid(_level_flow):
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	if is_instance_valid(_second_resident):
		_second_resident.notice_actual_pod(_pod.global_position)
		_resident.notice_colleague_inspecting(_second_resident.global_position, _pod.global_position)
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
	_pod_pause_hold = 0.0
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
	encounter_ready_to_leave.emit()



func _restore_persistent_village_memory() -> void:
	if not is_instance_valid(_level_flow) or not is_instance_valid(_pod):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	if not snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION):
		return
	if is_instance_valid(_second_resident) and _second_resident.has_method("restore_shared_correction_memory"):
		_second_resident.call("restore_shared_correction_memory", _pod.global_position, true, false)
	if is_instance_valid(_resident) and _resident.has_method("restore_shared_correction_memory"):
		_resident.call("restore_shared_correction_memory", _second_resident.global_position, false, true)
