extends CharacterBody3D
class_name LittleTimidCompanion
## First collision-aware graybox behavior authority for Little Timid.
## Waypoints define intent; CharacterBody3D physics decides whether the route is traversable.

signal state_changed(state: int, run_id: StringName)
signal anchor_fact_changed(active: bool, run_id: StringName)

enum SocialState { INACTIVE, TENSE, OPEN, WITHDRAWN, SHARED }

enum State {
	OBSERVING,
	ALERTED,
	SIGNALING,
	APPROACHING_ANCHOR,
	ANCHORING,
	FIXED_ANCHOR_ACTIVE,
	RECOVERING
}

@export var anchor_target_path: NodePath
## Waypoints are authored in the encounter parent's local coordinate space.
@export var approach_waypoints: Array[Vector3] = []
@export_range(0.1, 5.0, 0.1) var approach_speed: float = 1.6
@export_range(0.1, 2.0, 0.05) var anchor_arrival_radius: float = 0.85
@export_range(0.1, 3.0, 0.05) var anchor_settle_duration: float = 0.65
@export_range(0.0, 1.0, 0.01) var waypoint_arrival_radius: float = 0.18

var _state: int = State.OBSERVING
var _social_active: bool = false
var _social_state: int = SocialState.INACTIVE
var _social_move_active: bool = false
var _social_move_target: Vector3 = Vector3.ZERO
var _social_move_speed: float = 0.82
var _social_seen_pulse_tokens: Dictionary = {}
var _run_id: StringName = &""
var _run_active: bool = false
var _player_tether_active: bool = false
var _wind_phase: StringName = &"WEAK"
var _wind_pressure: float = 0.12
var _tether_tension: float = 0.0
var _wind_warning_elapsed: float = -1.0
var _wind_warning_strength: float = 0.0
var _anchor_target: Node3D
var _home_position: Vector3
var _waypoint_index: int = 0
var _settle_elapsed: float = 0.0
var _anchor_fact_active: bool = false
var _anchor_signal_received: bool = false
var _visual_time: float = 0.0
var _visual_root: Node3D
var _visual_root_base := Vector3.ZERO
var _left_arm: Node3D
var _right_arm: Node3D
var _left_arm_base := Vector3.ZERO
var _right_arm_base := Vector3.ZERO
var _anchor_ready_signal_elapsed: float = -1.0
var _anchor_ready_signal_strength: float = 0.0
var _crossing_ack_elapsed: float = -1.0
var _crossing_ack_strength: float = 0.0
var _crossing_ack_target_yaw: float = 0.0
var _crossing_ack_has_target: bool = false
var _observation_ack_elapsed: float = -1.0
var _observation_ack_strength: float = 0.0
var _observation_ack_target_yaw: float = 0.0
var _observation_ack_has_target: bool = false
var _observation_route_acknowledged: bool = false
var _observation_clue_elapsed: float = -1.0
var _observation_clue_strength: float = 0.0
var _observation_clue_target_yaw: float = 0.0
var _observation_clue_has_target: bool = false
var _observation_stand_acknowledged: bool = false


func _process(delta: float) -> void:
	advance_behavior(delta)
	_update_visual_pose(delta)


func _physics_process(delta: float) -> void:
	var social_motion_allowed := _social_active and _social_move_active and (not _run_active or _state == State.OBSERVING)
	if _run_active and _state == State.APPROACHING_ANCHOR:
		_update_approach_velocity()
	elif social_motion_allowed:
		var social_offset := _social_move_target - global_position
		social_offset.y = 0.0
		if social_offset.length() <= 0.16:
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			var social_direction := social_offset.normalized()
			velocity.x = social_direction.x * _social_move_speed
			velocity.z = social_direction.z * _social_move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, approach_speed * 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, approach_speed * 4.0 * delta)

	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()

	if _run_active and _state == State.APPROACHING_ANCHOR:
		_check_approach_arrival()
	elif social_motion_allowed:
		var remaining := _social_move_target - global_position
		remaining.y = 0.0
		if remaining.length() <= 0.18 and is_on_floor():
			_social_move_active = false
			velocity.x = 0.0
			velocity.z = 0.0


func _ready() -> void:
	_home_position = global_position
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50.0)
	_resolve_anchor()
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if is_instance_valid(_visual_root):
		_visual_root_base = _visual_root.rotation
	_left_arm = get_node_or_null("VisualRoot/LeftArm") as Node3D
	_right_arm = get_node_or_null("VisualRoot/RightArm") as Node3D
	if is_instance_valid(_left_arm):
		_left_arm_base = _left_arm.rotation
	if is_instance_valid(_right_arm):
		_right_arm_base = _right_arm.rotation


func _exit_tree() -> void:
	_clear_anchor_fact()
	_crossing_ack_elapsed = -1.0
	_crossing_ack_strength = 0.0
	_crossing_ack_has_target = false
	_observation_ack_elapsed = -1.0
	_observation_ack_strength = 0.0
	_observation_ack_has_target = false
	_observation_route_acknowledged = false
	_observation_clue_elapsed = -1.0
	_observation_clue_strength = 0.0
	_observation_clue_has_target = false
	_observation_stand_acknowledged = false
	_run_active = false
	_run_id = &""


func begin_run(run_id: StringName) -> bool:
	if run_id.is_empty():
		return false
	if _run_active and _run_id == run_id:
		return true
	end_run()
	_resolve_anchor()
	_run_id = run_id
	_run_active = true
	_player_tether_active = false
	_wind_phase = &"WEAK"
	_wind_pressure = 0.12
	_tether_tension = 0.0
	_wind_warning_elapsed = -1.0
	_wind_warning_strength = 0.0
	_crossing_ack_elapsed = -1.0
	_crossing_ack_strength = 0.0
	_crossing_ack_has_target = false
	_observation_ack_elapsed = -1.0
	_observation_ack_strength = 0.0
	_observation_ack_has_target = false
	_observation_route_acknowledged = false
	_observation_clue_elapsed = -1.0
	_observation_clue_strength = 0.0
	_observation_clue_has_target = false
	_observation_stand_acknowledged = false
	_waypoint_index = 0
	_settle_elapsed = 0.0
	_anchor_fact_active = false
	_anchor_signal_received = false
	velocity = Vector3.ZERO
	global_position = _home_position
	_set_state(State.OBSERVING)
	return true


func end_run(run_id: StringName = &"") -> void:
	if not _run_active:
		return
	if not run_id.is_empty() and run_id != _run_id:
		return
	_clear_anchor_fact()
	_crossing_ack_elapsed = -1.0
	_crossing_ack_strength = 0.0
	_crossing_ack_has_target = false
	_observation_ack_elapsed = -1.0
	_observation_ack_strength = 0.0
	_observation_ack_has_target = false
	_observation_route_acknowledged = false
	_observation_clue_elapsed = -1.0
	_observation_clue_strength = 0.0
	_observation_clue_has_target = false
	_observation_stand_acknowledged = false
	_run_active = false
	_run_id = &""
	_player_tether_active = false
	_tether_tension = 0.0
	_wind_warning_elapsed = -1.0
	_wind_warning_strength = 0.0
	_waypoint_index = 0
	_settle_elapsed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	_set_state(State.OBSERVING)


func acknowledge_player_crossing(run_id: StringName, player_position: Vector3) -> bool:
	if not _accept_run(run_id) or not _anchor_fact_active:
		return false
	if not is_finite(player_position.x) or not is_finite(player_position.y) or not is_finite(player_position.z):
		return false
	if _crossing_ack_elapsed >= 0.0:
		return true
	var player_direction := to_local(player_position)
	player_direction.y = 0.0
	if player_direction.length_squared() > 0.0001:
		_crossing_ack_target_yaw = atan2(player_direction.x, player_direction.z)
		_crossing_ack_has_target = true
	else:
		_crossing_ack_has_target = false
	_crossing_ack_elapsed = 0.0
	_crossing_ack_strength = 0.0
	return true


func acknowledge_observation_route(run_id: StringName, player_position: Vector3) -> bool:
	if not _accept_run(run_id) or _observation_route_acknowledged:
		return false
	if not is_finite(player_position.x) or not is_finite(player_position.y) or not is_finite(player_position.z):
		return false
	var player_direction := to_local(player_position)
	player_direction.y = 0.0
	if player_direction.length_squared() > 0.0001:
		_observation_ack_target_yaw = atan2(player_direction.x, player_direction.z)
		_observation_ack_has_target = true
	else:
		_observation_ack_has_target = false
	_observation_ack_elapsed = 0.0
	_observation_ack_strength = 0.0
	_observation_route_acknowledged = true
	return true


func acknowledge_observation_stand(run_id: StringName, player_position: Vector3, clue_position: Vector3) -> bool:
	if not _accept_run(run_id) or _observation_stand_acknowledged:
		return false
	for value in [player_position.x, player_position.y, player_position.z, clue_position.x, clue_position.y, clue_position.z]:
		if not is_finite(value):
			return false
	var clue_direction := to_local(clue_position)
	clue_direction.y = 0.0
	if clue_direction.length_squared() <= 0.0001:
		return false
	_observation_clue_target_yaw = atan2(clue_direction.x, clue_direction.z)
	_observation_clue_has_target = true
	_observation_clue_elapsed = 0.0
	_observation_clue_strength = 0.0
	_observation_stand_acknowledged = true
	return true


func set_player_tether_active(active: bool, run_id: StringName) -> bool:
	if not _accept_run(run_id):
		return false
	_player_tether_active = active
	if active:
		_anchor_signal_received = true
	if not active:
		_tether_tension = 0.0
	if _state == State.FIXED_ANCHOR_ACTIVE:
		return true
	if not active:
		if _state in [State.APPROACHING_ANCHOR, State.ANCHORING, State.SIGNALING]:
			_settle_elapsed = 0.0
			_set_state(State.RECOVERING)
		return true
	if _state == State.OBSERVING:
		_set_state(State.ALERTED)
	return true


func set_tether_tension(normalized_tension: float, run_id: StringName) -> bool:
	if not _accept_run(run_id) or not is_finite(normalized_tension):
		return false
	_tether_tension = clampf(normalized_tension, 0.0, 1.0) if _player_tether_active else 0.0
	return true


func get_tether_tension() -> float:
	return _tether_tension


func set_wind_state(phase_id: StringName, pressure: float, run_id: StringName) -> bool:
	if not _accept_run(run_id):
		return false
	if phase_id not in [&"WEAK", &"BUILDING", &"GUST", &"EASING"]:
		return false
	if not is_finite(pressure):
		return false
	var next_pressure := clampf(pressure, 0.0, 1.0)
	if _wind_pressure < 0.35 and next_pressure >= 0.35:
		_wind_warning_elapsed = 0.0
		_wind_warning_strength = 0.0
	_wind_phase = phase_id
	_wind_pressure = next_pressure
	return true


func advance_behavior(delta: float) -> void:
	if not _run_active or not is_finite(delta) or delta <= 0.0:
		return
	if _state == State.RECOVERING:
		_set_state(State.OBSERVING)
		return
	if _state == State.FIXED_ANCHOR_ACTIVE:
		return
	if not _player_tether_active:
		return
	match _state:
		State.OBSERVING:
			_set_state(State.ALERTED)
		State.ALERTED:
			_anchor_signal_received = true
			_set_state(State.SIGNALING)
		State.SIGNALING:
			_set_state(State.APPROACHING_ANCHOR)
		State.APPROACHING_ANCHOR:
			pass # Movement and arrival are exclusively physics-driven.
		State.ANCHORING:
			var settle_speed_factor := lerpf(1.0, 0.58, clampf(_wind_pressure, 0.0, 1.0))
			_settle_elapsed += delta * settle_speed_factor
			if _settle_elapsed >= anchor_settle_duration:
				if _is_at_anchor() and _player_tether_active:
					_anchor_fact_active = true
					_set_state(State.FIXED_ANCHOR_ACTIVE)
					anchor_fact_changed.emit(true, _run_id)
				else:
					_settle_elapsed = 0.0
					_set_state(State.ALERTED)



func _update_visual_pose(delta: float) -> void:
	_visual_time += delta
	if _wind_warning_elapsed >= 0.0:
		_wind_warning_elapsed += delta
		if _wind_warning_elapsed <= 0.85:
			_wind_warning_strength = sin(PI * _wind_warning_elapsed / 0.85)
		else:
			_wind_warning_elapsed = -1.0
			_wind_warning_strength = 0.0
	if _crossing_ack_elapsed >= 0.0:
		_crossing_ack_elapsed += delta
		if _crossing_ack_elapsed <= 1.35:
			_crossing_ack_strength = sin(PI * _crossing_ack_elapsed / 1.35)
		else:
			_crossing_ack_elapsed = -1.0
			_crossing_ack_strength = 0.0
			_crossing_ack_has_target = false
	if _observation_clue_elapsed >= 0.0:
		_observation_clue_elapsed += delta
		if _observation_clue_elapsed <= 1.9:
			_observation_clue_strength = sin(PI * _observation_clue_elapsed / 1.9)
		else:
			_observation_clue_elapsed = -1.0
			_observation_clue_strength = 0.0
			_observation_clue_has_target = false
	if _observation_ack_elapsed >= 0.0:
		_observation_ack_elapsed += delta
		if _observation_ack_elapsed <= 1.6:
			_observation_ack_strength = sin(PI * _observation_ack_elapsed / 1.6)
		else:
			_observation_ack_elapsed = -1.0
			_observation_ack_strength = 0.0
			_observation_ack_has_target = false
	if _state == State.FIXED_ANCHOR_ACTIVE and _anchor_ready_signal_elapsed >= 0.0:
		_anchor_ready_signal_elapsed += delta
		if _anchor_ready_signal_elapsed <= 1.0:
			_anchor_ready_signal_strength = maxf(0.0, sin(_anchor_ready_signal_elapsed * TAU * 2.0))
		else:
			_anchor_ready_signal_elapsed = -1.0
			_anchor_ready_signal_strength = 0.0
	var left_target := _left_arm_base
	var right_target := _right_arm_base
	var wind_brace_strength := clampf((_wind_pressure - 0.25) / 0.75, 0.0, 1.0)
	var tension_brace_strength := _tether_tension * 0.7 if _player_tether_active else 0.0
	var brace_strength := maxf(wind_brace_strength, tension_brace_strength)
	var body_target := _visual_root_base
	body_target.z += _crossing_ack_strength * 0.055
	if _crossing_ack_has_target:
		body_target.y = lerp_angle(_visual_root_base.y, _crossing_ack_target_yaw, _crossing_ack_strength)
	if _observation_ack_has_target and _crossing_ack_elapsed < 0.0:
		body_target.y = lerp_angle(body_target.y, _observation_ack_target_yaw, _observation_ack_strength)
	if _observation_clue_has_target and _crossing_ack_elapsed < 0.0:
		body_target.y = lerp_angle(body_target.y, _observation_clue_target_yaw, _observation_clue_strength)
	# A gust is not just a generic danger animation: Little Timid turns toward
	# the actual far anchor so the player can connect the warning to the bridge
	# hardware. This is presentation only; route proof and wind physics stay owned
	# by their existing authorities.
	if _wind_warning_strength > 0.05 and is_instance_valid(_anchor_target):
		var anchor_direction := to_local(_anchor_target.global_position)
		anchor_direction.y = 0.0
		if anchor_direction.length_squared() > 0.0001 and _crossing_ack_elapsed < 0.0 and _observation_ack_elapsed < 0.0 and _observation_clue_elapsed < 0.0:
			var anchor_yaw := atan2(anchor_direction.x, anchor_direction.z)
			body_target.y = lerp_angle(body_target.y, anchor_yaw, _wind_warning_strength)
	if _state in [State.APPROACHING_ANCHOR, State.ANCHORING, State.FIXED_ANCHOR_ACTIVE]:
		body_target.x -= brace_strength * 0.12
	match _state:
		State.OBSERVING, State.RECOVERING:
			left_target.z -= 0.12 + sin(_visual_time * 1.7) * 0.035
			right_target.z += 0.12 + sin(_visual_time * 1.7 + 0.4) * 0.035
		State.ALERTED:
			left_target.z -= 0.32
			right_target.z += 0.32
		State.SIGNALING:
			left_target.z -= 0.82
			right_target.z += 0.82
			left_target.x = -0.16
			right_target.x = -0.16
		State.APPROACHING_ANCHOR:
			var stride := sin(_visual_time * 9.0) * 0.34
			left_target.x += stride
			right_target.x -= stride
			left_target.z -= 0.12
			right_target.z += 0.12
		State.ANCHORING, State.FIXED_ANCHOR_ACTIVE:
			left_target.z -= 0.66 + brace_strength * 0.16
			right_target.z += 0.66 + brace_strength * 0.16
			left_target.z += _crossing_ack_strength * 0.10
			right_target.z -= _crossing_ack_strength * 0.10
			left_target.x = -0.12 - _anchor_ready_signal_strength * 0.32
			right_target.x = -0.12 - _anchor_ready_signal_strength * 0.32
			right_target.z += sin(_visual_time * 13.0) * 0.20 * _crossing_ack_strength
	if _observation_ack_elapsed >= 0.0:
		left_target.z -= _observation_ack_strength * 0.34
		left_target.x -= _observation_ack_strength * 0.16
	if _observation_clue_elapsed >= 0.0:
		left_target.z += _observation_clue_strength * 0.24
		right_target.z -= _observation_clue_strength * 0.52
		right_target.x -= _observation_clue_strength * 0.34
		right_target.z += _observation_ack_strength * 0.12
	left_target.x -= _wind_warning_strength * 0.22
	right_target.x -= _wind_warning_strength * 0.22
	body_target.z += _wind_warning_strength * 0.035
	if _social_active:
		match _social_state:
			SocialState.TENSE:
				body_target.x = _visual_root_base.x + 0.10
				left_target.z = -0.28
				right_target.z = 0.28
				left_target.x = -0.10
				right_target.x = -0.10
			SocialState.OPEN:
				body_target.x = _visual_root_base.x - 0.025
				left_target.z = -0.48
				right_target.z = 0.48
				left_target.x = -0.18
				right_target.x = -0.18
			SocialState.WITHDRAWN:
				body_target.x = _visual_root_base.x + 0.22
				left_target.z = -0.06
				right_target.z = 0.06
				left_target.x = 0.22
				right_target.x = 0.22
			SocialState.SHARED:
				body_target.x = _visual_root_base.x - 0.08
				left_target.z = -0.58
				right_target.z = 0.58
				left_target.x = -0.22
				right_target.x = -0.22
	if is_instance_valid(_visual_root):
		_visual_root.rotation = _visual_root.rotation.lerp(body_target, clampf(delta * 5.0, 0.0, 1.0))
	if is_instance_valid(_left_arm):
		_left_arm.rotation = _left_arm.rotation.lerp(left_target, clampf(delta * 8.0, 0.0, 1.0))
	if is_instance_valid(_right_arm):
		_right_arm.rotation = _right_arm.rotation.lerp(right_target, clampf(delta * 8.0, 0.0, 1.0))


func begin_social_encounter() -> bool:
	if _social_active:
		return true
	_social_active = true
	_social_state = SocialState.TENSE
	_social_move_active = false
	_social_seen_pulse_tokens.clear()
	return true


func set_social_open() -> bool:
	if not _social_active or _social_state != SocialState.TENSE:
		return false
	_social_state = SocialState.OPEN
	return true


func supports_expression(expression_id: StringName) -> bool:
	return _social_active and expression_id == ExpressionIds.LAUGH and (not _run_active or _state == State.OBSERVING)


func can_receive_expression(expression_id: StringName) -> bool:
	return supports_expression(expression_id) and _social_state in [SocialState.TENSE, SocialState.OPEN]


func receive_expression(pulse_token: StringName, expression_id: StringName) -> bool:
	if pulse_token.is_empty() or _social_seen_pulse_tokens.has(pulse_token) or not can_receive_expression(expression_id):
		return false
	_social_seen_pulse_tokens[pulse_token] = true
	if _social_state == SocialState.TENSE:
		_social_state = SocialState.WITHDRAWN
	elif _social_state == SocialState.OPEN:
		_social_state = SocialState.SHARED
	else:
		return false
	return true


func get_expression_point() -> Vector3:
	return global_position + Vector3.UP * 1.05


func get_social_state() -> int:
	return _social_state


func get_social_state_name() -> StringName:
	match _social_state:
		SocialState.TENSE:
			return &"tense"
		SocialState.OPEN:
			return &"open"
		SocialState.WITHDRAWN:
			return &"withdrawn"
		SocialState.SHARED:
			return &"shared"
	return &"inactive"


func move_socially_away_from(source_position: Vector3) -> bool:
	if not _social_active or _social_state != SocialState.WITHDRAWN:
		return false
	var direction := global_position - source_position
	direction.y = 0.0
	if direction.length_squared() <= 0.0001:
		direction = global_transform.basis.x
		direction.y = 0.0
	if direction.length_squared() <= 0.0001:
		direction = Vector3.RIGHT
	_social_move_target = global_position + direction.normalized() * 1.05
	_social_move_speed = 1.0
	_social_move_active = true
	return true


func move_socially_to(target_position: Vector3) -> bool:
	if not _social_active or _social_state != SocialState.SHARED:
		return false
	var target := target_position
	target.y = global_position.y
	_social_move_target = target
	_social_move_speed = 0.78
	_social_move_active = global_position.distance_to(target) > 0.18
	return true


func is_social_movement_complete() -> bool:
	return not _social_move_active


func finish_social_shared_action() -> void:
	_social_move_active = false
	velocity.x = 0.0
	velocity.z = 0.0


func get_state() -> int:
	return _state


func get_run_id() -> StringName:
	return _run_id


func is_anchor_fact_active() -> bool:
	return _anchor_fact_active and _run_active


## True once this run has entered the companion's explicit signaling phase.
## This remains true if the later anchor fact becomes active; it is reset at run boundaries.
func has_received_anchor_signal() -> bool:
	return _anchor_signal_received and _run_active


func is_anchor_fact_received() -> bool:
	return has_received_anchor_signal()


func get_waypoint_index() -> int:
	return _waypoint_index


func get_anchor_ready_signal_strength() -> float:
	return _anchor_ready_signal_strength


func get_crossing_ack_strength() -> float:
	return _crossing_ack_strength


func get_observation_ack_strength() -> float:
	return _observation_ack_strength


func get_observation_clue_strength() -> float:
	return _observation_clue_strength


func get_wind_warning_strength() -> float:
	return _wind_warning_strength


func _update_approach_velocity() -> void:
	if not is_instance_valid(_anchor_target):
		velocity.x = 0.0
		velocity.z = 0.0
		_set_state(State.RECOVERING)
		return
	var target_position := _get_current_waypoint()
	var offset := target_position - global_position
	offset.y = 0.0
	if offset.length() <= waypoint_arrival_radius and is_on_floor():
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var direction := offset.normalized()
	# Wind changes how confidently Little Timid moves; it no longer locks the
	# companion out of the encounter until a timer happens to reach a calm phase.
	var wind_speed_factor := lerpf(1.0, 0.58, clampf(_wind_pressure, 0.0, 1.0))
	var effective_speed := approach_speed * wind_speed_factor
	velocity.x = direction.x * effective_speed
	velocity.z = direction.z * effective_speed


func _check_approach_arrival() -> void:
	if not is_on_floor():
		return
	if _waypoint_index < approach_waypoints.size():
		var waypoint := _get_current_waypoint()
		var offset := waypoint - global_position
		offset.y = 0.0
		if offset.length() <= waypoint_arrival_radius:
			_waypoint_index += 1
		return
	if _is_at_anchor():
		velocity.x = 0.0
		velocity.z = 0.0
		_settle_elapsed = 0.0
		_set_state(State.ANCHORING)


func _get_current_waypoint() -> Vector3:
	if _waypoint_index < approach_waypoints.size():
		var authored_waypoint := approach_waypoints[_waypoint_index]
		if is_instance_valid(get_parent()):
			return get_parent().to_global(authored_waypoint)
		return authored_waypoint
	return _anchor_target.global_position


func _is_at_anchor() -> bool:
	if not is_instance_valid(_anchor_target) or not is_on_floor():
		return false
	var here := Vector2(global_position.x, global_position.z)
	var there := Vector2(_anchor_target.global_position.x, _anchor_target.global_position.z)
	return here.distance_to(there) <= anchor_arrival_radius


func _resolve_anchor() -> void:
	_anchor_target = get_node_or_null(anchor_target_path) as Node3D


func _accept_run(run_id: StringName) -> bool:
	return _run_active and not run_id.is_empty() and run_id == _run_id


func _clear_anchor_fact() -> void:
	if _anchor_fact_active:
		_anchor_fact_active = false
		anchor_fact_changed.emit(false, _run_id)


func _set_state(next_state: int) -> void:
	if _state == next_state:
		return
	_state = next_state
	if _state == State.FIXED_ANCHOR_ACTIVE:
		_anchor_ready_signal_elapsed = 0.0
		_anchor_ready_signal_strength = 0.0
	elif _state != State.FIXED_ANCHOR_ACTIVE:
		_anchor_ready_signal_elapsed = -1.0
		_anchor_ready_signal_strength = 0.0
	state_changed.emit(_state, _run_id)
