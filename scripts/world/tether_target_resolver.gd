extends Node
class_name TetherTargetResolver
## Resolves one tetherable environment anchor at BEGIN and validates its live handle.
## It never changes target or player state.

signal resolver_diagnostic(code: StringName, details: Dictionary)

@export_flags_3d_physics var visibility_collision_mask: int = 1

var _registered: Dictionary = {}
var _generation_counters: Dictionary = {}


func register_tether_target(target: Node3D, stable_target_id: StringName) -> int:
	if not is_instance_valid(target) or not target.is_inside_tree() or stable_target_id.is_empty():
		return 0
	if not target.has_method("supports_tether"):
		return 0
	var supported: Variant = target.call("supports_tether")
	if not (supported is bool and supported):
		return 0
	if _registered.has(stable_target_id):
		var existing: Dictionary = _registered[stable_target_id]
		if existing.get("target") == target:
			return int(existing.get("generation", 0))
		return 0

	var generation := int(_generation_counters.get(stable_target_id, 0)) + 1
	_generation_counters[stable_target_id] = generation
	var exit_callable := Callable(self, "_on_target_tree_exiting").bind(stable_target_id, generation)
	_registered[stable_target_id] = {
		"target": target,
		"generation": generation,
		"exit_callable": exit_callable,
	}
	target.tree_exiting.connect(exit_callable, CONNECT_ONE_SHOT)
	return generation


func unregister_tether_target(stable_target_id: StringName) -> void:
	if not _registered.has(stable_target_id):
		return
	var entry: Dictionary = _registered[stable_target_id]
	var generation := int(entry.get("generation", 0))
	var target: Node3D = entry.get("target") as Node3D
	var exit_callable: Callable = entry.get("exit_callable", Callable())
	if is_instance_valid(target) and target.tree_exiting.is_connected(exit_callable):
		target.tree_exiting.disconnect(exit_callable)
	_registered.erase(stable_target_id)
	_generation_counters[stable_target_id] = generation + 1


func resolve_target(
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	max_angle_degrees: float,
	actor: Node3D
) -> Dictionary:
	if _registered.is_empty() or not is_instance_valid(actor) or not actor.is_inside_tree():
		return _failed(&"no_target")
	if not _is_finite_vector(origin) or not _is_finite_vector(direction):
		return _failed(&"invalid_origin")
	if not is_finite(max_range) or max_range <= 0.0:
		return _failed(&"out_of_range")
	if not is_finite(max_angle_degrees) or max_angle_degrees < 0.0 or max_angle_degrees > 180.0:
		return _failed(&"out_of_range")
	if direction.length_squared() <= 0.0001:
		return _failed(&"out_of_range")

	var forward := direction.normalized()
	var minimum_dot := cos(deg_to_rad(max_angle_degrees))
	var compatible_count := 0
	var in_range_count := 0
	var in_angle_count := 0
	var visible_count := 0
	var busy_count := 0
	var candidates: Array[Dictionary] = []

	for stable_id in _registered.keys():
		var entry: Dictionary = _registered[stable_id]
		var target: Node3D = entry.get("target") as Node3D
		if not is_instance_valid(target) or not target.is_inside_tree():
			continue
		if not target.has_method("supports_tether"):
			continue
		var supported: Variant = target.call("supports_tether")
		if not (supported is bool and supported):
			continue
		compatible_count += 1

		var target_point := _get_target_point(target)
		if not _is_finite_vector(target_point):
			continue
		var offset := target_point - origin
		var distance := offset.length()
		if not is_finite(distance) or distance <= 0.001 or distance > max_range:
			continue
		in_range_count += 1

		var alignment := forward.dot(offset / distance)
		if alignment < minimum_dot:
			continue
		in_angle_count += 1
		if not _has_line_of_sight(target, origin, target_point, actor):
			continue
		visible_count += 1

		var busy := false
		if target.has_method("is_tether_busy"):
			var busy_value: Variant = target.call("is_tether_busy")
			busy = busy_value is bool and busy_value
		if busy:
			busy_count += 1
			continue

		candidates.append({
			"target": target,
			"stable_id": stable_id,
			"generation": int(entry.get("generation", 0)),
			"target_point": target_point,
			"distance": distance,
			"alignment": alignment,
		})

	if candidates.is_empty():
		if compatible_count == 0:
			return _failed(&"unsupported")
		if in_range_count == 0 or in_angle_count == 0:
			return _failed(&"out_of_range")
		if visible_count == 0:
			return _failed(&"occluded")
		if busy_count > 0:
			return _failed(&"target_busy")
		return _failed(&"no_target")

	var selected: Dictionary = candidates[0]
	for candidate in candidates:
		if _candidate_is_better(candidate, selected):
			selected = candidate
	var handle := TetherTargetHandle.new(
		selected["stable_id"],
		selected["generation"],
		selected["target"],
		selected["target_point"]
	)
	return {
		"resolved": true,
		"failure": &"",
		"handle": handle,
	}


func validate_handle(handle: TetherTargetHandle) -> bool:
	if not is_instance_valid(handle) or not handle.is_valid_reference():
		return false
	if not _registered.has(handle.stable_target_id):
		return false
	var entry: Dictionary = _registered[handle.stable_target_id]
	return (
		int(entry.get("generation", 0)) == handle.generation
		and entry.get("target") == handle.target
		and handle.target.get_instance_id() == handle.runtime_instance_id
	)


func validate_line_of_sight(handle: TetherTargetHandle, origin: Vector3, actor: Node3D) -> bool:
	if not validate_handle(handle) or not _is_finite_vector(origin) or not is_instance_valid(actor):
		return false
	var target_point := _get_target_point(handle.target)
	if not _is_finite_vector(target_point):
		return false
	return _has_line_of_sight(handle.target, origin, target_point, actor)


func _get_target_point(target: Node3D) -> Vector3:
	if target.has_method("get_tether_point"):
		var point: Variant = target.call("get_tether_point")
		if point is Vector3:
			return point
	return target.global_position


func _has_line_of_sight(target: Node3D, origin: Vector3, destination: Vector3, actor: Node3D) -> bool:
	var world: World3D = actor.get_world_3d()
	if world == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, destination, visibility_collision_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var excluded: Array[RID] = []
	if actor is CollisionObject3D:
		excluded.append((actor as CollisionObject3D).get_rid())
	if target is CollisionObject3D:
		excluded.append((target as CollisionObject3D).get_rid())
	query.exclude = excluded
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _candidate_is_better(candidate: Dictionary, current: Dictionary) -> bool:
	var candidate_alignment := float(candidate.get("alignment", -1.0))
	var current_alignment := float(current.get("alignment", -1.0))
	if not is_equal_approx(candidate_alignment, current_alignment):
		return candidate_alignment > current_alignment
	var candidate_distance := float(candidate.get("distance", INF))
	var current_distance := float(current.get("distance", INF))
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance
	return String(candidate.get("stable_id", "")) < String(current.get("stable_id", ""))


func _on_target_tree_exiting(stable_target_id: StringName, generation: int) -> void:
	if not _registered.has(stable_target_id):
		return
	var entry: Dictionary = _registered[stable_target_id]
	if int(entry.get("generation", 0)) == generation:
		_registered.erase(stable_target_id)
		_generation_counters[stable_target_id] = generation + 1


func _failed(reason: StringName) -> Dictionary:
	return {"resolved": false, "failure": reason, "handle": null}


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
