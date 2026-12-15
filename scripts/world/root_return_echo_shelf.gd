extends Node3D
class_name RootReturnEchoShelf
## The return branch only answers a laugh released while physically grounded
## on the first descending root step. The response exposes real walkable roots.

@export var player_path: NodePath
@export var expression_system_path: NodePath
@export var level_flow_path: NodePath
@export var anchor_path: NodePath
@export var bridge_path: NodePath
@export var shelf_path: NodePath
@export var pickup_area_path: NodePath

var _player: CharacterBody3D
var _expressions: ExpressionSystem
var _flow: LevelFlow
var _anchor: StaticBody3D
var _bridge: StaticBody3D
var _shelf: StaticBody3D
var _pickup_area: Area3D
var _revealed := false
var _found := false

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_expressions = get_node_or_null(expression_system_path) as ExpressionSystem
	_flow = get_node_or_null(level_flow_path) as LevelFlow
	_anchor = get_node_or_null(anchor_path) as StaticBody3D
	_bridge = get_node_or_null(bridge_path) as StaticBody3D
	_shelf = get_node_or_null(shelf_path) as StaticBody3D
	_pickup_area = get_node_or_null(pickup_area_path) as Area3D
	if not is_instance_valid(_bridge) or not is_instance_valid(_shelf) or not is_instance_valid(_pickup_area):
		push_error("RootReturnEchoShelf: authored return shelf nodes are missing.")
		return
	if is_instance_valid(_expressions) and not _expressions.pulse_released.is_connected(_on_pulse_released):
		_expressions.pulse_released.connect(_on_pulse_released)
	if is_instance_valid(_flow):
		if not _flow.progress_restored.is_connected(_on_progress_restored):
			_flow.progress_restored.connect(_on_progress_restored)
		if not _pickup_area.body_entered.is_connected(_on_pickup_body_entered):
			_pickup_area.body_entered.connect(_on_pickup_body_entered)
	call_deferred("_sync_current_progress")

func _exit_tree() -> void:
	if is_instance_valid(_expressions) and _expressions.pulse_released.is_connected(_on_pulse_released):
		_expressions.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_flow):
		if _flow.progress_restored.is_connected(_on_progress_restored):
			_flow.progress_restored.disconnect(_on_progress_restored)
		if is_instance_valid(_pickup_area) and _pickup_area.body_entered.is_connected(_on_pickup_body_entered):
			_pickup_area.body_entered.disconnect(_on_pickup_body_entered)

func _sync_current_progress() -> void:
	if is_instance_valid(_flow):
		_sync(_flow.get_progress_snapshot())

func _on_pulse_released(_token: StringName, expression_id: StringName, _sequence: int, _actor_id: String) -> void:
	if _revealed or _found or expression_id != &"laugh":
		return
	if not is_instance_valid(_player) or not is_instance_valid(_anchor) or not is_instance_valid(_flow):
		return
	var progress := _flow.get_progress_snapshot()
	if not progress.has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED):
		return
	if not _player.is_on_floor():
		return
	var grounded_on_anchor := false
	for collision_index in _player.get_slide_collision_count():
		if _player.get_slide_collision(collision_index).get_collider() == _anchor:
			grounded_on_anchor = true
			break
	if not grounded_on_anchor:
		var player_shape := _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if is_instance_valid(player_shape) and player_shape.shape is CapsuleShape3D:
			var capsule := player_shape.shape as CapsuleShape3D
			var ray_from := _player.global_position + Vector3.DOWN * (capsule.height * 0.5 - 0.12)
			var ray_to := ray_from + Vector3.DOWN * 0.35
			var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
			query.exclude = [_player.get_rid()]
			query.collision_mask = _player.collision_mask
			var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
			grounded_on_anchor = not hit.is_empty() and hit.get("collider") == _anchor
	if not grounded_on_anchor:
		return
	var offset := _player.global_position - _anchor.global_position
	if Vector2(offset.x, offset.z).length() > 1.35 or absf(offset.y) > 1.25:
		return
	_revealed = true
	_set_platforms(true)
	_pickup_area.set_deferred("monitoring", true)
	_pickup_area.set_deferred("monitorable", true)
	visible = true

func _on_pickup_body_entered(body: Node3D) -> void:
	if not _revealed or _found or body != _player or not is_instance_valid(_flow):
		return
	if _flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_ROOT_RETURN_ECHO):
		_found = true
		_pickup_area.set_deferred("monitoring", false)
		_pickup_area.set_deferred("monitorable", false)
		var visual := get_node_or_null("SeedVisual") as MeshInstance3D
		if is_instance_valid(visual):
			visual.visible = false

func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_sync(snapshot)

func _sync(snapshot: ProgressSnapshot) -> void:
	_found = is_instance_valid(snapshot) and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_RETURN_ECHO)
	_revealed = _found
	_set_platforms(_revealed)
	var visual := get_node_or_null("SeedVisual") as MeshInstance3D
	if is_instance_valid(visual):
		visual.visible = _revealed and not _found
	if is_instance_valid(_pickup_area):
		_pickup_area.set_deferred("monitoring", _revealed and not _found)
		_pickup_area.set_deferred("monitorable", _revealed and not _found)
	visible = _revealed

func _set_platforms(enabled: bool) -> void:
	for platform in [_bridge, _shelf]:
		if not is_instance_valid(platform):
			continue
		var collision := platform.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var visual := platform.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", not enabled)
		if is_instance_valid(visual):
			visual.visible = enabled

func is_revealed() -> bool:
	return _revealed

func is_found() -> bool:
	return _found
