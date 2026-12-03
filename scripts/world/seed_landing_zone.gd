extends Area3D
class_name SeedLandingZone
## 种子只有在此区域内满足接地、法线与速度阈值，才能确认有效落地。

signal seed_entered(seed: ResonanceSeed)
signal seed_exited(seed: ResonanceSeed)

@export_range(0.1, 1.0, 0.05) var minimum_floor_normal_dot: float = 0.78
@export_range(0.1, 5.0, 0.1) var maximum_horizontal_speed: float = 1.1
@export_range(0.1, 4.0, 0.1) var maximum_vertical_speed: float = 1.4
@export_range(1, 30, 1) var required_stable_ticks: int = 5

var _overlapping_seed_ids: Dictionary = {}


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_valid_landing_contact(seed: ResonanceSeed) -> bool:
	if not is_instance_valid(seed) or not _overlapping_seed_ids.has(seed.get_instance_id()):
		return false
	if not seed.is_on_floor():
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


func _on_body_entered(body: Node3D) -> void:
	if body is ResonanceSeed:
		var seed := body as ResonanceSeed
		_overlapping_seed_ids[seed.get_instance_id()] = true
		seed.notify_landing_zone_entered(self)
		seed_entered.emit(seed)


func _on_body_exited(body: Node3D) -> void:
	if body is ResonanceSeed:
		var seed := body as ResonanceSeed
		_overlapping_seed_ids.erase(seed.get_instance_id())
		seed.notify_landing_zone_exited(self)
		seed_exited.emit(seed)
