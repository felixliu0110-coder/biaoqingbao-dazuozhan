extends Area3D
class_name SeedLandingZone
## 种子只有在此区域内满足接地、法线与速度阈值，才能确认有效落地。

signal seed_entered(seed: Node3D)
signal seed_exited(seed: Node3D)

@export_range(0.1, 1.0, 0.05) var minimum_floor_normal_dot: float = 0.78
@export_range(0.1, 5.0, 0.1) var maximum_horizontal_speed: float = 1.1
@export_range(0.1, 4.0, 0.1) var maximum_vertical_speed: float = 1.4
@export_range(1, 30, 1) var required_stable_ticks: int = 5
@export var seed_resting_offset: Vector3 = Vector3(0.0, -0.53, 0.0)
@export var valid_floor_body_path: NodePath

var _valid_floor_body: PhysicsBody3D
var _overlapping_seed_ids: Dictionary = {}


func _ready() -> void:
	_valid_floor_body = get_node_or_null(valid_floor_body_path) as PhysicsBody3D
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_seed_resting_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, seed_resting_offset)


func is_valid_landing_contact(seed: CharacterBody3D) -> bool:
	if not is_instance_valid(seed) or not _overlapping_seed_ids.has(seed.get_instance_id()):
		return false
	if not seed.is_on_floor() or not _has_valid_floor_contact(seed):
		return false

	var zone_up := global_basis.y.normalized()
	var floor_normal := seed.get_floor_normal().normalized()
	if floor_normal.dot(zone_up) < minimum_floor_normal_dot:
		return false

	var vertical_speed := seed.velocity.dot(zone_up)
	var tangent_velocity := seed.velocity - zone_up * vertical_speed
	if tangent_velocity.length() > maximum_horizontal_speed:
		return false
	if absf(vertical_speed) > maximum_vertical_speed:
		return false
	return true


func is_valid_floor_collider(collider: Object) -> bool:
	return is_instance_valid(_valid_floor_body) and collider == _valid_floor_body


func _has_valid_floor_contact(seed: CharacterBody3D) -> bool:
	if not is_instance_valid(_valid_floor_body):
		return false
	var expected_floor_normal := seed.get_floor_normal().normalized()
	for index in seed.get_slide_collision_count():
		var collision := seed.get_slide_collision(index)
		if not is_valid_floor_collider(collision.get_collider()):
			continue
		if collision.get_normal().normalized().dot(expected_floor_normal) >= 0.9:
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("notify_landing_zone_entered"):
		_overlapping_seed_ids[body.get_instance_id()] = true
		body.call("notify_landing_zone_entered", self)
		seed_entered.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("notify_landing_zone_exited"):
		_overlapping_seed_ids.erase(body.get_instance_id())
		body.call("notify_landing_zone_exited", self)
		seed_exited.emit(body)
