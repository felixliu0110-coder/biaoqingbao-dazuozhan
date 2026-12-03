extends Resource
class_name ProgressSnapshot
## 可持久化的已确认进度；不包含种子飞行、蓄力等临时状态。

const CURRENT_VERSION: int = 1

@export var schema_version: int = CURRENT_VERSION
@export var checkpoint_id: StringName = &"start"
@export var checkpoint_transform: Transform3D = Transform3D.IDENTITY
@export var confirmed_milestones: PackedStringArray = PackedStringArray()
@export var revision: int = 0


func has_milestone(milestone_id: StringName) -> bool:
	return confirmed_milestones.has(String(milestone_id))


func confirm_milestone(milestone_id: StringName) -> bool:
	if milestone_id.is_empty() or has_milestone(milestone_id):
		return false
	confirmed_milestones.append(String(milestone_id))
	revision += 1
	return true


func set_checkpoint(new_checkpoint_id: StringName, transform: Transform3D) -> void:
	checkpoint_id = new_checkpoint_id
	checkpoint_transform = transform
	revision += 1


func duplicate_snapshot() -> ProgressSnapshot:
	var copy := ProgressSnapshot.new()
	copy.schema_version = schema_version
	copy.checkpoint_id = checkpoint_id
	copy.checkpoint_transform = checkpoint_transform
	copy.confirmed_milestones = confirmed_milestones.duplicate()
	copy.revision = revision
	return copy


func to_dictionary() -> Dictionary:
	var basis := checkpoint_transform.basis
	var origin := checkpoint_transform.origin
	return {
		"schema_version": schema_version,
		"checkpoint_id": String(checkpoint_id),
		"checkpoint_transform": {
			"basis_x": [basis.x.x, basis.x.y, basis.x.z],
			"basis_y": [basis.y.x, basis.y.y, basis.y.z],
			"basis_z": [basis.z.x, basis.z.y, basis.z.z],
			"origin": [origin.x, origin.y, origin.z],
		},
		"confirmed_milestones": Array(confirmed_milestones),
		"revision": revision,
	}


static func from_dictionary(data: Dictionary) -> ProgressSnapshot:
	if int(data.get("schema_version", 0)) != CURRENT_VERSION:
		return null

	var transform_data: Variant = data.get("checkpoint_transform", {})
	if not transform_data is Dictionary:
		return null

	var basis_x := _vector3_from_array(transform_data.get("basis_x", []))
	var basis_y := _vector3_from_array(transform_data.get("basis_y", []))
	var basis_z := _vector3_from_array(transform_data.get("basis_z", []))
	var origin := _vector3_from_array(transform_data.get("origin", []))
	if (
		basis_x == Vector3.ZERO
		or basis_y == Vector3.ZERO
		or basis_z == Vector3.ZERO
	):
		return null

	var snapshot := ProgressSnapshot.new()
	snapshot.schema_version = CURRENT_VERSION
	snapshot.checkpoint_id = StringName(str(data.get("checkpoint_id", "start")))
	snapshot.checkpoint_transform = Transform3D(
		Basis(basis_x, basis_y, basis_z),
		origin
	)
	snapshot.revision = maxi(0, int(data.get("revision", 0)))

	var milestones: Variant = data.get("confirmed_milestones", [])
	if not milestones is Array and not milestones is PackedStringArray:
		return null
	for milestone in milestones:
		var milestone_id := str(milestone)
		if not milestone_id.is_empty() and not snapshot.confirmed_milestones.has(milestone_id):
			snapshot.confirmed_milestones.append(milestone_id)
	return snapshot


static func _vector3_from_array(value: Variant) -> Vector3:
	if not value is Array and not value is PackedFloat32Array and not value is PackedFloat64Array:
		return Vector3.ZERO
	if value.size() != 3:
		return Vector3.ZERO
	var vector := Vector3(
		float(value[0]),
		float(value[1]),
		float(value[2])
	)
	if not is_finite(vector.x) or not is_finite(vector.y) or not is_finite(vector.z):
		return Vector3.ZERO
	return vector
