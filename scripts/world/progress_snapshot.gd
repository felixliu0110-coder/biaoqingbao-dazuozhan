extends Resource
class_name ProgressSnapshot
## 可持久化的已确认进度；不包含种子飞行、蓄力等临时状态。

const CURRENT_VERSION: int = 1
const KNOWN_MILESTONES := [
	&"met_a_xiao",
	&"a_xiao_learned_not_to_assume",
	&"observed_stale_echo",
	&"observed_applause_misread",
	&"observed_mimic_stale_copy",
	&"interrupted_mimic_copy",
	&"found_true_root_landing",
	&"answered_root_heart",
	&"connected_mimic_pattern",
	&"connected_misread_pattern",
	&"revealed_quiet_echo_seed",
	&"found_quiet_echo_seed",
	&"shared_quiet_echo_seed",
	&"a_xiao_reflected_quiet_echo_seed",
	&"observed_shared_correction",
	&"observed_reciprocal_echo",
	&"a_xiao_reflected_shared_correction",
	&"a_xiao_reflected_reciprocal_echo",
	&"seed_activated",
	&"seed_landed_valid",
	&"player_reached_high_platform",
	&"found_root_echo_seed",
	&"shared_root_echo_seed",
	&"a_xiao_reflected_root_echo_seed",
	&"found_root_return_echo",
	&"revealed_quiet_echo_return_path",
	&"found_quiet_echo_return_path",
	&"found_canopy_echo_bridge",
	&"observed_canopy_pause_signal",
]

@export var schema_version: int = CURRENT_VERSION
@export var checkpoint_id: StringName = &"start"
@export var checkpoint_transform: Transform3D = Transform3D.IDENTITY
@export var confirmed_milestones: PackedStringArray = PackedStringArray()
@export var revision: int = 0


func is_valid() -> bool:
	if (
		schema_version != CURRENT_VERSION
		or checkpoint_id.is_empty()
		or revision < 0
		or not _is_valid_transform(checkpoint_transform)
	):
		return false
	for milestone in confirmed_milestones:
		var milestone_id := StringName(milestone)
		if milestone_id.is_empty() or not KNOWN_MILESTONES.has(milestone_id):
			return false
	return true


func has_milestone(milestone_id: StringName) -> bool:
	return confirmed_milestones.has(String(milestone_id))


func confirm_milestone(milestone_id: StringName) -> bool:
	if milestone_id.is_empty() or not KNOWN_MILESTONES.has(milestone_id) or has_milestone(milestone_id):
		return false
	confirmed_milestones.append(String(milestone_id))
	revision += 1
	return true


func set_checkpoint(new_checkpoint_id: StringName, transform: Transform3D) -> void:
	if new_checkpoint_id.is_empty() or not _is_valid_transform(transform):
		return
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
	var schema_value: Variant = data.get("schema_version", null)
	if not _is_integer_number(schema_value) or int(schema_value) != CURRENT_VERSION:
		return null

	var checkpoint_value: Variant = data.get("checkpoint_id", null)
	if typeof(checkpoint_value) != TYPE_STRING or str(checkpoint_value).is_empty():
		return null

	var revision_value: Variant = data.get("revision", 0)
	if not _is_integer_number(revision_value) or int(revision_value) < 0:
		return null

	var transform_data: Variant = data.get("checkpoint_transform", {})
	if not transform_data is Dictionary:
		return null
	for vector_key in ["basis_x", "basis_y", "basis_z", "origin"]:
		if not _is_valid_vector3_array(transform_data.get(vector_key, null)):
			return null

	var basis_x := _vector3_from_array(transform_data["basis_x"])
	var basis_y := _vector3_from_array(transform_data["basis_y"])
	var basis_z := _vector3_from_array(transform_data["basis_z"])
	var origin := _vector3_from_array(transform_data["origin"])
	var basis := Basis(basis_x, basis_y, basis_z)
	var determinant := basis.determinant()
	if not is_finite(determinant) or absf(determinant) < 0.0001:
		return null

	var milestones: Variant = data.get("confirmed_milestones", [])
	if not milestones is Array and not milestones is PackedStringArray:
		return null

	var snapshot := ProgressSnapshot.new()
	snapshot.schema_version = CURRENT_VERSION
	snapshot.checkpoint_id = StringName(checkpoint_value)
	snapshot.checkpoint_transform = Transform3D(basis, origin)
	snapshot.revision = int(revision_value)

	for milestone in milestones:
		if typeof(milestone) != TYPE_STRING:
			return null
		var milestone_id := StringName(milestone)
		if milestone_id.is_empty() or not KNOWN_MILESTONES.has(milestone_id):
			return null
		if not snapshot.confirmed_milestones.has(String(milestone_id)):
			snapshot.confirmed_milestones.append(String(milestone_id))
	return snapshot if snapshot.is_valid() else null


static func _is_integer_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT or not is_finite(float(value)):
		return false
	return is_equal_approx(float(value), float(round(float(value))))


static func _is_valid_vector3_array(value: Variant) -> bool:
	if not value is Array and not value is PackedFloat32Array and not value is PackedFloat64Array:
		return false
	if value.size() != 3:
		return false
	for component in value:
		if typeof(component) != TYPE_INT and typeof(component) != TYPE_FLOAT:
			return false
		if not is_finite(float(component)):
			return false
	return true


static func _vector3_from_array(value: Variant) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))


static func _is_valid_transform(transform: Transform3D) -> bool:
	var basis := transform.basis
	var determinant := basis.determinant()
	return (
		is_finite(transform.origin.x)
		and is_finite(transform.origin.y)
		and is_finite(transform.origin.z)
		and is_finite(determinant)
		and absf(determinant) >= 0.0001
	)
