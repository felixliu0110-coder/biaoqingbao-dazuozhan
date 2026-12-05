extends Node
class_name InteractionSystem
## 普通交互目标选择与请求。与 ExpressionSystem / WorldInteraction 分离。

signal focus_changed(target: Node3D, display_label: StringName)
signal interaction_accepted(target: Node3D, sequence: int)
signal interaction_rejected(code: StringName, sequence: int)
signal interaction_diagnostic(code: StringName, details: Dictionary)

@export var actor_path: NodePath
@export var camera_controller_path: NodePath
@export_range(0.5, 8.0, 0.1) var interaction_range: float = 3.0
@export_range(-1.0, 1.0, 0.01) var minimum_forward_dot: float = 0.55
@export_range(0.1, 2.5, 0.1) var eye_height: float = 1.35
@export_flags_3d_physics var interaction_collision_mask: int = 1

var _actor: Node3D
var _camera_controller: Node
var _registered: Dictionary = {}
var _focused_target: Node3D
var _focused_label: StringName = &""
var _explicit_target_id: int = 0
var _last_interaction_sequence: int = 0
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_resolve_scene_references()


func _enter_tree() -> void:
	if _initialized:
		_resolve_scene_references()


func _exit_tree() -> void:
	cancel_input()
	_actor = null
	_camera_controller = null


func _resolve_scene_references() -> void:
	var actor_candidate := get_node_or_null(actor_path) if not actor_path.is_empty() else null
	_actor = actor_candidate as Node3D if actor_candidate is Node3D else null
	_camera_controller = (
		get_node_or_null(camera_controller_path)
		if not camera_controller_path.is_empty()
		else null
	)


func bind_actor(actor: Node3D, camera_controller: Node) -> void:
	_actor = actor
	_camera_controller = camera_controller


func register_interactable(
	target: Node3D,
	priority: int = 0,
	display_label: StringName = &"交互"
) -> bool:
	if not is_instance_valid(target):
		return false
	var target_id := target.get_instance_id()
	if _registered.has(target_id):
		return false

	var exit_callable := Callable(self, "_on_target_tree_exiting").bind(target_id)
	_registered[target_id] = {
		"target": target,
		"priority": priority,
		"label": display_label,
		"exit_callable": exit_callable,
	}
	target.tree_exiting.connect(exit_callable, CONNECT_ONE_SHOT)
	return true


func unregister_interactable(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var target_id := target.get_instance_id()
	_unregister_target_id(target_id)
	if _explicit_target_id == target_id:
		_explicit_target_id = 0
	if _focused_target == target:
		_set_focus(null, &"")


func set_explicit_focus(target: Node3D) -> bool:
	if not is_instance_valid(target):
		_explicit_target_id = 0
		return false
	var target_id := target.get_instance_id()
	if not _registered.has(target_id):
		return false
	_explicit_target_id = target_id
	_update_focus()
	return _focused_target == target


func get_focused_target() -> Node3D:
	return _focused_target


func get_focused_label() -> StringName:
	return _focused_label


func request_interaction(sequence: int) -> void:
	if sequence <= 0 or sequence <= _last_interaction_sequence:
		interaction_rejected.emit(&"stale_sequence", sequence)
		return
	_last_interaction_sequence = sequence

	var target := _focused_target
	if not is_instance_valid(target):
		interaction_rejected.emit(&"no_target", sequence)
		return

	var target_id := target.get_instance_id()
	if not _registered.has(target_id):
		_set_focus(null, &"")
		interaction_rejected.emit(&"target_unavailable", sequence)
		return

	var candidate := _evaluate_candidate(_registered[target_id])
	if candidate.is_empty():
		_set_focus(null, &"")
		interaction_rejected.emit(&"target_out_of_range_or_occluded", sequence)
		return

	if not target.has_method("request_interaction"):
		interaction_rejected.emit(&"unsupported_target", sequence)
		return

	var accepted: Variant = target.call("request_interaction", _actor, sequence)
	if accepted is bool and accepted:
		interaction_accepted.emit(target, sequence)
	else:
		interaction_rejected.emit(&"target_rejected", sequence)


func cancel_input(_reason: int = InputIntent.CancelReason.INPUT_DISABLED) -> void:
	_explicit_target_id = 0
	_set_focus(null, &"")


func _physics_process(_delta: float) -> void:
	_update_focus()


func _update_focus() -> void:
	if not is_instance_valid(_actor):
		_set_focus(null, &"")
		return

	var candidates: Array[Dictionary] = []
	for target_id in _registered.keys():
		var entry: Dictionary = _registered[target_id]
		var candidate := _evaluate_candidate(entry)
		if not candidate.is_empty():
			candidates.append(candidate)

	if candidates.is_empty():
		_explicit_target_id = 0
		_set_focus(null, &"")
		return

	var selected: Dictionary = {}
	if _explicit_target_id != 0:
		for candidate in candidates:
			if candidate["target_id"] == _explicit_target_id:
				selected = candidate
				break
		if selected.is_empty():
			_explicit_target_id = 0

	if selected.is_empty():
		selected = candidates[0]
		for candidate in candidates:
			if _candidate_is_better(candidate, selected):
				selected = candidate

	_set_focus(selected["target"], selected["label"])


func _evaluate_candidate(entry: Dictionary) -> Dictionary:
	if not is_instance_valid(_actor):
		return {}
	var target: Node3D = entry.get("target") as Node3D
	if not is_instance_valid(target) or not target.is_inside_tree():
		return {}
	if target.has_method("can_interact") and not target.call("can_interact", _actor):
		return {}

	var target_point := _get_target_point(target)
	var actor_position := _actor.global_position
	var distance := actor_position.distance_to(target_point)
	if distance > interaction_range or distance <= 0.001:
		return {}

	var ray_origin := actor_position + Vector3.UP * eye_height
	var to_target := target_point - ray_origin
	var direction := to_target.normalized()
	var forward := _get_flat_forward()
	var alignment := forward.dot(direction)
	if alignment < minimum_forward_dot:
		return {}
	if not _has_line_of_sight(target, ray_origin, target_point):
		return {}

	var label: StringName = entry.get("label", &"交互")
	if target.has_method("get_interaction_label"):
		var target_label: Variant = target.call("get_interaction_label")
		if target_label is StringName:
			label = target_label
		elif target_label is String:
			label = StringName(target_label)

	return {
		"target": target,
		"target_id": target.get_instance_id(),
		"distance": distance,
		"alignment": alignment,
		"priority": int(entry.get("priority", 0)),
		"label": label,
	}


func _get_target_point(target: Node3D) -> Vector3:
	if target.has_method("get_interaction_point"):
		var point: Variant = target.call("get_interaction_point")
		if point is Vector3:
			return point
	return target.global_position


func _get_flat_forward() -> Vector3:
	if is_instance_valid(_camera_controller) and _camera_controller.has_method("get_flat_forward"):
		var forward: Vector3 = _camera_controller.get_flat_forward()
		forward.y = 0.0
		if forward.length_squared() > 0.0001:
			return forward.normalized()
	return Vector3.FORWARD


func _has_line_of_sight(target: Node3D, origin: Vector3, destination: Vector3) -> bool:
	var world: World3D = _actor.get_world_3d()
	if world == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(
		origin,
		destination,
		interaction_collision_mask
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var actor_collision := _actor as CollisionObject3D
	if is_instance_valid(actor_collision):
		query.exclude = [actor_collision.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	var collider: Object = hit.get("collider")
	if collider == target:
		return true
	return collider is Node and target.is_ancestor_of(collider)


func _candidate_is_better(candidate: Dictionary, current: Dictionary) -> bool:
	var candidate_alignment: float = candidate["alignment"]
	var current_alignment: float = current["alignment"]
	if not is_equal_approx(candidate_alignment, current_alignment):
		return candidate_alignment > current_alignment

	var candidate_priority: int = candidate["priority"]
	var current_priority: int = current["priority"]
	if candidate_priority != current_priority:
		return candidate_priority > current_priority

	var candidate_distance: float = candidate["distance"]
	var current_distance: float = current["distance"]
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance

	return int(candidate["target_id"]) < int(current["target_id"])


func _set_focus(target: Node3D, display_label: StringName) -> void:
	if _focused_target == target and _focused_label == display_label:
		return
	_focused_target = target
	_focused_label = display_label
	focus_changed.emit(_focused_target, _focused_label)


func _unregister_target_id(target_id: int) -> void:
	if not _registered.has(target_id):
		return
	var entry: Dictionary = _registered[target_id]
	var target: Node3D = entry.get("target") as Node3D
	var exit_callable: Callable = entry.get("exit_callable", Callable())
	if is_instance_valid(target) and target.tree_exiting.is_connected(exit_callable):
		target.tree_exiting.disconnect(exit_callable)
	_registered.erase(target_id)


func _on_target_tree_exiting(target_id: int) -> void:
	_registered.erase(target_id)
	if _explicit_target_id == target_id:
		_explicit_target_id = 0
	if is_instance_valid(_focused_target) and _focused_target.get_instance_id() == target_id:
		_set_focus(null, &"")
