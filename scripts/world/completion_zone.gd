extends Area3D
class_name CompletionZone
## 只在高台顶面有效区域内，确认玩家稳定接地后发出完成事实。

signal player_reached_high_platform(player: CharacterBody3D)

@export var motor_path: NodePath
@export var valid_floor_body_path: NodePath
@export_range(0.5, 1.0, 0.01) var minimum_floor_normal_dot: float = 0.86
@export_range(0.1, 2.0, 0.05) var maximum_horizontal_speed: float = 0.85
@export_range(0.1, 2.0, 0.05) var maximum_vertical_speed: float = 0.8
@export_range(0.0, 2.0, 0.05) var minimum_player_center_height: float = 0.25
@export var top_surface_half_extents: Vector2 = Vector2(1.2, 1.2)
@export_range(1, 60, 1) var required_stable_ticks: int = 10

var _motor: CharacterMotor
var _valid_floor_body: PhysicsBody3D
var _active_player: CharacterBody3D
var _stable_ticks: int = 0
var _completed: bool = false


func _ready() -> void:
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_valid_floor_body = get_node_or_null(valid_floor_body_path) as PhysicsBody3D
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if _completed or not is_instance_valid(_active_player) or not is_instance_valid(_motor):
		return

	var snapshot := _motor.get_snapshot()
	if not snapshot.grounded or not _active_player.is_on_floor():
		_stable_ticks = 0
		return
	if not _has_valid_floor_contact(_active_player):
		_stable_ticks = 0
		return

	if not is_player_center_over_top_surface(_active_player):
		_stable_ticks = 0
		return

	var surface_up := global_basis.y.normalized()
	var floor_normal := _active_player.get_floor_normal().normalized()
	if floor_normal.dot(surface_up) < minimum_floor_normal_dot:
		_stable_ticks = 0
		return

	if (_active_player.global_position - global_position).dot(surface_up) < minimum_player_center_height:
		_stable_ticks = 0
		return

	var vertical_speed := _active_player.velocity.dot(surface_up)
	var tangent_velocity := _active_player.velocity - surface_up * vertical_speed
	if (
		tangent_velocity.length() > maximum_horizontal_speed
		or absf(vertical_speed) > maximum_vertical_speed
	):
		_stable_ticks = 0
		return

	_stable_ticks += 1
	if _stable_ticks >= required_stable_ticks:
		_completed = true
		player_reached_high_platform.emit(_active_player)


func is_player_center_over_top_surface(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	var local_player_position := to_local(player.global_position)
	return (
		absf(local_player_position.x) <= top_surface_half_extents.x
		and absf(local_player_position.z) <= top_surface_half_extents.y
	)


func is_valid_floor_collider(collider: Object) -> bool:
	return is_instance_valid(_valid_floor_body) and collider == _valid_floor_body


func _has_valid_floor_contact(player: CharacterBody3D) -> bool:
	var expected_floor_normal := player.get_floor_normal().normalized()
	for index in player.get_slide_collision_count():
		var collision := player.get_slide_collision(index)
		if not is_valid_floor_collider(collision.get_collider()):
			continue
		if collision.get_normal().normalized().dot(expected_floor_normal) >= 0.9:
			return true
	return false


func mark_completed() -> void:
	_completed = true
	_stable_ticks = 0


func reset_completion() -> void:
	_completed = false
	_stable_ticks = 0


func is_completed() -> bool:
	return _completed


func _on_body_entered(body: Node3D) -> void:
	if not is_instance_valid(_motor) or _motor.get_parent() != body:
		return
	if body is CharacterBody3D:
		_active_player = body as CharacterBody3D
		_stable_ticks = 0


func _on_body_exited(body: Node3D) -> void:
	if body == _active_player:
		_active_player = null
		_stable_ticks = 0
