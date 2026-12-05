extends Node3D
class_name DirectedRouteGate
## A directed finite plane. It proves only one geometric crossing, never a complete route.

signal gate_crossed(gate_id: StringName, run_id: StringName, physics_tick: int, world_intersection: Vector3)

enum Direction {
	NEGATIVE_TO_POSITIVE,
	POSITIVE_TO_NEGATIVE
}

@export var stable_gate_id: StringName = &""
@export var allowed_direction: Direction = Direction.NEGATIVE_TO_POSITIVE
@export var half_extents: Vector2 = Vector2(1.0, 1.0)
@export_range(0.0001, 0.1, 0.0001) var plane_epsilon: float = 0.0001

var _active_run_id: StringName = &""
var _last_processed_tick: int = -1


func begin_run(run_id: StringName) -> bool:
	if run_id.is_empty() or stable_gate_id.is_empty():
		return false
	if _active_run_id == run_id:
		return true
	_active_run_id = run_id
	_last_processed_tick = -1
	return true


func end_run(run_id: StringName = &"") -> void:
	if not run_id.is_empty() and run_id != _active_run_id:
		return
	_active_run_id = &""
	_last_processed_tick = -1


func sample_segment(
	previous_world_position: Vector3,
	current_world_position: Vector3,
	run_id: StringName,
	physics_tick: int
) -> bool:
	if _active_run_id.is_empty() or run_id != _active_run_id:
		return false
	if physics_tick <= 0 or physics_tick <= _last_processed_tick:
		return false
	if not _is_finite_vector(previous_world_position) or not _is_finite_vector(current_world_position):
		return false
	if allowed_direction not in [Direction.NEGATIVE_TO_POSITIVE, Direction.POSITIVE_TO_NEGATIVE]:
		return false
	if not is_finite(half_extents.x) or not is_finite(half_extents.y) or half_extents.x <= 0.0 or half_extents.y <= 0.0:
		return false
	_last_processed_tick = physics_tick

	var previous_local := to_local(previous_world_position)
	var current_local := to_local(current_world_position)
	var crosses_forward := (
		previous_local.z < -plane_epsilon
		and current_local.z >= 0.0
	)
	var crosses_backward := (
		previous_local.z > plane_epsilon
		and current_local.z <= 0.0
	)
	if allowed_direction == Direction.NEGATIVE_TO_POSITIVE and not crosses_forward:
		return false
	if allowed_direction == Direction.POSITIVE_TO_NEGATIVE and not crosses_backward:
		return false

	var denominator := previous_local.z - current_local.z
	if absf(denominator) <= plane_epsilon:
		return false
	var weight := clampf(previous_local.z / denominator, 0.0, 1.0)
	var intersection_local := previous_local.lerp(current_local, weight)
	if absf(intersection_local.x) > half_extents.x:
		return false
	if absf(intersection_local.y) > half_extents.y:
		return false

	var world_intersection := to_global(intersection_local)
	gate_crossed.emit(stable_gate_id, run_id, physics_tick, world_intersection)
	return true


func get_active_run_id() -> StringName:
	return _active_run_id


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
