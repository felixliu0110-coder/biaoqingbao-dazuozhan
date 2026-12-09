extends RefCounted
class_name TargetHandle
## 仅在当前场景会话中有效的短期目标句柄；禁止持久化。

var stable_instance_id: StringName = &""
var generation: int = 0
var target: Node3D
var runtime_instance_id: int = 0
var target_point: Vector3 = Vector3.ZERO


func _init(
	p_stable_instance_id: StringName = &"",
	p_generation: int = 0,
	p_target: Node3D = null,
	p_target_point: Vector3 = Vector3.ZERO
) -> void:
	stable_instance_id = p_stable_instance_id
	generation = p_generation
	target = p_target
	runtime_instance_id = p_target.get_instance_id() if is_instance_valid(p_target) else 0
	target_point = p_target_point


func is_valid_reference() -> bool:
	return (
		is_instance_valid(target)
		and target.is_inside_tree()
		and target.get_instance_id() == runtime_instance_id
		and not stable_instance_id.is_empty()
		and generation > 0
	)


func duplicate_handle() -> TargetHandle:
	return TargetHandle.new(
		stable_instance_id,
		generation,
		target,
		target_point
	)
