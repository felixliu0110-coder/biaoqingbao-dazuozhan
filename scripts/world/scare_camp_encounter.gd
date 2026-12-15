extends Node3D
class_name ScareCampEncounter
## The scare troupe mistakes the player's laughter for applause.
## Each accepted laugh makes the next performer bow; three bows lift the curtain.

signal applause_misread(laugh_count: int)
signal performer_bowed(performer_index: int)
signal curtain_opened
signal troupe_hesitated
signal applause_misread_corrected

@export var player_path: NodePath = NodePath("../../../Player")
@export var expression_system_path: NodePath = NodePath("../../../ExpressionSystem")
@export var level_flow_path: NodePath = NodePath("../../../LevelFlow")
@export_range(2.0, 20.0, 0.5) var activation_radius: float = 8.0
@export_range(0.2, 1.5, 0.05) var bow_duration: float = 0.65
@export_range(0.5, 2.0, 0.1) var curtain_duration: float = 1.0

var _player: Node3D
var _expression_system: ExpressionSystem
var _level_flow: LevelFlow
var _performers: Array[Node3D] = []
var _body_pivots: Array[Node3D] = []
var _left_arms: Array[Node3D] = []
var _right_arms: Array[Node3D] = []
var _curtain_pivot: Node3D
var _curtain_collision: CollisionShape3D
var _curtain_closed_position := Vector3.ZERO
var _laugh_count := 0
var _bows_started := 0
var _bow_queue := 0
var _active_performer := -1
var _bow_elapsed := 0.0
var _curtain_elapsed := 0.0
var _curtain_opening := false
var _curtain_is_open := false
var _pause_elapsed := 0.0
var _hesitation_elapsed := 0.0
var _hesitation_active := false
var _hesitation_seen_since_laugh := false
var _hesitation_performer := 1
var _hesitation_base_yaw := 0.0
var _shared_response_learned := false
var _misread_pattern_connected := false
var _canopy_pause_learned := false
var _pause_misread_corrected := false
var _pause_correction_elapsed := 0.0
var _reciprocal_confirmation_waiting := false
var _reciprocal_confirmation_elapsed := 0.0
var _reciprocal_confirmation_complete := false
var _final_confirmation_waiting := false
var _final_confirmation_elapsed := 0.0
var _final_confirmation_complete := false


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_curtain_pivot = get_node_or_null("ExitCurtain/CurtainPivot") as Node3D
	_curtain_collision = get_node_or_null("ExitCurtain/CurtainPivot/GateBody/CollisionShape3D") as CollisionShape3D
	if is_instance_valid(_curtain_pivot):
		_curtain_closed_position = _curtain_pivot.position
	if is_instance_valid(_level_flow):
		if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
		if not _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.connect(_on_progress_restored)
		call_deferred("_restore_shared_response_memory")
	for performer_name in [&"ScareLeader", &"MimicOne", &"MimicTwo"]:
		var performer := get_node_or_null(NodePath("Performers/%s" % performer_name)) as Node3D
		if not is_instance_valid(performer):
			push_warning("ScareCampEncounter: missing performer %s." % performer_name)
			continue
		_performers.append(performer)
		_body_pivots.append(performer.get_node("BodyPivot") as Node3D)
		_left_arms.append(performer.get_node("BodyPivot/LeftArm") as Node3D)
		_right_arms.append(performer.get_node("BodyPivot/RightArm") as Node3D)
	if _performers.size() > _hesitation_performer:
		_hesitation_base_yaw = _performers[_hesitation_performer].rotation.y
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("ScareCampEncounter: ExpressionSystem is not bound.")


func _restore_shared_response_memory() -> void:
	if not is_instance_valid(_level_flow):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	_apply_progress_snapshot(snapshot)


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_apply_progress_snapshot(snapshot)


func _apply_progress_snapshot(snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(snapshot):
		return
	_shared_response_learned = (
		snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)
		or snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	)
	_misread_pattern_connected = snapshot.has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
	_canopy_pause_learned = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	_try_open_pattern_exit()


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


func _process(delta: float) -> void:
	_update_audience_pause(delta)
	_update_reciprocal_confirmation(delta)
	_update_final_confirmation(delta)
	_update_pause_correction(delta)
	if _active_performer >= 0:
		_bow_elapsed += delta
		var progress := clampf(_bow_elapsed / maxf(bow_duration, 0.01), 0.0, 1.0)
		var eased := progress * progress * (3.0 - 2.0 * progress)
		var body := _body_pivots[_active_performer]
		var left_arm := _left_arms[_active_performer]
		var right_arm := _right_arms[_active_performer]
		# Three deliberately different stage styles: polished, hesitant, exaggerated.
		var body_target := 0.62
		var left_arm_target := -0.18
		var right_arm_target := 0.18
		match _active_performer:
			1:
				body_target = 0.38
				left_arm_target = -0.52
				right_arm_target = 0.34
			2:
				body_target = 0.78
				left_arm_target = -1.18
				right_arm_target = 1.18
		body.rotation.x = lerpf(-0.12, body_target, eased)
		left_arm.rotation.z = lerpf(-0.92, left_arm_target, eased)
		right_arm.rotation.z = lerpf(0.92, right_arm_target, eased)
		if progress >= 1.0:
			if _active_performer == 0 and is_instance_valid(_level_flow):
				_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
			performer_bowed.emit(_active_performer)
			_active_performer = -1
			_start_next_bow()
			if _bows_started >= _performers.size() and _bow_queue <= 0:
				_begin_curtain_opening()
			else:
				_try_open_pattern_exit()
	if _curtain_opening:
		_curtain_elapsed += delta
		var progress := clampf(_curtain_elapsed / maxf(curtain_duration, 0.01), 0.0, 1.0)
		var eased := 0.5 - 0.5 * cos(progress * PI)
		if is_instance_valid(_curtain_pivot):
			# The curtain is a vertical panel: lift its top-hinged pivot upward
			# instead of swinging it sideways around the X axis.
			_curtain_pivot.position = _curtain_closed_position + Vector3.UP * 2.6 * eased
		if progress >= 0.82 and is_instance_valid(_curtain_collision):
			_curtain_collision.set_deferred("disabled", true)
		if progress >= 1.0:
			_curtain_opening = false
			_curtain_is_open = true
			curtain_opened.emit()


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int,
	_actor_id: String
) -> void:
	if pulse_token.is_empty():
		return
	if not is_instance_valid(_player):
		return
	if global_position.distance_to(_player.global_position) > activation_radius:
		return
	# After learning the canopy's pause signal, the player can challenge the
	# troupe's assumption during its genuine hesitation window. A skeptic pulse
	# outside that window is deliberately ignored.
	if (
		expression_id == &"skeptic"
		and _canopy_pause_learned
		and _hesitation_active
		and _bows_started == 1
		and _active_performer < 0
		and _bow_queue == 0
		and not _pause_misread_corrected
	):
		_pause_misread_corrected = true
		_pause_correction_elapsed = 0.0
		_hesitation_active = false
		_hesitation_elapsed = 0.0
		applause_misread_corrected.emit()
		return
	if expression_id != &"laugh":
		return
	if _pause_misread_corrected or _laugh_count >= _performers.size():
		return
	_laugh_count += 1
	_bow_queue += 1
	_pause_elapsed = 0.0
	_hesitation_active = false
	_hesitation_seen_since_laugh = false
	_hesitation_elapsed = 0.0
	applause_misread.emit(_laugh_count)
	_start_next_bow()


func _update_audience_pause(delta: float) -> void:
	if (
		_laugh_count <= 0
		or _bows_started >= _performers.size()
		or _active_performer >= 0
		or _bow_queue > 0
		or _curtain_opening
		or _curtain_is_open
		or _performers.size() <= _hesitation_performer
	):
		_pause_elapsed = 0.0
		return
	var follower := _performers[_hesitation_performer]
	if not _hesitation_active:
		if _hesitation_seen_since_laugh:
			follower.rotation.y = lerp_angle(
				follower.rotation.y,
				_hesitation_base_yaw,
				1.0 - exp(-delta * 5.0)
			)
			return
		_pause_elapsed += delta
		if _pause_elapsed < 1.4:
			return
		_hesitation_active = true
		_hesitation_seen_since_laugh = true
		_hesitation_elapsed = 0.0
		troupe_hesitated.emit()
	_hesitation_elapsed += delta
	var leader := _performers[0]
	var direction := leader.global_position - follower.global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		var leader_yaw := atan2(-direction.x, -direction.z)
		var glance := sin(minf(_hesitation_elapsed / 0.7, 1.0) * PI * 0.5)
		var target_yaw := lerp_angle(_hesitation_base_yaw, leader_yaw, glance * 0.72)
		follower.rotation.y = lerp_angle(follower.rotation.y, target_yaw, 1.0 - exp(-delta * 7.0))
	if _hesitation_elapsed > 2.2:
		_hesitation_active = false
		_pause_elapsed = 0.0


func _update_pause_correction(delta: float) -> void:
	if not _pause_misread_corrected or _performers.size() < 2:
		return
	_pause_correction_elapsed += delta
	# The leader physically comes out of the bow while the follower stops
	# treating the leader's pose as proof of applause and faces the player.
	var leader_body := _body_pivots[0]
	leader_body.rotation.x = lerpf(leader_body.rotation.x, -0.12, 1.0 - exp(-delta * 5.5))
	_left_arms[0].rotation.z = lerpf(_left_arms[0].rotation.z, -0.92, 1.0 - exp(-delta * 5.5))
	_right_arms[0].rotation.z = lerpf(_right_arms[0].rotation.z, 0.92, 1.0 - exp(-delta * 5.5))
	var follower := _performers[1]
	var to_player := _player.global_position - follower.global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.001:
		var player_yaw := atan2(-to_player.x, -to_player.z)
		follower.rotation.y = lerp_angle(follower.rotation.y, player_yaw, 1.0 - exp(-delta * 5.0))
	_left_arms[1].rotation.z = lerpf(_left_arms[1].rotation.z, -0.24, 1.0 - exp(-delta * 4.0))
	_right_arms[1].rotation.z = lerpf(_right_arms[1].rotation.z, 0.24, 1.0 - exp(-delta * 4.0))
	if _pause_correction_elapsed >= 0.72:
		_begin_curtain_opening()


func _start_next_bow() -> void:
	if _active_performer >= 0 or _bow_queue <= 0 or _bows_started >= _performers.size():
		return
	if _shared_response_learned and _bows_started == 1 and not _reciprocal_confirmation_complete:
		_reciprocal_confirmation_waiting = true
		_reciprocal_confirmation_elapsed = 0.0
		return
	if _shared_response_learned and _bows_started == 2 and not _final_confirmation_complete:
		_final_confirmation_waiting = true
		_final_confirmation_elapsed = 0.0
		return
	_bow_queue -= 1
	_active_performer = _bows_started
	_bows_started += 1
	_bow_elapsed = 0.0


func _update_reciprocal_confirmation(delta: float) -> void:
	if not _reciprocal_confirmation_waiting:
		return
	_reciprocal_confirmation_elapsed += delta
	if _performers.size() > 1:
		var follower := _performers[1]
		var leader := _performers[0]
		var direction := leader.global_position - follower.global_position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			var target_yaw := atan2(-direction.x, -direction.z)
			follower.rotation.y = lerp_angle(follower.rotation.y, target_yaw, 1.0 - exp(-delta * 5.0))
		# The leader reads the glance as a question, not as an order to repeat.
		# A small, separate nod answers it; the follower then performs its own bow.
		var leader_body := _body_pivots[0]
		var nod_progress := clampf(_reciprocal_confirmation_elapsed / 0.85, 0.0, 1.0)
		var nod := sin(nod_progress * PI) * 0.14
		leader_body.rotation.z = lerpf(leader_body.rotation.z, nod, 1.0 - exp(-delta * 9.0))
	if _reciprocal_confirmation_elapsed >= 0.85:
		_reciprocal_confirmation_waiting = false
		_reciprocal_confirmation_complete = true
		_body_pivots[0].rotation.z = 0.0
		_start_next_bow()



func _update_final_confirmation(delta: float) -> void:
	if not _final_confirmation_waiting:
		return
	_final_confirmation_elapsed += delta
	if _performers.size() > 2:
		var final_follower := _performers[2]
		var previous_follower := _performers[1]
		var direction := previous_follower.global_position - final_follower.global_position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			var target_yaw := atan2(-direction.x, -direction.z)
			final_follower.rotation.y = lerp_angle(final_follower.rotation.y, target_yaw, 1.0 - exp(-delta * 5.0))
		# The cautious performer answers with a small shoulder dip. The last
		# performer waits for that answer before choosing its own exaggerated bow.
		var previous_body := _body_pivots[1]
		var progress := clampf(_final_confirmation_elapsed / 0.72, 0.0, 1.0)
		var acknowledgement := sin(progress * PI) * 0.11
		previous_body.rotation.z = lerpf(
			previous_body.rotation.z,
			-acknowledgement,
			1.0 - exp(-delta * 8.0)
		)
	if _final_confirmation_elapsed >= 0.72:
		_final_confirmation_waiting = false
		_final_confirmation_complete = true
		_body_pivots[1].rotation.z = 0.0
		_start_next_bow()


func _on_milestone_confirmed(milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
	if (
		milestone_id == LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO
		or milestone_id == LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION
	):
		_shared_response_learned = true
	elif milestone_id == LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN:
		_misread_pattern_connected = true
		_try_open_pattern_exit()


func _try_open_pattern_exit() -> void:
	if (
		_misread_pattern_connected
		and _bows_started >= 1
		and _active_performer < 0
		and _bow_queue <= 0
	):
		# One completed, witnessed misread is enough once the player has
		# connected it to the forest's stale echo. No location-only shortcut.
		_begin_curtain_opening()


func _begin_curtain_opening() -> void:
	if _curtain_opening or _curtain_is_open:
		return
	_curtain_opening = true
	_curtain_elapsed = 0.0


func has_misread_laughter() -> bool:
	return _laugh_count > 0


func get_applause_count() -> int:
	return _laugh_count


func get_bowed_performer_count() -> int:
	return _bows_started - _bow_queue - int(_active_performer >= 0)


func is_curtain_open() -> bool:
	return _curtain_is_open or _curtain_opening


func is_curtain_fully_open() -> bool:
	return _curtain_is_open
