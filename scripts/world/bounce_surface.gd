extends Node3D
class_name BounceSurface
## 只验证顶部接触并向 Motor 提交冲量；不直接修改玩家速度。

signal bounce_accepted(
	contact_token: StringName,
	activation_token: StringName,
	player: CharacterBody3D
)
signal bounce_rejected(contact_token: StringName, reason: StringName)

@export var seed_path: NodePath
@export var motor_path: NodePath
@export var valid_floor_body_path: NodePath
@export var bounce_impulse: Vector3 = Vector3(0.0, 13.0, 0.0)
@export_range(0.5, 1.0, 0.01) var minimum_floor_normal_dot: float = 0.82
@export_range(0.0, 2.0, 0.05) var maximum_upward_speed: float = 0.35

var _seed: ResonanceSeed
var _motor: CharacterMotor
var _valid_floor_body: PhysicsBody3D


func _ready() -> void:
	_seed = get_node_or_null(seed_path) as ResonanceSeed
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_valid_floor_body = get_node_or_null(valid_floor_body_path) as PhysicsBody3D


func get_landed_event_id() -> int:
	if not is_instance_valid(_motor):
		return 0
	return _motor.get_snapshot().landed_event_id


func is_player_body(body: Node3D) -> bool:
	return (
		is_instance_valid(_motor)
		and is_instance_valid(body)
		and _motor.get_parent() == body
	)


func try_contact(
	body: Node3D,
	contact_token: StringName,
	baseline_landed_event_id: int
) -> bool:
	if contact_token.is_empty() or not is_player_body(body):
		bounce_rejected.emit(contact_token, &"invalid_player")
		return false
	if not is_instance_valid(_seed) or not is_instance_valid(_motor):
		bounce_rejected.emit(contact_token, &"runtime_missing")
		return false

	var player := body as CharacterBody3D
	var snapshot := _motor.get_snapshot()
	if not snapshot.grounded or snapshot.landed_event_id <= baseline_landed_event_id:
		return false
	if not player.is_on_floor():
		return false
	if not is_instance_valid(_valid_floor_body):
		bounce_rejected.emit(contact_token, &"runtime_missing")
		return false
	var expected_floor_collider_id := _valid_floor_body.get_instance_id()
	if snapshot.floor_collider_id != expected_floor_collider_id:
		bounce_rejected.emit(contact_token, &"wrong_floor_collider")
		return false
	if not _has_valid_floor_contact(player, expected_floor_collider_id):
		bounce_rejected.emit(contact_token, &"wrong_floor_collider")
		return false

	var surface_up := global_basis.y.normalized()
	if player.get_floor_normal().normalized().dot(surface_up) < minimum_floor_normal_dot:
		bounce_rejected.emit(contact_token, &"not_top_contact")
		return false
	if (player.global_position - global_position).dot(surface_up) <= 0.0:
		bounce_rejected.emit(contact_token, &"below_surface")
		return false
	if player.velocity.dot(surface_up) > maximum_upward_speed:
		return false
	if not _seed.reserve_bounce_contact(contact_token):
		return false

	var world_impulse := global_basis * bounce_impulse
	if not _motor.try_apply_external_impulse(world_impulse, contact_token):
		_seed.release_bounce_reservation(contact_token)
		bounce_rejected.emit(contact_token, &"motor_rejected")
		return false

	# Reservation was acquired before Motor mutation. No await or signal callback
	# runs between these operations, so commit is guaranteed for this same token.
	if not _seed.commit_bounce_reservation(contact_token):
		push_error("BounceSurface invariant violated: a reserved seed contact failed to commit.")
		return false

	bounce_accepted.emit(contact_token, _seed.get_activation_token(), player)
	return true


func is_valid_floor_collider(collider: Object) -> bool:
	return is_instance_valid(_valid_floor_body) and collider == _valid_floor_body


func _has_valid_floor_contact(player: CharacterBody3D, expected_floor_collider_id: int) -> bool:
	var expected_floor_normal := player.get_floor_normal().normalized()
	for index in player.get_slide_collision_count():
		var collision := player.get_slide_collision(index)
		var collider := collision.get_collider()
		if not is_valid_floor_collider(collider) or collider.get_instance_id() != expected_floor_collider_id:
			continue
		if collision.get_normal().normalized().dot(expected_floor_normal) >= 0.9:
			return true
	return false
