extends Node
class_name TargetResolver
## 对每个 PulseToken 只执行一次只读目标查询；不调用目标的世界变更方法。

signal resolution_completed(result: TargetResolveResult)
signal resolver_diagnostic(code: StringName, details: Dictionary)

@export_flags_3d_physics var visibility_collision_mask: int = 1

var _registered: Dictionary = {}
var _generation_counters: Dictionary = {}
var _resolution_cache: Dictionary = {}


## stable_instance_id 必须由场景/玩法配置提供，不能使用容器遍历顺序。
func register_expression_target(
	target: Node3D,
	stable_instance_id: StringName
) -> int:
	if not is_instance_valid(target) or stable_instance_id.is_empty():
		return 0
	if _registered.has(stable_instance_id):
		var existing: Dictionary = _registered[stable_instance_id]
		if existing.get("target") == target:
			return int(existing.get("generation", 0))
		return 0

	var generation := int(_generation_counters.get(stable_instance_id, 0)) + 1
	_generation_counters[stable_instance_id] = generation
	var exit_callable := Callable(self, "_on_target_tree_exiting").bind(
		stable_instance_id,
		generation
	)
	_registered[stable_instance_id] = {
		"target": target,
		"generation": generation,
		"exit_callable": exit_callable,
	}
	target.tree_exiting.connect(exit_callable, CONNECT_ONE_SHOT)
	return generation


func unregister_expression_target(stable_instance_id: StringName) -> void:
	if not _registered.has(stable_instance_id):
		return
	var entry: Dictionary = _registered[stable_instance_id]
	var generation := int(entry.get("generation", 0))
	var target: Node3D = entry.get("target") as Node3D
	var exit_callable: Callable = entry.get("exit_callable", Callable())
	if is_instance_valid(target) and target.tree_exiting.is_connected(exit_callable):
		target.tree_exiting.disconnect(exit_callable)
	_registered.erase(stable_instance_id)
	_generation_counters[stable_instance_id] = generation + 1


func resolve_request(
	pulse_token: StringName,
	expression_id: StringName,
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	max_angle_degrees: float,
	actor: Node3D
) -> TargetResolveResult:
	if pulse_token.is_empty():
		return TargetResolveResult.new(
			pulse_token,
			TargetResolveResult.Outcome.FAILED,
			TargetResolveResult.FailureCode.NO_TARGET
		)

	if _resolution_cache.has(pulse_token):
		return (_resolution_cache[pulse_token] as TargetResolveResult).duplicate_result()

	var result := _resolve_uncached(
		pulse_token,
		expression_id,
		origin,
		direction,
		max_range,
		max_angle_degrees,
		actor
	)
	_remember_resolution(result)
	resolution_completed.emit(result.duplicate_result())
	return result.duplicate_result()


func validate_handle(handle: TargetHandle) -> bool:
	if not is_instance_valid(handle) or not handle.is_valid_reference():
		return false
	if not _registered.has(handle.stable_instance_id):
		return false
	var entry: Dictionary = _registered[handle.stable_instance_id]
	return (
		int(entry.get("generation", 0)) == handle.generation
		and entry.get("target") == handle.target
		and handle.target.get_instance_id() == handle.runtime_instance_id
	)


func clear_resolution_cache() -> void:
	_resolution_cache.clear()


func begin_new_session() -> void:
	# Invalidate every handle from the previous session without dropping live targets.
	_resolution_cache.clear()
	for stable_id in _registered.keys():
		var entry: Dictionary = _registered[stable_id]
		var target: Node3D = entry.get("target") as Node3D
		var previous_callable: Callable = entry.get("exit_callable", Callable())
		if not is_instance_valid(target):
			_registered.erase(stable_id)
			continue
		if target.tree_exiting.is_connected(previous_callable):
			target.tree_exiting.disconnect(previous_callable)

		var generation := int(_generation_counters.get(stable_id, 0)) + 1
		_generation_counters[stable_id] = generation
		var exit_callable := Callable(self, "_on_target_tree_exiting").bind(
			stable_id,
			generation
		)
		entry["generation"] = generation
		entry["exit_callable"] = exit_callable
		_registered[stable_id] = entry
		target.tree_exiting.connect(exit_callable, CONNECT_ONE_SHOT)


func get_cached_result(pulse_token: StringName) -> TargetResolveResult:
	if not _resolution_cache.has(pulse_token):
		return null
	return (_resolution_cache[pulse_token] as TargetResolveResult).duplicate_result()


func _resolve_uncached(
	pulse_token: StringName,
	expression_id: StringName,
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	max_angle_degrees: float,
	actor: Node3D
) -> TargetResolveResult:
	if _registered.is_empty() or not is_instance_valid(actor) or not actor.is_inside_tree():
		return _failed(pulse_token, TargetResolveResult.FailureCode.NO_TARGET)
	if not _is_finite_vector(origin) or not _is_finite_vector(direction):
		return _failed(pulse_token, TargetResolveResult.FailureCode.OUT_OF_RANGE)
	if not is_finite(max_range) or max_range <= 0.0:
		return _failed(pulse_token, TargetResolveResult.FailureCode.OUT_OF_RANGE)
	if not is_finite(max_angle_degrees) or max_angle_degrees < 0.0 or max_angle_degrees > 180.0:
		return _failed(pulse_token, TargetResolveResult.FailureCode.OUT_OF_RANGE)
	if direction.length_squared() <= 0.0001:
		return _failed(pulse_token, TargetResolveResult.FailureCode.OUT_OF_RANGE)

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
		if not target.has_method("supports_expression"):
			continue
		var supported: Variant = target.call("supports_expression", expression_id)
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

		var to_target := offset / distance
		var alignment := forward.dot(to_target)
		if alignment < minimum_dot:
			continue
		in_angle_count += 1

		if not _has_line_of_sight(target, origin, target_point, actor):
			continue
		visible_count += 1

		var busy := false
		if target.has_method("is_expression_target_busy"):
			var busy_value: Variant = target.call("is_expression_target_busy")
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
			return _failed(pulse_token, TargetResolveResult.FailureCode.UNSUPPORTED)
		if in_range_count == 0 or in_angle_count == 0:
			return _failed(pulse_token, TargetResolveResult.FailureCode.OUT_OF_RANGE)
		if visible_count == 0:
			return _failed(pulse_token, TargetResolveResult.FailureCode.OCCLUDED)
		if busy_count > 0:
			return _failed(pulse_token, TargetResolveResult.FailureCode.TARGET_BUSY)
		return _failed(pulse_token, TargetResolveResult.FailureCode.NO_TARGET)

	var selected: Dictionary = candidates[0]
	for candidate in candidates:
		if _candidate_is_better(candidate, selected):
			selected = candidate

	var target_handle := TargetHandle.new(
		selected["stable_id"],
		selected["generation"],
		selected["target"],
		selected["target_point"]
	)
	var evidence := {
		"alignment": selected["alignment"],
		"distance": selected["distance"],
		"line_of_sight": true,
		"stable_instance_id": selected["stable_id"],
		"generation": selected["generation"],
	}
	return TargetResolveResult.new(
		pulse_token,
		TargetResolveResult.Outcome.RESOLVED,
		TargetResolveResult.FailureCode.NONE,
		target_handle,
		evidence
	)


func _get_target_point(target: Node3D) -> Vector3:
	if target.has_method("get_expression_point"):
		var point: Variant = target.call("get_expression_point")
		if point is Vector3:
			return point
	return target.global_position


func _has_line_of_sight(
	target: Node3D,
	origin: Vector3,
	destination: Vector3,
	actor: Node3D
) -> bool:
	var world: World3D = actor.get_world_3d() if is_instance_valid(actor) else null
	if world == null:
		return false

	var query := PhysicsRayQueryParameters3D.create(
		origin,
		destination,
		visibility_collision_mask
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var actor_collision := actor as CollisionObject3D
	if is_instance_valid(actor_collision):
		query.exclude = [actor_collision.get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Object = hit.get("collider")
	return collider == target or (collider is Node and target.is_ancestor_of(collider))


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)


func _candidate_is_better(candidate: Dictionary, current: Dictionary) -> bool:
	var candidate_alignment: float = candidate["alignment"]
	var current_alignment: float = current["alignment"]
	if not is_equal_approx(candidate_alignment, current_alignment):
		return candidate_alignment > current_alignment

	var candidate_distance: float = candidate["distance"]
	var current_distance: float = current["distance"]
	if not is_equal_approx(candidate_distance, current_distance):
		return candidate_distance < current_distance

	return String(candidate["stable_id"]) < String(current["stable_id"])


func _failed(pulse_token: StringName, failure_code: int) -> TargetResolveResult:
	return TargetResolveResult.new(
		pulse_token,
		TargetResolveResult.Outcome.FAILED,
		failure_code
	)


func _remember_resolution(result: TargetResolveResult) -> void:
	_resolution_cache[result.pulse_token] = result.duplicate_result()
	# Pulse tokens are session-lifetime idempotency keys. Never evict them while
	# the resolver session is active; clear_resolution_cache() is the session boundary.


func _on_target_tree_exiting(stable_instance_id: StringName, generation: int) -> void:
	if not _registered.has(stable_instance_id):
		return
	var entry: Dictionary = _registered[stable_instance_id]
	if int(entry.get("generation", 0)) != generation:
		return
	_registered.erase(stable_instance_id)
	_generation_counters[stable_instance_id] = generation + 1
