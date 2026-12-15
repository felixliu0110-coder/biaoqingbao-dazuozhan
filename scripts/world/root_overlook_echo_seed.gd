extends Node3D
class_name RootOverlookEchoSeed
## A small optional discovery: the player must reach the high overlook and
## release a laugh there before the distant root seed becomes reachable.

@export var player_path: NodePath
@export var expression_system_path: NodePath
@export var level_flow_path: NodePath
@export var lookout_path: NodePath
@export var pickup_area_path: NodePath

var _player: CharacterBody3D
var _expression_system: ExpressionSystem
var _level_flow: LevelFlow
var _lookout: StaticBody3D
var _pickup_area: Area3D
var _revealed := false
var _collected := false


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_lookout = get_node_or_null(lookout_path) as StaticBody3D
	_pickup_area = get_node_or_null(pickup_area_path) as Area3D
	if not is_instance_valid(_pickup_area):
		push_error("RootOverlookEchoSeed: pickup area is missing.")
		return
	_set_revealed(false)
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	if is_instance_valid(_level_flow):
		if not _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.connect(_on_progress_restored)
		if not _pickup_area.body_entered.is_connected(_on_pickup_body_entered):
			_pickup_area.body_entered.connect(_on_pickup_body_entered)
		call_deferred("_sync_collected_from_flow")


func _exit_tree() -> void:
	if is_instance_valid(_expression_system) and _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_level_flow):
		if _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.disconnect(_on_progress_restored)
		if is_instance_valid(_pickup_area) and _pickup_area.body_entered.is_connected(_on_pickup_body_entered):
			_pickup_area.body_entered.disconnect(_on_pickup_body_entered)


func _on_pulse_released(_pulse_token: StringName, expression_id: StringName, _input_sequence: int, _actor_id: String) -> void:
	if _revealed or _collected or expression_id != &"laugh":
		return
	if not is_instance_valid(_player) or not is_instance_valid(_lookout) or not is_instance_valid(_level_flow):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	if (
		not snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		or not snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	):
		return
	var offset := _player.global_position - _lookout.global_position
	var horizontal_offset := Vector2(offset.x, offset.z)
	if horizontal_offset.length() > 1.65 or absf(offset.y) > 2.0:
		return
	_set_revealed(true)


func _on_pickup_body_entered(body: Node3D) -> void:
	if not _revealed or _collected or body != _player or not is_instance_valid(_level_flow):
		return
	if _level_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED):
		_collected = true
		_set_revealed(false)


func _sync_collected_from_flow() -> void:
	if is_instance_valid(_level_flow):
		_sync_collected(_level_flow.get_progress_snapshot())


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_sync_collected(snapshot)


func _sync_collected(snapshot: ProgressSnapshot) -> void:
	_collected = is_instance_valid(snapshot) and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED)
	_set_revealed(false)


func _set_revealed(value: bool) -> void:
	_revealed = value and not _collected
	visible = _revealed
	if is_instance_valid(_pickup_area):
		_pickup_area.set_deferred("monitoring", _revealed)
		_pickup_area.set_deferred("monitorable", _revealed)


func is_revealed() -> bool:
	return _revealed


func is_collected() -> bool:
	return _collected
