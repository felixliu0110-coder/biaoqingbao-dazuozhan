extends RefCounted
class_name TetherTargetHandle
## Stable, generation-guarded reference for one active tether target registration.

var stable_target_id: StringName = &""
var generation: int = 0
var target: Node3D
var runtime_instance_id: int = 0
var target_point: Vector3 = Vector3.ZERO


func _init(
	p_stable_target_id: StringName = &"",
	p_generation: int = 0,
	p_target: Node3D = null,
	p_target_point: Vector3 = Vector3.ZERO
) -> void:
	stable_target_id = p_stable_target_id
	generation = p_generation
	target = p_target
	runtime_instance_id = p_target.get_instance_id() if is_instance_valid(p_target) else 0
	target_point = p_target_point


func is_valid_reference() -> bool:
	return (
		is_instance_valid(target)
		and target.is_inside_tree()
		and target.get_instance_id() == runtime_instance_id
		and not stable_target_id.is_empty()
		and generation > 0
	)


func duplicate_handle() -> TetherTargetHandle:
	return TetherTargetHandle.new(
		stable_target_id,
		generation,
		target,
		target_point
	)
