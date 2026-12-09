extends Node
class_name LevelFlow
## 只消费已发生的玩法事实；不读取输入意图，也不依赖动画事件。

signal milestone_confirmed(milestone_id: StringName, snapshot: ProgressSnapshot)
signal level_completed(snapshot: ProgressSnapshot)
signal level_completion_saved(snapshot: ProgressSnapshot)
signal progress_save_failed(reason: StringName)
signal progress_restored(snapshot: ProgressSnapshot)
signal respawn_started

const MILESTONE_MET_A_XIAO: StringName = &"met_a_xiao"
const MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME: StringName = &"a_xiao_learned_not_to_assume"
const MILESTONE_OBSERVED_STALE_ECHO: StringName = &"observed_stale_echo"
const MILESTONE_OBSERVED_APPLAUSE_MISREAD: StringName = &"observed_applause_misread"
const MILESTONE_OBSERVED_MIMIC_STALE_COPY: StringName = &"observed_mimic_stale_copy"
const MILESTONE_INTERRUPTED_MIMIC_COPY: StringName = &"interrupted_mimic_copy"
const MILESTONE_FOUND_TRUE_ROOT_LANDING: StringName = &"found_true_root_landing"
const MILESTONE_ANSWERED_ROOT_HEART: StringName = &"answered_root_heart"
const MILESTONE_CONNECTED_MIMIC_PATTERN: StringName = &"connected_mimic_pattern"
const MILESTONE_CONNECTED_MISREAD_PATTERN: StringName = &"connected_misread_pattern"
const MILESTONE_REVEALED_QUIET_ECHO_SEED: StringName = &"revealed_quiet_echo_seed"
const MILESTONE_FOUND_QUIET_ECHO_SEED: StringName = &"found_quiet_echo_seed"
const MILESTONE_SHARED_QUIET_ECHO_SEED: StringName = &"shared_quiet_echo_seed"
const MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED: StringName = &"a_xiao_reflected_quiet_echo_seed"
const MILESTONE_OBSERVED_SHARED_CORRECTION: StringName = &"observed_shared_correction"
const MILESTONE_OBSERVED_RECIPROCAL_ECHO: StringName = &"observed_reciprocal_echo"
const MILESTONE_AXIAO_REFLECTED_SHARED_CORRECTION: StringName = &"a_xiao_reflected_shared_correction"
const MILESTONE_AXIAO_REFLECTED_RECIPROCAL_ECHO: StringName = &"a_xiao_reflected_reciprocal_echo"
const MILESTONE_SEED_ACTIVATED: StringName = &"seed_activated"
const MILESTONE_SEED_LANDED_VALID: StringName = &"seed_landed_valid"
const MILESTONE_PLAYER_REACHED_HIGH_PLATFORM: StringName = &"player_reached_high_platform"
const MILESTONE_FOUND_ROOT_ECHO_SEED: StringName = &"found_root_echo_seed"
const MILESTONE_SHARED_ROOT_ECHO_SEED: StringName = &"shared_root_echo_seed"
const MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED: StringName = &"a_xiao_reflected_root_echo_seed"
const MILESTONE_FOUND_ROOT_RETURN_ECHO: StringName = &"found_root_return_echo"
const MILESTONE_REVEALED_QUIET_ECHO_RETURN_PATH: StringName = &"revealed_quiet_echo_return_path"
const MILESTONE_FOUND_QUIET_ECHO_RETURN_PATH: StringName = &"found_quiet_echo_return_path"
const MILESTONE_FOUND_CANOPY_ECHO_BRIDGE: StringName = &"found_canopy_echo_bridge"
const MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL: StringName = &"observed_canopy_pause_signal"

@export var seed_path: NodePath
@export var completion_zone_path: NodePath
@export var character_motor_path: NodePath
@export var contact_gate_path: NodePath
@export var input_adapter_path: NodePath
@export var checkpoint_path: NodePath
@export var save_repository_path: NodePath

var _seed: ResonanceSeed
var _completion_zone: CompletionZone
var _motor: CharacterMotor
var _contact_gate: ContactGate
var _input_adapter: Node
var _checkpoint: Checkpoint
var _save_repository: Node
var _snapshot: ProgressSnapshot
var _progress_dirty: bool = false
var _completion_saved: bool = false
var _completion_announced: bool = false
var _initialized: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _progress_dirty:
		# Last synchronous chance to persist a previously failed write before suspension.
		retry_save_progress()
		return
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_IN
		or what == NOTIFICATION_APPLICATION_RESUMED
	) and _progress_dirty:
		call_deferred("retry_save_progress")


func _ready() -> void:
	_resolve_runtime_nodes()
	_snapshot = ProgressSnapshot.new()
	if is_instance_valid(_checkpoint):
		_snapshot.set_checkpoint(_checkpoint.checkpoint_id, _checkpoint.global_transform)

	if is_instance_valid(_save_repository) and _save_repository.has_method("load_snapshot"):
		var loaded: Variant = _save_repository.call("load_snapshot")
		if loaded is ProgressSnapshot and loaded.is_valid():
			_snapshot = loaded.duplicate_snapshot()
			_progress_dirty = false
			_completion_saved = _snapshot.has_milestone(MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)

	_initialized = true
	_connect_runtime_hooks()
	restore_from_snapshot(_snapshot)


func _enter_tree() -> void:
	# A detached LevelFlow remains alive, and _ready() will not run again.
	# Re-resolve scene services and reconnect exactly once on re-entry.
	if _initialized:
		_resolve_runtime_nodes()
		_connect_runtime_hooks()


func _exit_tree() -> void:
	_disconnect_runtime_hooks()


func _resolve_runtime_nodes() -> void:
	_seed = get_node_or_null(seed_path) as ResonanceSeed
	_completion_zone = get_node_or_null(completion_zone_path) as CompletionZone
	_motor = get_node_or_null(character_motor_path) as CharacterMotor
	_contact_gate = get_node_or_null(contact_gate_path) as ContactGate
	_input_adapter = get_node_or_null(input_adapter_path)
	_checkpoint = get_node_or_null(checkpoint_path) as Checkpoint
	_save_repository = get_node_or_null(save_repository_path)


func _connect_runtime_hooks() -> void:
	if is_instance_valid(_motor) and not _motor.out_of_bounds.is_connected(_on_player_out_of_bounds):
		_motor.out_of_bounds.connect(_on_player_out_of_bounds)
	if is_instance_valid(_seed):
		if not _seed.state_changed.is_connected(_on_seed_state_changed):
			_seed.state_changed.connect(_on_seed_state_changed)
		if not _seed.seed_landed_valid.is_connected(_on_seed_landed_valid):
			_seed.seed_landed_valid.connect(_on_seed_landed_valid)
	if (
		is_instance_valid(_completion_zone)
		and not _completion_zone.player_reached_high_platform.is_connected(_on_player_reached_high_platform)
	):
		_completion_zone.player_reached_high_platform.connect(_on_player_reached_high_platform)


func _disconnect_runtime_hooks() -> void:
	if is_instance_valid(_motor) and _motor.out_of_bounds.is_connected(_on_player_out_of_bounds):
		_motor.out_of_bounds.disconnect(_on_player_out_of_bounds)
	if is_instance_valid(_seed):
		if _seed.state_changed.is_connected(_on_seed_state_changed):
			_seed.state_changed.disconnect(_on_seed_state_changed)
		if _seed.seed_landed_valid.is_connected(_on_seed_landed_valid):
			_seed.seed_landed_valid.disconnect(_on_seed_landed_valid)
	if (
		is_instance_valid(_completion_zone)
		and _completion_zone.player_reached_high_platform.is_connected(_on_player_reached_high_platform)
	):
		_completion_zone.player_reached_high_platform.disconnect(_on_player_reached_high_platform)


func get_progress_snapshot() -> ProgressSnapshot:
	return _snapshot.duplicate_snapshot()


func is_level_completed() -> bool:
	return _snapshot.has_milestone(MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)


func is_level_completion_saved() -> bool:
	return is_level_completed() and _completion_saved


func is_progress_dirty() -> bool:
	return _progress_dirty


func retry_save_progress() -> bool:
	if not _progress_dirty:
		return true
	return _save_progress()


func confirm_milestone(milestone_id: StringName) -> bool:
	if not _is_known_milestone(milestone_id):
		return false
	if not _snapshot.confirm_milestone(milestone_id):
		if _progress_dirty:
			retry_save_progress()
		return false

	_progress_dirty = true
	milestone_confirmed.emit(milestone_id, _snapshot.duplicate_snapshot())
	if milestone_id == MILESTONE_PLAYER_REACHED_HIGH_PLATFORM:
		if is_instance_valid(_completion_zone):
			_completion_zone.mark_completed()

	_save_progress()
	if milestone_id == MILESTONE_PLAYER_REACHED_HIGH_PLATFORM and not _completion_announced:
		_completion_announced = true
		# This signal means the player completed the current run, not that disk persistence succeeded.
		level_completed.emit(_snapshot.duplicate_snapshot())

	# Connect authored discoveries only after both underlying experiences are confirmed.
	# These are derived facts, not guesses based on location, input, or elapsed time.
	_evaluate_cross_encounter_patterns()
	return true


func _evaluate_cross_encounter_patterns() -> void:
	if (
		_snapshot.has_milestone(MILESTONE_OBSERVED_STALE_ECHO)
		and _snapshot.has_milestone(MILESTONE_OBSERVED_APPLAUSE_MISREAD)
		and not _snapshot.has_milestone(MILESTONE_CONNECTED_MISREAD_PATTERN)
	):
		confirm_milestone(MILESTONE_CONNECTED_MISREAD_PATTERN)

	if (
		_snapshot.has_milestone(MILESTONE_OBSERVED_MIMIC_STALE_COPY)
		and _snapshot.has_milestone(MILESTONE_FOUND_TRUE_ROOT_LANDING)
		and not _snapshot.has_milestone(MILESTONE_CONNECTED_MIMIC_PATTERN)
	):
		confirm_milestone(MILESTONE_CONNECTED_MIMIC_PATTERN)


func activate_checkpoint(checkpoint: Checkpoint) -> bool:
	if not is_instance_valid(checkpoint):
		return false
	_checkpoint = checkpoint
	_snapshot.set_checkpoint(checkpoint.checkpoint_id, checkpoint.global_transform)
	_progress_dirty = true
	_save_progress()
	return true


func respawn() -> void:
	restore_from_snapshot(_snapshot)


func restore_from_snapshot(snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(snapshot) or not snapshot.is_valid():
		_snapshot = ProgressSnapshot.new()
		if is_instance_valid(_checkpoint):
			_snapshot.set_checkpoint(_checkpoint.checkpoint_id, _checkpoint.global_transform)
	else:
		_snapshot = snapshot.duplicate_snapshot()

	# Completion announcements belong to the current completed run. If a restore
	# rolls progress back before completion, a later completion is a new event.
	if not _snapshot.has_milestone(MILESTONE_PLAYER_REACHED_HIGH_PLATFORM):
		_completion_announced = false

	# 先取消所有当前手势，再恢复已确认里程碑并重建临时对象。
	if is_instance_valid(_input_adapter) and _input_adapter.has_method("cancel_all"):
		_input_adapter.call("cancel_all", InputIntent.CancelReason.INPUT_DISABLED)

	var spawn_transform := _snapshot.checkpoint_transform
	if is_instance_valid(_checkpoint):
		var authored_transform := _checkpoint.global_transform
		var saved_transform := _snapshot.checkpoint_transform
		var checkpoint_matches := (
			_snapshot.checkpoint_id == _checkpoint.checkpoint_id
			and saved_transform.origin.is_equal_approx(authored_transform.origin)
			and saved_transform.basis.x.is_equal_approx(authored_transform.basis.x)
			and saved_transform.basis.y.is_equal_approx(authored_transform.basis.y)
			and saved_transform.basis.z.is_equal_approx(authored_transform.basis.z)
		)
		if not checkpoint_matches:
			# This first slice has one authored checkpoint. Never trust an unknown
			# checkpoint ID or a modified transform from a local save file.
			_snapshot.set_checkpoint(_checkpoint.checkpoint_id, authored_transform)
			spawn_transform = authored_transform
			_progress_dirty = true
			_save_progress()

	if is_instance_valid(_contact_gate) and is_instance_valid(_motor):
		var player_body := _motor.get_parent() as Node3D
		_contact_gate.invalidate_body_contact(player_body)

	if is_instance_valid(_motor):
		_motor.reset_motion(spawn_transform)

	if is_instance_valid(_seed):
		_seed.force_reset()
		if _snapshot.has_milestone(MILESTONE_SEED_LANDED_VALID):
			_seed.restore_bounce_ready()

	if is_instance_valid(_completion_zone):
		if _snapshot.has_milestone(MILESTONE_PLAYER_REACHED_HIGH_PLATFORM):
			_completion_zone.mark_completed()
		else:
			_completion_zone.reset_completion()

	progress_restored.emit(_snapshot.duplicate_snapshot())
	# Repair derived cross-encounter facts when loading a save that already contains
	# both source experiences but predates (or missed) their synthesis milestone.
	_evaluate_cross_encounter_patterns()


func _on_seed_state_changed(previous_state: int, current_state: int, _activation_token: StringName) -> void:
	if (
		previous_state == ResonanceSeed.State.DORMANT
		and current_state == ResonanceSeed.State.LAUNCHED
	):
		confirm_milestone(MILESTONE_SEED_ACTIVATED)


func _on_seed_landed_valid(_activation_token: StringName) -> void:
	confirm_milestone(MILESTONE_SEED_LANDED_VALID)


func _on_player_reached_high_platform(_player: CharacterBody3D) -> void:
	confirm_milestone(MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)


func _on_player_out_of_bounds(_snapshot: MotorSnapshot) -> void:
	respawn_started.emit()
	respawn()


func _is_known_milestone(milestone_id: StringName) -> bool:
	return ProgressSnapshot.KNOWN_MILESTONES.has(milestone_id)


func _save_progress() -> bool:
	if not is_instance_valid(_save_repository) or not _save_repository.has_method("save_snapshot"):
		_progress_dirty = true
		progress_save_failed.emit(&"repository_unavailable")
		return false

	var saved: Variant = _save_repository.call("save_snapshot", _snapshot.duplicate_snapshot())
	if not bool(saved):
		_progress_dirty = true
		progress_save_failed.emit(&"save_failed")
		return false

	_progress_dirty = false
	if is_level_completed() and not _completion_saved:
		_completion_saved = true
		level_completion_saved.emit(_snapshot.duplicate_snapshot())
	return true
