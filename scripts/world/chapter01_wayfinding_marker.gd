extends Node3D
class_name Chapter01WayfindingMarker
## A diegetic hint, never a gate: the marker points toward the next unobserved
## chapter encounter and quietly rests once the three major echoes are known.

@export var level_flow_path: NodePath
@export var direction_indicator_path: NodePath
@export var echo_memory_path: NodePath
@export var scare_memory_path: NodePath
@export var mimic_memory_path: NodePath

@export var echo_forest_target: Vector3 = Vector3(10.0, 0.0, 10.0)
@export var scare_camp_target: Vector3 = Vector3(-11.0, 0.0, 6.0)
@export var ancient_tree_target: Vector3 = Vector3(-9.0, 0.0, -7.0)

var _level_flow: LevelFlow
var _direction_indicator: Node3D
var _echo_memory: Node3D
var _scare_memory: Node3D
var _mimic_memory: Node3D
var _guided_destination_id: StringName = &""
var _guided_target_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_direction_indicator = get_node_or_null(direction_indicator_path) as Node3D
	_echo_memory = get_node_or_null(echo_memory_path) as Node3D
	_scare_memory = get_node_or_null(scare_memory_path) as Node3D
	_mimic_memory = get_node_or_null(mimic_memory_path) as Node3D
	if not is_instance_valid(_level_flow) or not is_instance_valid(_direction_indicator) or not is_instance_valid(_echo_memory) or not is_instance_valid(_scare_memory) or not is_instance_valid(_mimic_memory):
		push_error("Chapter01WayfindingMarker: chapter progress or direction indicator is missing.")
		return
	if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)
	call_deferred("_refresh_direction")


func _on_milestone_confirmed(_milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
	_refresh_direction()


func _on_progress_restored(_snapshot: ProgressSnapshot) -> void:
	_refresh_direction()


func _refresh_direction() -> void:
	if not is_instance_valid(_level_flow) or not is_instance_valid(_direction_indicator):
		return
	var snapshot := _level_flow.get_progress_snapshot()
	if not is_instance_valid(snapshot):
		return
	_refresh_memory_tokens(snapshot)

	if not snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO):
		_set_destination(&"echo_forest", echo_forest_target)
	elif not snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD):
		_set_destination(&"scare_camp", scare_camp_target)
	elif not snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART):
		# Seeing the mimic's stale copy is not the end of this encounter:
		# keep the trail guidance until the player reaches and answers the real heart.
		_set_destination(&"ancient_tree", ancient_tree_target)
	else:
		_guided_destination_id = &""
		_direction_indicator.visible = false


func _set_destination(destination_id: StringName, target_position: Vector3) -> void:
	var direction := target_position - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.0001:
		return
	_guided_destination_id = destination_id
	_guided_target_position = target_position
	_direction_indicator.visible = true
	# The authored arrow points along local +X. Rotate only the landmark's
	# indicator; the player camera and free-look input remain untouched.
	_direction_indicator.rotation.y = atan2(-direction.z, direction.x)


func get_guided_destination_id() -> StringName:
	return _guided_destination_id


func get_guided_target_position() -> Vector3:
	return _guided_target_position


func get_guided_direction_world() -> Vector3:
	if not is_instance_valid(_direction_indicator) or not _direction_indicator.visible:
		return Vector3.ZERO
	return _direction_indicator.global_basis.x.normalized()


func _refresh_memory_tokens(snapshot: ProgressSnapshot) -> void:
	_echo_memory.visible = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	_scare_memory.visible = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
	_mimic_memory.visible = snapshot.has_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)


func get_memory_token_count() -> int:
	var count := 0
	for token in [_echo_memory, _scare_memory, _mimic_memory]:
		if is_instance_valid(token) and token.visible:
			count += 1
	return count
