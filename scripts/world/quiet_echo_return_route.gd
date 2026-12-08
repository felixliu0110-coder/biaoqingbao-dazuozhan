extends Node3D
class_name QuietEchoReturnRoute
## A remembered lesson can be used at the original site to reveal a real return route.
## The route only appears after the player shares the quiet seed and connects the
## stale-echo / misread-applause pattern, then laughs on the anchor during the pause.

@export var player_path: NodePath
@export var expression_system_path: NodePath
@export var level_flow_path: NodePath
@export var anchor_path: NodePath
@export var pod_path: NodePath
@export var rhythm_source_path: NodePath

const ANCHOR_RADIUS := 1.55
const SHELF_CENTER := Vector3(-8.35, 0.58, -4.65)
const BRIDGE_CENTER := Vector3(-6.55, 0.24, -4.65)

var _player: CharacterBody3D
var _expressions: ExpressionSystem
var _flow: LevelFlow
var _anchor: StaticBody3D
var _pod: Node3D
var _rhythm_source: EchoForestEncounter
var _bridge: StaticBody3D
var _shelf: StaticBody3D
var _shelf_area: Area3D
var _player_inside_shelf := false
var _revealed := false
var _found := false


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_expressions = get_node_or_null(expression_system_path) as ExpressionSystem
	_flow = get_node_or_null(level_flow_path) as LevelFlow
	_anchor = get_node_or_null(anchor_path) as StaticBody3D
	_pod = get_node_or_null(pod_path) as Node3D
	_rhythm_source = get_node_or_null(rhythm_source_path) as EchoForestEncounter
	_create_route_geometry()
	if is_instance_valid(_expressions) and not _expressions.pulse_released.is_connected(_on_pulse_released):
		_expressions.pulse_released.connect(_on_pulse_released)
	if is_instance_valid(_flow) and not _flow.progress_restored.is_connected(_on_progress_restored):
		_flow.progress_restored.connect(_on_progress_restored)
	if is_instance_valid(_shelf_area) and not _shelf_area.body_entered.is_connected(_on_shelf_body_entered):
		_shelf_area.body_entered.connect(_on_shelf_body_entered)
	call_deferred("_sync_progress")


func _exit_tree() -> void:
	if is_instance_valid(_expressions) and _expressions.pulse_released.is_connected(_on_pulse_released):
		_expressions.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_flow) and _flow.progress_restored.is_connected(_on_progress_restored):
		_flow.progress_restored.disconnect(_on_progress_restored)
	if is_instance_valid(_shelf_area) and _shelf_area.body_entered.is_connected(_on_shelf_body_entered):
		_shelf_area.body_entered.disconnect(_on_shelf_body_entered)


func _create_route_geometry() -> void:
	_bridge = _make_platform("QuietReturnBridge", BRIDGE_CENTER, Vector3(2.0, 0.28, 1.55))
	_shelf = _make_platform("QuietReturnShelf", SHELF_CENTER, Vector3(2.15, 0.32, 2.0))
	_shelf_area = Area3D.new()
	_shelf_area.name = "QuietReturnLandingArea"
	_shelf_area.position = SHELF_CENTER + Vector3(0.0, 0.65, 0.0)
	_shelf_area.monitoring = false
	_shelf_area.monitorable = false
	var area_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 1.0, 1.7)
	area_shape.shape = box
	_shelf_area.add_child(area_shape)
	add_child(_shelf_area)


func _make_platform(platform_name: String, center: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = platform_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	collision.disabled = true
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.48, 0.39, 0.27, 1.0)
	material.roughness = 0.96
	mesh_instance.material_override = material
	mesh_instance.visible = false
	body.add_child(mesh_instance)
	body.visible = false
	add_child(body)
	return body


func _on_pulse_released(_token: StringName, expression_id: StringName, _sequence: int) -> void:
	if _revealed or _found or expression_id != &"laugh":
		return
	if not is_instance_valid(_player) or not is_instance_valid(_flow):
		return
	var snapshot := _flow.get_progress_snapshot()
	if (
		not snapshot.has_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED)
		or not snapshot.has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
	):
		return
	if not _is_grounded_on_anchor():
		return
	if not is_instance_valid(_rhythm_source) or not _rhythm_source.is_false_rhythm_paused():
		return
	if _flow.confirm_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_RETURN_PATH):
		_revealed = true
		_set_route_enabled(true)


func _is_grounded_on_anchor() -> bool:
	if not _player.is_on_floor() or not is_instance_valid(_anchor) or not is_instance_valid(_pod):
		return false
	var offset := _player.global_position - _pod.global_position
	if Vector2(offset.x, offset.z).length() > ANCHOR_RADIUS or absf(offset.y) > 1.35:
		return false
	for collision_index in _player.get_slide_collision_count():
		if _player.get_slide_collision(collision_index).get_collider() == _anchor:
			return true
	var capsule_shape := _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not is_instance_valid(capsule_shape) or not capsule_shape.shape is CapsuleShape3D:
		return false
	var capsule := capsule_shape.shape as CapsuleShape3D
	var ray_from := _player.global_position + Vector3.DOWN * (capsule.height * 0.5 - 0.12)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + Vector3.DOWN * 0.35)
	query.exclude = [_player.get_rid()]
	query.collision_mask = _player.collision_mask
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == _anchor


func _on_shelf_body_entered(body: Node3D) -> void:
	if body == _player:
		_player_inside_shelf = true


func _process(_delta: float) -> void:
	if not _revealed or _found or not _player_inside_shelf or not is_instance_valid(_player):
		return
	if not _player.is_on_floor():
		return
	var capsule_shape := _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not is_instance_valid(capsule_shape) or not capsule_shape.shape is CapsuleShape3D:
		return
	var capsule := capsule_shape.shape as CapsuleShape3D
	var ray_from := _player.global_position + Vector3.DOWN * (capsule.height * 0.5 - 0.12)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_from + Vector3.DOWN * 0.4)
	query.exclude = [_player.get_rid()]
	query.collision_mask = _player.collision_mask
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.get("collider") != _shelf:
		return
	if is_instance_valid(_flow) and _flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_RETURN_PATH):
		_found = true
		_player_inside_shelf = false
		_shelf_area.set_deferred("monitoring", false)
		_shelf_area.set_deferred("monitorable", false)


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_sync(snapshot)


func _sync_progress() -> void:
	if is_instance_valid(_flow):
		_sync(_flow.get_progress_snapshot())


func _sync(snapshot: ProgressSnapshot) -> void:
	_found = is_instance_valid(snapshot) and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_RETURN_PATH)
	_revealed = _found or (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_RETURN_PATH)
	)
	_set_route_enabled(_revealed)
	if is_instance_valid(_shelf_area):
		_shelf_area.set_deferred("monitoring", _revealed and not _found)
		_shelf_area.set_deferred("monitorable", _revealed and not _found)


func _set_route_enabled(enabled: bool) -> void:
	for platform in [_bridge, _shelf]:
		if not is_instance_valid(platform):
			continue
		platform.visible = enabled
		var collision := platform.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var mesh := platform.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", not enabled)
		if is_instance_valid(mesh):
			mesh.visible = enabled
	if is_instance_valid(_shelf_area):
		_shelf_area.set_deferred("monitoring", enabled and not _found)
		_shelf_area.set_deferred("monitorable", enabled and not _found)


func is_revealed() -> bool:
	return _revealed


func is_found() -> bool:
	return _found
