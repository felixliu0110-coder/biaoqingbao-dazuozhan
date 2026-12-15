extends Node3D
class_name EchoForestEncounter
## First authored echo experiment: a real branch reacts now; a distant branch
## repeats the same visible movement later without affecting physics.

signal real_event_triggered(pulse_token: StringName)
signal echo_replayed(pulse_token: StringName)
signal investigation_clue_observed(clue_id: StringName)
signal wrong_hollow_exposed
signal quiet_echo_seed_revealed
signal quiet_echo_seed_found

@export var player_path: NodePath = NodePath("../../../Player")
@export var expression_system_path: NodePath = NodePath("../../../ExpressionSystem")
@export var camera_controller_path: NodePath = NodePath("../../../Player/CameraRig/CameraController")
@export var level_flow_path: NodePath = NodePath("../../../LevelFlow")
@export_range(2.0, 20.0, 0.5) var activation_radius: float = 9.0
@export_range(0.2, 2.0, 0.05) var echo_delay: float = 0.85
@export_range(0.2, 3.0, 0.05) var response_duration: float = 0.65
@export_range(1.0, 4.0, 0.1) var observation_radius: float = 2.1
@export_range(0.5, 2.0, 0.1) var observation_hold_time: float = 1.1
@export_range(0.2, 0.9, 0.05) var observation_view_dot_threshold: float = 0.45
@export_range(2.0, 8.0, 0.25) var hollow_observation_radius: float = 5.0
@export_range(0.1, 1.0, 0.05) var hollow_observation_hold_time: float = 0.25
@export_range(0.5, 2.0, 0.1) var gate_open_duration: float = 0.8
@export_range(0.8, 3.0, 0.1) var synthesis_radius: float = 1.8
@export_range(0.2, 0.8, 0.05) var stillness_threshold: float = 0.55
@export_range(0.6, 2.0, 0.05) var quiet_seed_pickup_radius: float = 1.25

var _player: Node3D
var _expression_system: ExpressionSystem
var _camera_controller: CameraController
var _level_flow: LevelFlow
var _real_branch: Node3D
var _echo_branch: Node3D
var _false_leaf_pivot: Node3D
var _real_leaf_pivot: Node3D
var _echo_leaf_pivot: Node3D
var _fixed_rhythm_viewpoint: Node3D
var _echo_viewpoint: Node3D
var _wrong_hollow_pivot: Node3D
var _hollow_viewpoint: Node3D
var _root_gate_pivot: Node3D
var _root_gate_collision: CollisionShape3D
var _synthesis_viewpoint: Node3D
var _quiet_seed_pod: Node3D
var _quiet_seed_left_shell: Node3D
var _quiet_seed_right_shell: Node3D
var _quiet_seed_inner: Node3D
var _quiet_seed_open_amount: float = 0.0
var _quiet_seed_target_open: float = 0.0
var _quiet_seed_collect_elapsed: float = -1.0
var _quiet_seed_collect_start_y: float = 0.0
var _echo_timer: float = -1.0
var _real_time: float = 0.0
var _echo_time: float = 0.0
var _hollow_timer: float = -1.0
var _hollow_time: float = 0.0
var _hollow_base_yaw: float = 0.0
var _remembered_hollow_yaw: float = 0.0
var _current_hollow_event_yaw: float = 0.0
var _hollow_observation_hold := 0.0
var _gate_open_time := 0.0
var _has_remembered_hollow_direction := false
var _hollow_response_active := false
var _hollow_contradiction_pending := false
var _hollow_contradiction_observed := false
var _root_gate_opening := false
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
var _fixed_view_hold := 0.0
var _fixed_rhythm_observed := false
var _echo_observed := false
var _shared_correction_learned := false
var _canopy_pause_learned := false
var _reciprocal_echo_view_hold := 0.0
var _reciprocal_echo_observed := false


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_camera_controller = get_node_or_null(camera_controller_path) as CameraController
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_real_branch = get_node_or_null("RealEvent/BranchPivot") as Node3D
	_echo_branch = get_node_or_null("EchoEvent/BranchPivot") as Node3D
	_false_leaf_pivot = get_node_or_null("WindlessLeaves/FalseLeafPivot") as Node3D
	_real_leaf_pivot = get_node_or_null("WindlessLeaves/RealLeafPivot") as Node3D
	_echo_leaf_pivot = get_node_or_null("WindlessLeaves/EchoLeafPivot") as Node3D
	_fixed_rhythm_viewpoint = get_node_or_null("ObservationPoints/FixedRhythmViewpoint") as Node3D
	_echo_viewpoint = get_node_or_null("ObservationPoints/EchoViewpoint") as Node3D
	_wrong_hollow_pivot = get_node_or_null("WrongHollow/HollowPivot") as Node3D
	_hollow_viewpoint = get_node_or_null("ObservationPoints/HollowViewpoint") as Node3D
	_root_gate_pivot = get_node_or_null("RootGate/GatePivot") as Node3D
	_root_gate_collision = get_node_or_null("RootGate/GatePivot/GateBody/CollisionShape3D") as CollisionShape3D
	_synthesis_viewpoint = get_node_or_null("ObservationPoints/SynthesisViewpoint") as Node3D
	_quiet_seed_pod = get_node_or_null("QuietSeedPod") as Node3D
	_quiet_seed_left_shell = get_node_or_null("QuietSeedPod/LeftShellPivot") as Node3D
	_quiet_seed_right_shell = get_node_or_null("QuietSeedPod/RightShellPivot") as Node3D
	_quiet_seed_inner = get_node_or_null("QuietSeedPod/InnerSeed") as Node3D
	call_deferred("_restore_quiet_seed_state")
	call_deferred("_restore_shared_correction_memory")
	if is_instance_valid(_level_flow):
		if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
		if not _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.connect(_on_progress_restored)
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
	if is_instance_valid(_wrong_hollow_pivot):
		_hollow_base_yaw = _wrong_hollow_pivot.rotation.y
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("EchoForestEncounter: ExpressionSystem is not bound.")


func _exit_tree() -> void:
	if is_instance_valid(_level_flow):
		if _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)
		if _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.disconnect(_on_progress_restored)
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)


func _restore_shared_correction_memory() -> void:
	if not is_instance_valid(_level_flow):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	_shared_correction_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	_canopy_pause_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	_reciprocal_echo_observed = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)


func _on_milestone_confirmed(milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
	if milestone_id == LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION:
		_shared_correction_learned = true
	elif milestone_id == LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO:
		_reciprocal_echo_observed = true
	elif milestone_id == LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL:
		_canopy_pause_learned = true


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_shared_correction_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	_canopy_pause_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	_reciprocal_echo_observed = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)


func has_learned_non_mimic_echo() -> bool:
	return _shared_correction_learned


func has_observed_reciprocal_echo() -> bool:
	return _reciprocal_echo_observed


func has_learned_canopy_pause_signal() -> bool:
	return _canopy_pause_learned


func _restore_quiet_seed_state() -> void:
	# LevelFlow is a sibling service and may receive _ready() after this encounter.
	if (
		is_instance_valid(_level_flow)
		and (
			_level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_SEED)
			or _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
		)
	):
		_quiet_seed_open_amount = 1.0
		_quiet_seed_target_open = 1.0
		_apply_quiet_seed_pose()
		if _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED):
			_quiet_seed_inner.scale = Vector3.ZERO


func _process(delta: float) -> void:
	_ambient_elapsed += delta
	if _quiet_seed_open_amount != _quiet_seed_target_open:
		_quiet_seed_open_amount = move_toward(_quiet_seed_open_amount, _quiet_seed_target_open, delta * 2.8)
		_apply_quiet_seed_pose()
	_update_quiet_seed_collection()
	_update_quiet_seed_collection_feedback(delta)
	_update_observation(delta)
	_update_root_gate(delta)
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
	if _hollow_timer >= 0.0:
		_hollow_timer -= delta
		if _hollow_timer <= 0.0:
			_start_wrong_hollow_response()
	if _hollow_response_active:
		_hollow_time += delta
		var progress := clampf(_hollow_time / maxf(response_duration, 0.01), 0.0, 1.0)
		var eased := 0.5 - 0.5 * cos(progress * PI)
		_wrong_hollow_pivot.rotation.y = lerp_angle(_hollow_base_yaw, _remembered_hollow_yaw, eased)
		if progress >= 1.0:
			_hollow_response_active = false
	if _echo_timer >= 0.0:
		_echo_timer -= delta
		if _echo_timer <= 0.0:
			_start_echo_replay()
	if _echo_active:
		_echo_time += delta
		_apply_echo_pose(_echo_branch, _echo_base, _echo_time, response_duration)
		_apply_echo_pose(_echo_leaf_pivot, _echo_leaf_base, _echo_time, response_duration)
		if _echo_time >= response_duration:
			_echo_active = false
			_echo_branch.rotation = _echo_base
			if is_instance_valid(_echo_leaf_pivot):
				_echo_leaf_pivot.rotation = _echo_leaf_base


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int,
	_actor_id: String
) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty():
		return
	if not is_instance_valid(_player) or global_position.distance_to(_player.global_position) > activation_radius:
		return
	# A single pulse produces one real event and exactly one delayed echo.
	# A new pulse replaces a still-pending echo rather than stacking effects.
	_last_token = pulse_token
	_accepted_count += 1
	_try_reveal_quiet_echo_seed()
	if is_instance_valid(_wrong_hollow_pivot):
		var source_direction := _player.global_position - _wrong_hollow_pivot.global_position
		source_direction.y = 0.0
		if source_direction.length_squared() > 0.001:
			_current_hollow_event_yaw = atan2(source_direction.x, source_direction.z)
			if not _has_remembered_hollow_direction:
				_remembered_hollow_yaw = _current_hollow_event_yaw
				_has_remembered_hollow_direction = true
			else:
				_hollow_contradiction_pending = absf(wrapf(_current_hollow_event_yaw - _remembered_hollow_yaw, -PI, PI)) >= 1.0
			_hollow_observation_hold = 0.0
			_wrong_hollow_pivot.rotation.y = _hollow_base_yaw
			_hollow_timer = echo_delay
			_hollow_response_active = false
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
	if (
		_fixed_rhythm_observed
		and is_instance_valid(_player)
		and is_instance_valid(_echo_viewpoint)
		and _player.global_position.distance_to(_echo_viewpoint.global_position) <= observation_radius
		and _is_viewing(_echo_leaf_pivot)
		and not _echo_observed
	):
		_echo_observed = true
		investigation_clue_observed.emit(&"delayed_echo")
	if is_instance_valid(_echo_leaf_pivot):
		_echo_leaf_pivot.rotation = _echo_leaf_base
	echo_replayed.emit(_echo_token)


func _apply_echo_pose(branch: Node3D, base_rotation: Vector3, elapsed: float, duration: float) -> void:
	if not is_instance_valid(branch):
		return
	var progress := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var envelope := sin(progress * PI)
	# The forest initially repeats the old motion exactly. After the player has
	# witnessed the village learn from one another, this distant response opens
	# in a different direction: it has learned to respond, not merely copy.
	var response_angle := 0.34 if _shared_correction_learned else -0.58
	branch.rotation = base_rotation + Vector3(0.0, 0.0, response_angle * envelope)


func _apply_branch_pose(branch: Node3D, base_rotation: Vector3, elapsed: float, duration: float) -> void:
	if not is_instance_valid(branch):
		return
	var progress := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var envelope := sin(progress * PI)
	branch.rotation = base_rotation + Vector3(0.0, 0.0, -0.58 * envelope)


func _update_observation(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if not _fixed_rhythm_observed and is_instance_valid(_fixed_rhythm_viewpoint):
		var distance := _player.global_position.distance_to(_fixed_rhythm_viewpoint.global_position)
		if distance <= observation_radius and _is_viewing(_false_leaf_pivot):
			_fixed_view_hold += delta
			if _fixed_view_hold >= observation_hold_time:
				_fixed_rhythm_observed = true
				investigation_clue_observed.emit(&"fixed_rhythm")
		else:
			_fixed_view_hold = 0.0
	if (
		_shared_correction_learned
		and not _reciprocal_echo_observed
		and _echo_active
		and is_instance_valid(_echo_viewpoint)
		and is_instance_valid(_echo_branch)
		and _player.global_position.distance_to(_echo_viewpoint.global_position) <= observation_radius
		and _is_viewing(_echo_branch)
	):
		_reciprocal_echo_view_hold += delta
		if _reciprocal_echo_view_hold >= minf(observation_hold_time, response_duration * 0.7):
			_reciprocal_echo_observed = true
			if is_instance_valid(_level_flow):
				_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)
			investigation_clue_observed.emit(&"reciprocal_echo")
	else:
		_reciprocal_echo_view_hold = 0.0
	if (
		_hollow_contradiction_pending
		and not _hollow_contradiction_observed
		and _hollow_response_active
		and is_instance_valid(_hollow_viewpoint)
		and is_instance_valid(_wrong_hollow_pivot)
		and _player.global_position.distance_to(_hollow_viewpoint.global_position) <= hollow_observation_radius
		and _is_viewing(_wrong_hollow_pivot)
		and (not _canopy_pause_learned or is_false_rhythm_paused())
	):
		_hollow_observation_hold += delta
		if _hollow_observation_hold >= hollow_observation_hold_time:
			_hollow_contradiction_observed = true
			_hollow_contradiction_pending = false
			_root_gate_opening = true
			_gate_open_time = 0.0
			if is_instance_valid(_root_gate_collision):
				_root_gate_collision.set_deferred("disabled", true)
			investigation_clue_observed.emit(&"wrong_hollow")
			if is_instance_valid(_level_flow):
				_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
			wrong_hollow_exposed.emit()
	else:
		_hollow_observation_hold = 0.0


func _update_root_gate(delta: float) -> void:
	if not _root_gate_opening or not is_instance_valid(_root_gate_pivot):
		return
	_gate_open_time += delta
	var progress := clampf(_gate_open_time / maxf(gate_open_duration, 0.01), 0.0, 1.0)
	var eased := 0.5 - 0.5 * cos(progress * PI)
	_root_gate_pivot.rotation.y = lerpf(0.0, PI * 0.5, eased)
	if progress >= 1.0:
		_root_gate_opening = false


func _is_viewing(target: Node3D) -> bool:
	if not is_instance_valid(target) or not is_instance_valid(_camera_controller):
		return false
	var to_target := (target.global_position - _camera_controller.global_position).normalized()
	return _camera_controller.get_aim_forward().dot(to_target) >= observation_view_dot_threshold




func _try_reveal_quiet_echo_seed() -> void:
	if _quiet_seed_target_open > 0.5 or not is_instance_valid(_level_flow):
		return
	if (
		not _fixed_rhythm_observed
		or not _echo_observed
		or not is_instance_valid(_player)
		or not is_instance_valid(_synthesis_viewpoint)
		or not is_instance_valid(_false_leaf_pivot)
	):
		return
	if _player.global_position.distance_to(_synthesis_viewpoint.global_position) > synthesis_radius:
		return
	# The player has to act during the pause in the false, self-running rhythm.
	if absf(cos(_ambient_elapsed * 2.3)) > stillness_threshold:
		return
	if _level_flow.confirm_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_SEED):
		_quiet_seed_target_open = 1.0
		quiet_echo_seed_revealed.emit()


func _update_quiet_seed_collection() -> void:
	if (
		not is_instance_valid(_level_flow)
		or not is_instance_valid(_player)
		or not is_instance_valid(_quiet_seed_inner)
	):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	if (
		not snapshot.has_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_SEED)
		or snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
	):
		return
	if _player.global_position.distance_to(_quiet_seed_inner.global_position) > quiet_seed_pickup_radius:
		return
	if _level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED):
		_quiet_seed_collect_elapsed = 0.0
		_quiet_seed_collect_start_y = _quiet_seed_inner.position.y
		quiet_echo_seed_found.emit()


func _update_quiet_seed_collection_feedback(delta: float) -> void:
	if _quiet_seed_collect_elapsed < 0.0 or not is_instance_valid(_quiet_seed_inner):
		return
	_quiet_seed_collect_elapsed += delta
	var progress := clampf(_quiet_seed_collect_elapsed / 0.58, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	_quiet_seed_inner.position.y = _quiet_seed_collect_start_y + eased * 0.42
	_quiet_seed_inner.scale = Vector3.ONE * (1.0 - eased)
	if progress >= 1.0:
		_quiet_seed_collect_elapsed = -1.0
		_quiet_seed_inner.scale = Vector3.ZERO


func _apply_quiet_seed_pose() -> void:
	if is_instance_valid(_quiet_seed_left_shell):
		_quiet_seed_left_shell.rotation.z = lerpf(0.0, -0.88, _quiet_seed_open_amount)
	if is_instance_valid(_quiet_seed_right_shell):
		_quiet_seed_right_shell.rotation.z = lerpf(0.0, 0.88, _quiet_seed_open_amount)
	if is_instance_valid(_quiet_seed_inner):
		_quiet_seed_inner.scale = Vector3.ONE * maxf(0.04, _quiet_seed_open_amount)
		_quiet_seed_inner.position.y = lerpf(0.12, 0.42, _quiet_seed_open_amount)


func has_revealed_quiet_echo_seed() -> bool:
	return _quiet_seed_target_open > 0.5


func has_found_quiet_echo_seed() -> bool:
	return (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
	)

func has_observed_fixed_rhythm() -> bool:
	return _fixed_rhythm_observed


func has_observed_delayed_echo() -> bool:
	return _echo_observed


func get_investigation_clue_count() -> int:
	return int(_fixed_rhythm_observed) + int(_echo_observed)


func _start_wrong_hollow_response() -> void:
	_hollow_timer = -1.0
	if not is_instance_valid(_wrong_hollow_pivot) or not _has_remembered_hollow_direction:
		return
	_hollow_time = 0.0
	_hollow_response_active = true


func has_wrong_hollow_memory() -> bool:
	return _has_remembered_hollow_direction


func has_exposed_wrong_hollow() -> bool:
	return _hollow_contradiction_observed


func is_root_gate_open() -> bool:
	return _root_gate_opening or (is_instance_valid(_root_gate_pivot) and absf(_root_gate_pivot.rotation.y) >= PI * 0.49)


func get_wrong_hollow_yaw() -> float:
	if not is_instance_valid(_wrong_hollow_pivot):
		return 0.0
	return _wrong_hollow_pivot.rotation.y


func get_remembered_hollow_yaw() -> float:
	return _remembered_hollow_yaw


func get_accepted_event_count() -> int:
	return _accepted_count


func is_echo_pending() -> bool:
	return _echo_timer >= 0.0


func is_echo_active() -> bool:
	return _echo_active


func is_false_rhythm_paused() -> bool:
	return absf(cos(_ambient_elapsed * 2.3)) <= stillness_threshold
