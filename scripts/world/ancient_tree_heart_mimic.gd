extends Node3D
class_name AncientTreeHeartMimic
## A deliberately bounded observer: it snapshots one visible player movement,
## telegraphs the copy, then executes the stale destination without retargeting.

signal action_observed(target_position: Vector3)
signal copy_prepared(target_position: Vector3)
signal copy_completed(target_position: Vector3)
signal copy_missed_condition(target_position: Vector3, remembered_condition: Vector3, current_condition: Vector3)
signal copy_interrupted(target_position: Vector3, current_condition: Vector3)
signal root_heart_answered

enum State {
	OBSERVING,
	PREPARING,
	EXECUTING,
	RECOVERING,
	DISARMED,
}

@export var player_path: NodePath
@export var mimic_body_path: NodePath
@export var left_arm_path: NodePath
@export var right_arm_path: NodePath
@export var safe_landing_reference_path: NodePath
@export var telegraph_marker_path: NodePath
@export var level_flow_path: NodePath
@export var expression_system_path: NodePath
@export var root_heart_core_path: NodePath
@export var counter_route_bridge_path: NodePath
@export var root_heart_exit_path: NodePath
@export var shift_condition_on_first_observation: bool = false
@export var condition_shift_offset := Vector3(1.2, 0.0, 0.0)
@export_range(0.1, 1.5, 0.05) var condition_shift_duration: float = 0.55
@export_range(0.1, 2.0, 0.05) var condition_change_threshold: float = 0.35
@export_range(0.1, 2.0, 0.05) var observation_distance: float = 0.9
@export_range(2.0, 20.0, 0.5) var observation_radius: float = 7.0
@export_range(0.2, 2.0, 0.05) var preparation_duration: float = 0.7
@export_range(0.5, 6.0, 0.1) var copy_speed: float = 2.8
@export_range(0.1, 1.0, 0.05) var recovery_duration: float = 0.35

var state: State = State.OBSERVING
var _player: Node3D
var _mimic_body: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_arm_base_rotation := Vector3.ZERO
var _right_arm_base_rotation := Vector3.ZERO
var _safe_landing_reference: Node3D
var _telegraph_marker: Node3D
var _level_flow: LevelFlow
var _expression_system: ExpressionSystem
var _misread_pattern_learned := false
var _shared_correction_learned := false
var _canopy_pause_learned := false
var _root_heart_core: Node3D
var _counter_route_bridge: AnimatableBody3D
var _counter_route_bridge_shape: CollisionShape3D
var _counter_route_bridge_visual: MeshInstance3D
var _root_condition_resolved := false
var _root_heart_exit: StaticBody3D
var _root_heart_exit_shape: CollisionShape3D
var _root_heart_exit_visual: MeshInstance3D
var _safe_landing_initial_position := Vector3.ZERO
var _mimic_base_scale := Vector3.ONE
var _condition_shifted := false
var _state_elapsed := 0.0
var _remembered_safe_landing_position := Vector3.ZERO
var _condition_mismatch_count := 0
var _last_player_position := Vector3.ZERO
var _pending_target_position := Vector3.ZERO
var _state_time := 0.0
var _observed_action_count := 0

const COUNTERPLAY_PAUSE_START_RATIO := 0.55
const COUNTERPLAY_PAUSE_END_RATIO := 0.88


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_mimic_body = get_node_or_null(mimic_body_path) as Node3D
	_left_arm = get_node_or_null(left_arm_path) as Node3D
	_right_arm = get_node_or_null(right_arm_path) as Node3D
	if is_instance_valid(_left_arm):
		_left_arm_base_rotation = _left_arm.rotation
	if is_instance_valid(_right_arm):
		_right_arm_base_rotation = _right_arm.rotation
	_safe_landing_reference = get_node_or_null(safe_landing_reference_path) as Node3D
	_telegraph_marker = get_node_or_null(telegraph_marker_path) as Node3D
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_root_heart_core = get_node_or_null(root_heart_core_path) as Node3D
	_counter_route_bridge = get_node_or_null(counter_route_bridge_path) as AnimatableBody3D
	var root_heart_exit := get_node_or_null(root_heart_exit_path) as StaticBody3D
	_root_heart_exit = root_heart_exit
	if is_instance_valid(root_heart_exit):
		_root_heart_exit_shape = root_heart_exit.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_root_heart_exit_visual = root_heart_exit.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(_root_heart_exit_shape):
			_root_heart_exit_shape.disabled = true
		if is_instance_valid(_root_heart_exit_visual):
			_root_heart_exit_visual.visible = false
	if is_instance_valid(_counter_route_bridge):
		_counter_route_bridge_shape = _counter_route_bridge.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_counter_route_bridge_visual = _counter_route_bridge.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(_counter_route_bridge_shape) and _counter_route_bridge_shape.shape is BoxShape3D:
			_counter_route_bridge_shape.shape = (_counter_route_bridge_shape.shape as BoxShape3D).duplicate()
		if is_instance_valid(_counter_route_bridge_shape):
			_counter_route_bridge_shape.disabled = true
		if is_instance_valid(_counter_route_bridge_visual):
			_counter_route_bridge_visual.visible = false
	if is_instance_valid(_root_heart_core):
		_root_heart_core.visible = false
	if is_instance_valid(_level_flow):
		if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
		if not _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.connect(_on_progress_restored)
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	if is_instance_valid(_safe_landing_reference):
		_safe_landing_initial_position = _safe_landing_reference.global_position
	call_deferred("_restore_mimic_progress")
	if is_instance_valid(_mimic_body):
		_mimic_base_scale = _mimic_body.scale
	if is_instance_valid(_telegraph_marker):
		_telegraph_marker.visible = false
	if is_instance_valid(_player):
		_last_player_position = _player.global_position
	else:
		push_warning("AncientTreeHeartMimic: player_path is not bound.")
	if not is_instance_valid(_mimic_body):
		push_warning("AncientTreeHeartMimic: mimic_body_path is not bound.")


func _exit_tree() -> void:
	if is_instance_valid(_level_flow):
		if _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)
		if _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.disconnect(_on_progress_restored)
	if is_instance_valid(_expression_system) and _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.disconnect(_on_pulse_released)


func _physics_process(_delta: float) -> void:
	_try_confirm_true_root_landing()
	# The landing pad can continue its authored slide after the counterplay
	# pulse. Keep the unlocked bridge attached to the live physical endpoints,
	# not just to the positions sampled at the instant it was unlocked.
	if is_instance_valid(_level_flow):
		var snapshot := _level_flow.get_progress_snapshot()
		if snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY):
			_align_counter_route_bridge()


func _try_confirm_true_root_landing() -> void:
	if _root_condition_resolved or not is_instance_valid(_level_flow):
		return
	if not _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY):
		return
	if not _player is CharacterBody3D or not is_instance_valid(_safe_landing_reference):
		return
	var player_body := _player as CharacterBody3D
	if not player_body.is_on_floor():
		return
	var standing_on_real_root := false
	for index in player_body.get_slide_collision_count():
		if player_body.get_slide_collision(index).get_collider() == _safe_landing_reference:
			standing_on_real_root = true
			break
	if not standing_on_real_root:
		return
	_root_condition_resolved = _level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING)
	if _root_condition_resolved and is_instance_valid(_root_heart_core):
		_root_heart_core.visible = true


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_mimic_body):
		return
	match state:
		State.OBSERVING:
			_observe_player_motion()
		State.PREPARING:
			_state_time -= delta
			_state_elapsed += delta
			_mimic_body.scale = _mimic_base_scale * (1.0 + 0.055 * absf(sin(_state_elapsed * 10.0)))
			_mimic_body.look_at(Vector3(_pending_target_position.x, _mimic_body.global_position.y, _pending_target_position.z), Vector3.UP)
			_update_preparation_gesture()
			if _state_time <= 0.0:
				_mimic_body.scale = _mimic_base_scale
				if is_instance_valid(_telegraph_marker):
					_telegraph_marker.visible = false
				_state_elapsed = 0.0
				state = State.EXECUTING
				copy_prepared.emit(_pending_target_position)
		State.EXECUTING:
			_state_elapsed += delta
			_update_copy_gesture()
			_mimic_body.global_position = _mimic_body.global_position.move_toward(
				_pending_target_position,
				copy_speed * delta
			)
			if _mimic_body.global_position.distance_to(_pending_target_position) <= 0.05:
				_mimic_body.global_position = _pending_target_position
				if is_instance_valid(_safe_landing_reference):
					var current_condition := _safe_landing_reference.global_position
					if current_condition.distance_to(_remembered_safe_landing_position) > condition_change_threshold:
						_condition_mismatch_count += 1
						if is_instance_valid(_level_flow):
							_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)
						copy_missed_condition.emit(
							_pending_target_position,
							_remembered_safe_landing_position,
							current_condition
						)
				_reset_copy_gesture()
				state = State.RECOVERING
				_state_time = recovery_duration
				copy_completed.emit(_pending_target_position)
		State.RECOVERING:
			_state_time -= delta
			if _state_time <= 0.0:
				_last_player_position = _player.global_position
				state = State.OBSERVING
		State.DISARMED:
			pass


func _observe_player_motion() -> void:
	var current_position := _player.global_position
	if _mimic_body.global_position.distance_to(current_position) > observation_radius:
		_last_player_position = current_position
		return
	if current_position.distance_to(_last_player_position) < observation_distance:
		return
	_pending_target_position = current_position
	if is_instance_valid(_telegraph_marker):
		_telegraph_marker.global_position = Vector3(current_position.x, 0.055, current_position.z)
		_telegraph_marker.visible = true
	if is_instance_valid(_safe_landing_reference):
		_remembered_safe_landing_position = _safe_landing_reference.global_position
	_last_player_position = current_position
	_observed_action_count += 1
	state = State.PREPARING
	_state_time = preparation_duration
	_state_elapsed = 0.0
	if shift_condition_on_first_observation and not _condition_shifted and is_instance_valid(_safe_landing_reference):
		_condition_shifted = true
		var shifted_position := _safe_landing_reference.global_position + condition_shift_offset
		var shift_tween := create_tween()
		shift_tween.tween_property(_safe_landing_reference, "global_position", shifted_position, condition_shift_duration)
	action_observed.emit(_pending_target_position)


func _on_milestone_confirmed(milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
	if milestone_id == LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN:
		_misread_pattern_learned = true
	elif milestone_id == LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION:
		_shared_correction_learned = true
	elif milestone_id == LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL:
		_canopy_pause_learned = true
	elif milestone_id == LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY:
		_sync_root_heart_exit_path(_level_flow.get_progress_snapshot())
		_apply_counterplay_aftermath()
	elif milestone_id == LevelFlow.MILESTONE_ANSWERED_ROOT_HEART:
		_sync_root_heart_exit_path(_level_flow.get_progress_snapshot())


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_misread_pattern_learned = (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
	)
	_shared_correction_learned = (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	)
	_canopy_pause_learned = (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	)
	_sync_counter_route_bridge(snapshot)
	_sync_root_heart_exit_path(snapshot)
	if is_instance_valid(snapshot) and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY):
		_apply_counterplay_aftermath()


func _sync_root_heart_exit_path(snapshot: ProgressSnapshot) -> void:
	# The answered heart opens the ordinary exit. The learned counterplay is
	# an alternate solution: its bridge must land on a physically usable exit
	# platform, otherwise the player walks off the bridge into an inactive pad.
	var path_unlocked := (
		is_instance_valid(snapshot)
		and (
			snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
			or snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
		)
	)
	if is_instance_valid(_root_heart_exit_shape):
		_root_heart_exit_shape.disabled = not path_unlocked
	if is_instance_valid(_root_heart_exit_visual):
		_root_heart_exit_visual.visible = path_unlocked


func _sync_counter_route_bridge(snapshot: ProgressSnapshot) -> void:
	# The counter-route is a real span between the *current* root landing and
	# the exit, not a decorative bridge left at the root's old position.
	_align_counter_route_bridge()
	var route_unlocked := (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	)
	if is_instance_valid(_counter_route_bridge_shape):
		_counter_route_bridge_shape.set_deferred("disabled", not route_unlocked)
	if is_instance_valid(_counter_route_bridge_visual):
		_counter_route_bridge_visual.visible = route_unlocked


func _align_counter_route_bridge() -> void:
	if (
		not is_instance_valid(_counter_route_bridge)
		or not is_instance_valid(_safe_landing_reference)
		or not is_instance_valid(_root_heart_exit)
		or not is_instance_valid(_counter_route_bridge_shape)
	):
		return
	var landing_collision := _safe_landing_reference.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var exit_collision := _root_heart_exit.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not is_instance_valid(landing_collision) or not is_instance_valid(exit_collision):
		return
	var landing_box := landing_collision.shape as BoxShape3D
	var exit_box := exit_collision.shape as BoxShape3D
	var bridge_box := _counter_route_bridge_shape.shape as BoxShape3D
	if landing_box == null or exit_box == null or bridge_box == null:
		return
	# Connect the exposed platform edges, not their centers. Center-to-center
	# alignment leaves the bridge sloping below the root pad while it is still
	# underneath the pad footprint; the player's capsule then remains supported
	# by the higher pad and collides with the bridge's side at the edge.
	var landing_surface := _safe_landing_reference.global_transform * Vector3(0.0, landing_box.size.y * 0.5, 0.0)
	var exit_surface := _root_heart_exit.global_transform * Vector3(0.0, exit_box.size.y * 0.5, 0.0)
	var horizontal_direction := Vector3(exit_surface.x - landing_surface.x, 0.0, exit_surface.z - landing_surface.z).normalized()
	if horizontal_direction.length_squared() < 0.0025:
		return
	var landing_extent := (
		absf(horizontal_direction.dot(_safe_landing_reference.global_transform.basis.x.normalized())) * landing_box.size.x * 0.5
		+ absf(horizontal_direction.dot(_safe_landing_reference.global_transform.basis.z.normalized())) * landing_box.size.z * 0.5
	)
	var exit_extent := (
		absf(horizontal_direction.dot(_root_heart_exit.global_transform.basis.x.normalized())) * exit_box.size.x * 0.5
		+ absf(horizontal_direction.dot(_root_heart_exit.global_transform.basis.z.normalized())) * exit_box.size.z * 0.5
	)
	var bridge_start := landing_surface + horizontal_direction * landing_extent
	var bridge_end := exit_surface - horizontal_direction * exit_extent
	var bridge_span := bridge_start.distance_to(bridge_end)
	if bridge_span < 0.2:
		return
	# Keep a generous clear width for the player's full capsule, including
	# small steering and floor-snap deviations while crossing the sloped surface.
	# The previous 0.95 m deck left almost no lateral margin around the capsule.
	# Write the complete dimensions back to the instance-local collision resource.
	# The scene resource may otherwise be shared by multiple encounter instances.
	bridge_box.size = Vector3(maxf(bridge_box.size.x, 1.45), bridge_box.size.y, bridge_span + 0.24)
	_counter_route_bridge_shape.shape = bridge_box
	# A small overlap at both ends prevents sub-pixel seams without putting the
	# sloped bridge under the full pad, where its lower top would be hidden.
	var bridge_mesh_instance := _counter_route_bridge.get_node_or_null("MeshInstance3D") as MeshInstance3D
	var bridge_mesh := bridge_mesh_instance.mesh as BoxMesh if is_instance_valid(bridge_mesh_instance) else null
	if bridge_mesh != null:
		bridge_mesh.size.x = bridge_box.size.x
		bridge_mesh.size.z = bridge_box.size.z
	_counter_route_bridge.global_position = bridge_start
	_counter_route_bridge.look_at(bridge_end, Vector3.UP)
	var bridge_normal := _counter_route_bridge.global_transform.basis.y.normalized()
	_counter_route_bridge.global_position = bridge_start.lerp(bridge_end, 0.5) - bridge_normal * bridge_box.size.y * 0.5


func _on_pulse_released(_pulse_token: StringName, expression_id: StringName, _input_sequence: int, _actor_id: String) -> void:
	if state != State.PREPARING or not is_instance_valid(_safe_landing_reference) or not is_instance_valid(_level_flow):
		return
	var misread_counterplay := expression_id == &"laugh" and _misread_pattern_learned
	var present_fact_counterplay := (
		expression_id == &"skeptic"
		and _shared_correction_learned
		and _canopy_pause_learned
		and _is_counterplay_pause_window()
	)
	if not misread_counterplay and not present_fact_counterplay:
		return
	var current_condition := _safe_landing_reference.global_position
	if current_condition.distance_to(_remembered_safe_landing_position) <= condition_change_threshold:
		return
	# The forest village taught the player to check a shared, present fact;
	# the canopy taught them to wait for a meaningful pause. During the mimic's
	# real telegraph, skepticism can now interrupt a stale cue only when both
	# lessons are known and the landing condition has actually changed.
	# The mimic itself still never understands the reason for the interruption.
	_interrupt_stale_copy(current_condition)


func _is_counterplay_pause_window() -> bool:
	if preparation_duration <= 0.0:
		return false
	var pause_start := preparation_duration * COUNTERPLAY_PAUSE_START_RATIO
	var pause_end := preparation_duration * COUNTERPLAY_PAUSE_END_RATIO
	return _state_elapsed >= pause_start and _state_elapsed <= pause_end


func _interrupt_stale_copy(current_condition: Vector3) -> void:
	var stale_target := _pending_target_position
	_condition_mismatch_count += 1
	_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)
	_level_flow.confirm_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	_sync_counter_route_bridge(_level_flow.get_progress_snapshot())
	copy_missed_condition.emit(
		stale_target,
		_remembered_safe_landing_position,
		current_condition
	)
	if is_instance_valid(_telegraph_marker):
		_telegraph_marker.visible = false
	_mimic_body.scale = _mimic_base_scale
	_reset_copy_gesture()
	_state_elapsed = 0.0
	copy_interrupted.emit(stale_target, current_condition)
	_apply_counterplay_aftermath()



## The heart is a registered expression target, but only after a physical landing.
func supports_expression(expression_id: StringName) -> bool:
	return expression_id == &"laugh"


func get_expression_point() -> Vector3:
	if is_instance_valid(_root_heart_core):
		return _root_heart_core.global_position
	return global_position + Vector3.UP


func can_receive_expression(expression_id: StringName) -> bool:
	return (
		expression_id == &"laugh"
		and _root_condition_resolved
		and is_instance_valid(_level_flow)
		and not _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
	)


func is_expression_target_busy() -> bool:
	return not _root_condition_resolved or (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
	)


func receive_expression(_pulse_token: StringName, expression_id: StringName) -> bool:
	if not can_receive_expression(expression_id):
		return false
	if not _level_flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART):
		return false
	_sync_root_heart_exit_path(_level_flow.get_progress_snapshot())
	root_heart_answered.emit()
	return true


func get_state_name() -> String:
	return State.keys()[state].to_lower()


func get_pending_target_position() -> Vector3:
	return _pending_target_position


func get_observed_action_count() -> int:
	return _observed_action_count


func get_condition_mismatch_count() -> int:
	return _condition_mismatch_count


func _restore_mimic_progress() -> void:
	if not is_instance_valid(_level_flow):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	_misread_pattern_learned = snapshot.has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
	_shared_correction_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	_canopy_pause_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	if not is_instance_valid(_safe_landing_reference):
		return
	if _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY):
		_condition_shifted = true
		_safe_landing_reference.global_position = _safe_landing_initial_position + condition_shift_offset
	_sync_counter_route_bridge(_level_flow.get_progress_snapshot())
	if _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING):
		_root_condition_resolved = true
		if is_instance_valid(_root_heart_core):
			_root_heart_core.visible = true
	_sync_root_heart_exit_path(_level_flow.get_progress_snapshot())
	if _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY):
		_apply_counterplay_aftermath()


func _apply_counterplay_aftermath() -> void:
	# The mimic does not understand why its remembered cue failed. It remains
	# committed to the interrupted snapshot and stops replaying it.
	state = State.DISARMED
	_state_time = 0.0
	_state_elapsed = 0.0
	if is_instance_valid(_telegraph_marker):
		_telegraph_marker.visible = false
	if is_instance_valid(_mimic_body):
		_mimic_body.scale = _mimic_base_scale
		if is_instance_valid(_counter_route_bridge):
			_mimic_body.look_at(Vector3(_counter_route_bridge.global_position.x, _mimic_body.global_position.y, _counter_route_bridge.global_position.z), Vector3.UP)
	_reset_copy_gesture()
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _left_arm_base_rotation + Vector3(0.0, 0.0, 0.22)
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _right_arm_base_rotation + Vector3(0.0, 0.0, -0.22)


func _update_preparation_gesture() -> void:
	if preparation_duration <= 0.0:
		return
	var progress := clampf(_state_elapsed / preparation_duration, 0.0, 1.0)
	var reach_progress := clampf(progress / COUNTERPLAY_PAUSE_START_RATIO, 0.0, 1.0)
	var settle_progress := smoothstep(0.0, 1.0, reach_progress)
	var pause_start := COUNTERPLAY_PAUSE_START_RATIO
	var pause_end := COUNTERPLAY_PAUSE_END_RATIO
	var is_hesitating := progress >= pause_start and progress <= pause_end
	# The mimic first reaches toward its remembered destination, then visibly
	# holds both hands still. That held pose is the same real hesitation window
	# in which a player who learned to wait can interrupt the stale cue.
	var left_target := _left_arm_base_rotation + Vector3(-0.42, 0.0, -0.18)
	var right_target := _right_arm_base_rotation + Vector3(0.42, 0.0, 0.18)
	if is_hesitating:
		left_target = _left_arm_base_rotation + Vector3(-0.16, 0.0, -0.38)
		right_target = _right_arm_base_rotation + Vector3(0.16, 0.0, 0.38)
	elif progress > pause_end:
		var commit_progress := smoothstep(pause_end, 1.0, progress)
		left_target = left_target.lerp(_left_arm_base_rotation + Vector3(-0.62, 0.0, -0.12), commit_progress)
		right_target = right_target.lerp(_right_arm_base_rotation + Vector3(0.62, 0.0, 0.12), commit_progress)
	elif progress < pause_start:
		left_target = _left_arm_base_rotation.lerp(left_target, settle_progress)
		right_target = _right_arm_base_rotation.lerp(right_target, settle_progress)
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _left_arm.rotation.lerp(left_target, 1.0 - exp(-14.0 * get_process_delta_time()))
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _right_arm.rotation.lerp(right_target, 1.0 - exp(-14.0 * get_process_delta_time()))


func _update_copy_gesture() -> void:
	var swing := sin(_state_elapsed * 11.0) * 0.48
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _left_arm_base_rotation + Vector3(swing, 0.0, -swing * 0.35)
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _right_arm_base_rotation + Vector3(-swing, 0.0, swing * 0.35)


func _reset_copy_gesture() -> void:
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _left_arm_base_rotation
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _right_arm_base_rotation
