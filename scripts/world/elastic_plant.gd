extends Node3D
class_name ElasticPlant
## A small, non-blocking graybox object for A-Xiao's first failed helping attempt.
## It exposes deterministic observations and one-shot attempt results; it is not a puzzle.

signal observed
signal attempt_resolved(action_type: StringName, result: StringName, attempt_id: StringName)

const ACTION_PUSH: StringName = &"push"
const ACTION_PULL: StringName = &"pull"
const ACTION_CHANGE_ANGLE: StringName = &"change_angle"
const RESULT_FAILED_STILL_COMPRESSED: StringName = &"failed_still_compressed"
const RESULT_DUPLICATE: StringName = &"duplicate_ignored"

var _has_been_observed: bool = false
var _attempt_ids: Dictionary = {}
var _action_results: Dictionary = {}
var _visual_root: Node3D
var _stem: MeshInstance3D
var _head: MeshInstance3D
var _response_time_left: float = 0.0
var _response_rotation: float = 0.0
var _response_scale_y: float = 0.72


func _ready() -> void:
	_build_graybox_visuals()


func _process(delta: float) -> void:
	if not is_instance_valid(_visual_root):
		return
	_response_time_left = maxf(0.0, _response_time_left - delta)
	var blend := 1.0 - exp(-delta * 12.0)
	var target_rotation := 0.16
	var target_scale_y := 0.72
	if _response_time_left > 0.0:
		target_rotation = _response_rotation
		target_scale_y = _response_scale_y
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, target_rotation, blend)
	_visual_root.scale.y = lerpf(_visual_root.scale.y, target_scale_y, blend)


func begin_observation() -> bool:
	if _has_been_observed:
		return false
	_has_been_observed = true
	observed.emit()
	return true


func attempt(action_type: StringName, attempt_id: StringName) -> Dictionary:
	if attempt_id.is_empty() or _attempt_ids.has(attempt_id):
		return _duplicate_result(action_type, attempt_id)
	if not [ACTION_PUSH, ACTION_PULL, ACTION_CHANGE_ANGLE].has(action_type):
		return {
			"accepted": false,
			"action_type": action_type,
			"result": &"unknown_action",
			"attempt_id": attempt_id,
		}
	if _action_results.has(action_type):
		return _duplicate_result(action_type, attempt_id)

	_attempt_ids[attempt_id] = true
	_action_results[action_type] = RESULT_FAILED_STILL_COMPRESSED
	_play_attempt_response(action_type)
	var result := {
		"accepted": true,
		"action_type": action_type,
		"result": RESULT_FAILED_STILL_COMPRESSED,
		"attempt_id": attempt_id,
		"plant_recovered": false,
	}
	attempt_resolved.emit(action_type, RESULT_FAILED_STILL_COMPRESSED, attempt_id)
	return result


func is_recovered() -> bool:
	return false


func get_attempt_snapshot() -> Dictionary:
	var actions: Array[StringName] = []
	for action in _action_results.keys():
		actions.append(action as StringName)
	return {
		"observed": _has_been_observed,
		"attempt_actions": actions,
		"attempt_count": _action_results.size(),
		"all_attempts_failed": _action_results.size() > 0
			and _action_results.values().all(func(value: Variant) -> bool: return value == RESULT_FAILED_STILL_COMPRESSED),
		"plant_recovered": false,
	}


func reset_encounter() -> void:
	_has_been_observed = false
	_attempt_ids.clear()
	_action_results.clear()
	_response_time_left = 0.0
	_response_rotation = 0.16
	_response_scale_y = 0.72
	if is_instance_valid(_visual_root):
		_visual_root.rotation.z = 0.16
		_visual_root.scale = Vector3(1.0, 0.72, 1.0)


func _duplicate_result(action_type: StringName, attempt_id: StringName) -> Dictionary:
	return {
		"accepted": false,
		"action_type": action_type,
		"result": RESULT_DUPLICATE,
		"attempt_id": attempt_id,
		"plant_recovered": false,
	}


func _play_attempt_response(action_type: StringName) -> void:
	_response_time_left = 0.38
	match action_type:
		ACTION_PUSH:
			_response_rotation = -0.10
			_response_scale_y = 0.61
		ACTION_PULL:
			_response_rotation = 0.29
			_response_scale_y = 0.83
		ACTION_CHANGE_ANGLE:
			_response_rotation = -0.24
			_response_scale_y = 0.68


func _build_graybox_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.rotation.z = 0.16
	_visual_root.scale = Vector3(1.0, 0.72, 1.0)
	add_child(_visual_root)

	_stem = MeshInstance3D.new()
	_stem.name = "CompressedStem"
	var stem_mesh := CapsuleMesh.new()
	stem_mesh.radius = 0.18
	stem_mesh.height = 0.9
	_stem.mesh = stem_mesh
	var stem_material := StandardMaterial3D.new()
	stem_material.albedo_color = Color(0.34, 0.53, 0.30, 1.0)
	stem_material.roughness = 0.9
	_stem.material_override = stem_material
	_stem.position.y = 0.43
	_visual_root.add_child(_stem)

	_head = MeshInstance3D.new()
	_head.name = "CompressedBud"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.27
	head_mesh.height = 0.42
	_head.mesh = head_mesh
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = Color(0.76, 0.57, 0.32, 1.0)
	head_material.roughness = 0.86
	_head.material_override = head_material
	_head.position = Vector3(0.0, 0.88, 0.0)
	_visual_root.add_child(_head)
