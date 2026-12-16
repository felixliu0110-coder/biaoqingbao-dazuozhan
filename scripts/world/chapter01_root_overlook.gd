extends Node3D
class_name Chapter01RootOverlook
## Optional post-heart branch. Its platforms are real collision surfaces and
## remain absent until the root-heart answer is durably confirmed.

@export var level_flow_path: NodePath
@export var branch_path: NodePath
@export var player_path: NodePath
@export var motor_path: NodePath
@export var expression_system_path: NodePath

var _level_flow: LevelFlow
var _branch: Node3D
var _player: CharacterBody3D
var _motor: CharacterMotor
var _expression_system: ExpressionSystem
var _canopy_echo_timer: Timer
var _canopy_signal_left: Node3D
var _canopy_signal_right: Node3D
var _canopy_signal_elapsed := 0.0
var _canopy_pause_observation_hold := 0.0

const CANOPY_SIGNAL_CYCLE := 3.6
const CANOPY_SIGNAL_PAUSE_START := 2.25
const CANOPY_SIGNAL_OBSERVATION_TIME := 0.85
const CANOPY_SIGNAL_STILL_SPEED := 0.18


func _ready() -> void:
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_branch = get_node_or_null(branch_path) as Node3D
	_player = get_node_or_null(player_path) as CharacterBody3D
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	if not is_instance_valid(_motor):
		push_error("Chapter01RootOverlook: motor_reference_missing: motor path resolves to no valid CharacterMotor.")
	_canopy_echo_timer = get_node_or_null("CanopyEchoDelayTimer") as Timer
	_canopy_signal_left = get_node_or_null("Branch/CanopyEchoLookout/CanopyPauseSignal/LeftLeaf") as Node3D
	_canopy_signal_right = get_node_or_null("Branch/CanopyEchoLookout/CanopyPauseSignal/RightLeaf") as Node3D
	if not is_instance_valid(_branch):
		push_error("Chapter01RootOverlook: branch path is missing.")
		return
	if not is_instance_valid(_level_flow):
		_sync(null)
		return
	if is_instance_valid(_expression_system) and not _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.connect(_on_pulse_released)
	if is_instance_valid(_canopy_echo_timer) and not _canopy_echo_timer.timeout.is_connected(_on_canopy_echo_delay_timeout):
		_canopy_echo_timer.timeout.connect(_on_canopy_echo_delay_timeout)
	if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)
	call_deferred("_sync_current_progress")


func _exit_tree() -> void:
	if is_instance_valid(_expression_system) and _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_canopy_echo_timer) and _canopy_echo_timer.timeout.is_connected(_on_canopy_echo_delay_timeout):
		_canopy_echo_timer.timeout.disconnect(_on_canopy_echo_delay_timeout)
	if is_instance_valid(_level_flow):
		if _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)
		if _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.disconnect(_on_progress_restored)


func _process(delta: float) -> void:
	_canopy_signal_elapsed += delta
	_update_canopy_signal_pose()
	_update_canopy_pause_observation(delta)


func _update_canopy_signal_pose() -> void:
	if not is_instance_valid(_canopy_signal_left) or not is_instance_valid(_canopy_signal_right):
		return
	var phase := fposmod(_canopy_signal_elapsed, CANOPY_SIGNAL_CYCLE)
	if phase < CANOPY_SIGNAL_PAUSE_START:
		var swing := sin(phase / CANOPY_SIGNAL_PAUSE_START * TAU) * 0.42
		_canopy_signal_left.rotation.z = swing
		_canopy_signal_right.rotation.z = -swing
	else:
		_canopy_signal_left.rotation.z = 0.34
		_canopy_signal_right.rotation.z = -0.34


func _update_canopy_pause_observation(delta: float) -> void:
	if (
		not is_instance_valid(_level_flow)
		or not is_instance_valid(_player)
		or not is_instance_valid(_motor)
		or _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	):
		return
	if not _is_player_at_far_canopy_lookout():
		_canopy_pause_observation_hold = 0.0
		return
	var snapshot := _motor.get_snapshot()
	var horizontal_speed := Vector2(snapshot.velocity_snapshot.x, snapshot.velocity_snapshot.z).length()
	if horizontal_speed > CANOPY_SIGNAL_STILL_SPEED or absf(snapshot.velocity_snapshot.y) > 0.25:
		_canopy_pause_observation_hold = 0.0
		return
	var phase := fposmod(_canopy_signal_elapsed, CANOPY_SIGNAL_CYCLE)
	if phase < CANOPY_SIGNAL_PAUSE_START:
		_canopy_pause_observation_hold = 0.0
		return
	_canopy_pause_observation_hold += delta
	if _canopy_pause_observation_hold >= CANOPY_SIGNAL_OBSERVATION_TIME:
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
		_canopy_pause_observation_hold = 0.0


func _is_player_at_far_canopy_lookout() -> bool:
	if not is_instance_valid(_player) or not is_instance_valid(_branch):
		return false
	var lookout := _branch.get_node_or_null("CanopyEchoLookout") as Node3D
	if not is_instance_valid(lookout):
		return false
	var offset := _player.global_position - lookout.global_position
	return Vector2(offset.x, offset.z).length() <= 1.05 and absf(offset.y) <= 1.55


func _sync_current_progress() -> void:
	if is_instance_valid(_level_flow):
		_sync(_level_flow.get_progress_snapshot())


func _on_milestone_confirmed(milestone_id: StringName, snapshot: ProgressSnapshot) -> void:
	if milestone_id in [
		LevelFlow.MILESTONE_ANSWERED_ROOT_HEART,
		LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY,
		LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED,
		LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED,
		LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED,
		LevelFlow.MILESTONE_FOUND_CANOPY_ECHO_BRIDGE
	]:
		_sync(snapshot)


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_sync(snapshot)


func _sync(snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(_branch):
		return
	var ascent_unlocked := (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	)
	var return_unlocked := (
		ascent_unlocked
		and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED)
	)
	var canopy_unlocked := (
		ascent_unlocked
		and snapshot.has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED)
		and snapshot.has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED)
	)
	var bridge_unlocked := canopy_unlocked and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_CANOPY_ECHO_BRIDGE)
	for platform in _branch.get_children():
		var platform_name := String(platform.name)
		var is_ascent_platform := platform_name in ["RootStep01", "RootStep02", "RootStep03", "RootLookout", "Lookout"]
		var is_return_platform := platform_name in ["RootReturnStep01", "RootReturnStep02", "RootReturnLanding"]
		var is_canopy_platform := platform_name in ["EchoCanopyStep01", "EchoCanopyLookout"]
		var is_bridge_platform := platform_name in ["EchoCanopyStep02", "CanopyEchoLookout"]
		if not is_ascent_platform and not is_return_platform and not is_canopy_platform and not is_bridge_platform:
			continue
		var platform_unlocked := ascent_unlocked
		if is_return_platform:
			platform_unlocked = return_unlocked
		elif is_canopy_platform:
			platform_unlocked = canopy_unlocked
		elif is_bridge_platform:
			platform_unlocked = bridge_unlocked
		var collision := platform.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var visual := platform.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", not platform_unlocked)
		if is_instance_valid(visual):
			visual.visible = platform_unlocked


func is_unlocked() -> bool:
	if not is_instance_valid(_level_flow):
		return false
	var snapshot := _level_flow.get_progress_snapshot()
	return (
		snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	)


func _on_pulse_released(_pulse_token: StringName, expression_id: StringName, _input_sequence: int, _actor_id: String) -> void:
	if expression_id != &"laugh" or not is_instance_valid(_canopy_echo_timer):
		return
	if not _is_player_at_canopy_lookout():
		return
	if is_instance_valid(_level_flow) and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_CANOPY_ECHO_BRIDGE):
		return
	_canopy_echo_timer.start()


func _on_canopy_echo_delay_timeout() -> void:
	if not _is_player_at_canopy_lookout() or not is_instance_valid(_level_flow):
		return
	if _level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_CANOPY_ECHO_BRIDGE):
		_sync(_level_flow.get_progress_snapshot())


func _is_player_at_canopy_lookout() -> bool:
	if not is_instance_valid(_player) or not is_instance_valid(_branch):
		return false
	var lookout := _branch.get_node_or_null("EchoCanopyLookout") as Node3D
	if not is_instance_valid(lookout):
		return false
	var offset := _player.global_position - lookout.global_position
	return Vector2(offset.x, offset.z).length() <= 1.65 and absf(offset.y) <= 2.0
