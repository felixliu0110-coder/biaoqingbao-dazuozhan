extends Node3D
class_name Checkpoint
## 检查点只提供权威重生 Transform 与稳定 ID。

@export var checkpoint_id: StringName = &"start"


func capture(snapshot: ProgressSnapshot) -> ProgressSnapshot:
	var result := snapshot.duplicate_snapshot() if is_instance_valid(snapshot) else ProgressSnapshot.new()
	result.set_checkpoint(checkpoint_id, global_transform)
	return result


func get_spawn_transform() -> Transform3D:
	return global_transform
