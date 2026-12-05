extends Node
class_name RootBridgeController
## Owns bridge passage rules only. It never moves the player or bridge collision body.

signal bridge_state_changed(state: int, run_id: StringName)
signal passage_stability_changed(stable: bool, run_id: StringName)

enum State {
	UNSTABLE,
	PLAYER_TENSIONED,
	COMPANION_ANCHORED,
	PASSAGE_STABLE,
	RECOVERING
}

@export var accepted_tether_target_ids: Array[StringName] = [
	&"little_timid_near_vine",
	&"little_timid_far_vine",
]
@export_range(0.0, 1.0, 0.01) var minimum_tension: float = 0.15
@export_range(0.0, 1.0, 0.01) var safe_pressure_max: float = 0.55

var _tether_controller: TetherSessionController
var _companion_authority: Node
var _run_id: StringName = &""
var _run_active: bool = false
var _player_tensioned: bool = false
var _companion_anchored: bool = false
var _wind_phase: StringName = &"WEAK"
var _wind_pressure: float = 0.0
var _last_tether_tick: int = -1
var _active_tether_session_id: StringName = &""
var _state: int = State.UNSTABLE


func bind_tether_controller(controller: TetherSessionController) -> void:
	if controller == _tether_controller:
		return
	if is_instance_valid(_tether_controller) and _tether_controller.tether_snapshot_updated.is_connected(_on_tether_snapshot_updated):
		_tether_controller.tether_snapshot_updated.disconnect(_on_tether_snapshot_updated)
	_tether_controller = controller
	if is_instance_valid(_tether_controller) and not _tether_controller.tether_snapshot_updated.is_connected(_on_tether_snapshot_updated):
		_tether_controller.tether_snapshot_updated.connect(_on_tether_snapshot_updated)


func begin_run(run_id: StringName) -> void:
	if run_id.is_empty():
		end_run()
		return
	if _run_active and _run_id == run_id:
		return
	end_run()
	_run_id = run_id
	_run_active = true
	_player_tensioned = false
	_companion_anchored = false
	_wind_phase = &"WEAK"
	_wind_pressure = 0.0
	_last_tether_tick = -1
	_active_tether_session_id = &""
	_recompute_state()


func end_run() -> void:
	if not _run_active and _state == State.UNSTABLE:
		return
	var previous_id := _run_id
	_run_active = false
	_run_id = &""
	_player_tensioned = false
	_companion_anchored = false
	_wind_phase = &"WEAK"
	_wind_pressure = 0.0
	_last_tether_tick = -1
	_active_tether_session_id = &""
	_set_state(State.UNSTABLE, previous_id)


func bind_companion_authority(companion: Node) -> void:
	_companion_authority = companion


func set_companion_anchor_active(active: bool, run_id: StringName, source: Node) -> bool:
	if not is_instance_valid(source) or source != _companion_authority:
		return false
	if not _accept_run_fact(run_id):
		return false
	_companion_anchored = active
	_recompute_state()
	return true


func set_wind_state(phase_id: StringName, normalized_pressure: float, run_id: StringName) -> bool:
	if not _accept_run_fact(run_id):
		return false
	if phase_id not in [&"WEAK", &"BUILDING", &"GUST", &"EASING"]:
		return false
	if not is_finite(normalized_pressure):
		return false
	_wind_phase = phase_id
	_wind_pressure = clampf(normalized_pressure, 0.0, 1.0)
	_recompute_state()
	return true


func consume_tether_snapshot(snapshot: TetherSnapshot) -> bool:
	if not _run_active or not is_instance_valid(snapshot):
		return false
	if snapshot.context_id != _run_id or snapshot.physics_tick < _last_tether_tick:
		return false
	if snapshot.physics_tick == _last_tether_tick:
		if snapshot.active:
			if not _active_tether_session_id.is_empty() or snapshot.session_id.is_empty():
				return false
		elif snapshot.session_id != _active_tether_session_id:
			return false
	_last_tether_tick = snapshot.physics_tick
	var target_allowed := accepted_tether_target_ids.has(snapshot.target_id)
	if snapshot.active:
		_active_tether_session_id = snapshot.session_id
	elif snapshot.session_id == _active_tether_session_id:
		_active_tether_session_id = &""
	_player_tensioned = (
		snapshot.active
		and snapshot.validity == &"valid"
		and not snapshot.session_id.is_empty()
		and target_allowed
		and is_finite(snapshot.normalized_tension)
		and snapshot.normalized_tension >= minimum_tension
	)
	_recompute_state()
	return true


func get_state() -> int:
	return _state


func is_passage_stable() -> bool:
	return _state == State.PASSAGE_STABLE


func get_run_id() -> StringName:
	return _run_id


func _on_tether_snapshot_updated(snapshot: TetherSnapshot) -> void:
	consume_tether_snapshot(snapshot)


func _accept_run_fact(run_id: StringName) -> bool:
	return _run_active and not run_id.is_empty() and run_id == _run_id


func _recompute_state() -> void:
	if not _run_active:
		_set_state(State.UNSTABLE)
		return
	if _player_tensioned and _companion_anchored:
		if _wind_pressure <= safe_pressure_max:
			_set_state(State.PASSAGE_STABLE)
		else:
			_set_state(State.RECOVERING)
	elif _player_tensioned:
		_set_state(State.PLAYER_TENSIONED)
	elif _companion_anchored:
		_set_state(State.COMPANION_ANCHORED)
	else:
		_set_state(State.UNSTABLE)


func _set_state(next_state: int, event_run_id: StringName = &"") -> void:
	if _state == next_state:
		return
	var emitted_run_id := event_run_id if not event_run_id.is_empty() else _run_id
	var was_stable := _state == State.PASSAGE_STABLE
	_state = next_state
	bridge_state_changed.emit(_state, emitted_run_id)
	var is_stable := _state == State.PASSAGE_STABLE
	if was_stable != is_stable:
		passage_stability_changed.emit(is_stable, emitted_run_id)
