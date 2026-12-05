extends Node3D
class_name TetherConnectionPresenter
## Pure presentation consumer for the active chapter tether snapshot.
## It never resolves targets or writes gameplay state.

const NEAR_TARGET_ID: StringName = &"little_timid_near_vine"
const FAR_TARGET_ID: StringName = &"little_timid_far_vine"

var _controller: TetherSessionController
var _run_id: StringName = &""
var _session_id: StringName = &""
var _retired_session_ids: Dictionary = {}
var _last_physics_tick: int = -1
var _line_mesh: MeshInstance3D
var _target_label: Label3D
var _visible: bool = false
var _target_label_text: String = ""
var _player_endpoint: Vector3 = Vector3.ZERO
var _anchor_endpoint: Vector3 = Vector3.ZERO
var _normalized_tension: float = 0.0


func _ready() -> void:
	_build_visuals()
	_clear_visuals()


func _exit_tree() -> void:
	_clear_visuals()
	_disconnect_controller()


func bind_controller(controller: TetherSessionController) -> void:
	if controller == _controller:
		return
	_disconnect_controller()
	_controller = controller
	if is_instance_valid(_controller) and not _controller.tether_snapshot_updated.is_connected(_on_tether_snapshot_updated):
		_controller.tether_snapshot_updated.connect(_on_tether_snapshot_updated)
	_clear_visuals()


func begin_run(run_id: StringName) -> void:
	_clear_visuals()
	_retired_session_ids.clear()
	_run_id = run_id


func end_run(run_id: StringName = &"") -> void:
	if not run_id.is_empty() and run_id != _run_id:
		return
	_clear_visuals()
	_retired_session_ids.clear()
	_run_id = &""


func is_connection_visible() -> bool:
	return _visible


func get_target_label() -> String:
	return _target_label_text


func get_connection_endpoints() -> Array[Vector3]:
	return [_player_endpoint, _anchor_endpoint]


func get_last_physics_tick() -> int:
	return _last_physics_tick


func _on_tether_snapshot_updated(snapshot: TetherSnapshot) -> void:
	if not is_instance_valid(snapshot) or _run_id.is_empty():
		return
	if snapshot.context_id != _run_id or snapshot.physics_tick < _last_physics_tick:
		return
	if _retired_session_ids.has(snapshot.session_id):
		return
	if not snapshot.active:
		if not _session_id.is_empty() and snapshot.session_id == _session_id:
			_last_physics_tick = snapshot.physics_tick
			_retired_session_ids[_session_id] = true
			_clear_visuals(false)
		return
	if snapshot.validity != &"valid" or snapshot.session_id.is_empty():
		return
	if snapshot.physics_tick == _last_physics_tick and snapshot.session_id != _session_id:
		return
	if snapshot.target_id == NEAR_TARGET_ID:
		_target_label_text = "近端藤端"
	elif snapshot.target_id == FAR_TARGET_ID:
		_target_label_text = "远端藤端"
	else:
		return
	if not _is_finite_vector(snapshot.player_endpoint) or not _is_finite_vector(snapshot.anchor_endpoint):
		return
	if not is_finite(snapshot.normalized_tension) or snapshot.normalized_tension < 0.0 or snapshot.normalized_tension > 1.0:
		return
	if not _session_id.is_empty() and snapshot.session_id != _session_id:
		if snapshot.physics_tick <= _last_physics_tick:
			return
		_retired_session_ids[_session_id] = true
	_session_id = snapshot.session_id
	_last_physics_tick = snapshot.physics_tick
	_player_endpoint = snapshot.player_endpoint
	_anchor_endpoint = snapshot.anchor_endpoint
	_normalized_tension = snapshot.normalized_tension
	_visible = true
	_update_visuals()


func _build_visuals() -> void:
	if is_instance_valid(_line_mesh):
		return
	_line_mesh = MeshInstance3D.new()
	_line_mesh.name = "TetherConnectionLine"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.035
	cylinder.bottom_radius = 0.035
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	_line_mesh.mesh = cylinder
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.72, 0.88, 0.66, 0.96)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mesh.material_override = material
	add_child(_line_mesh)

	_target_label = Label3D.new()
	_target_label.name = "TetherTargetLabel"
	_target_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_label.font_size = 30
	_target_label.pixel_size = 0.006
	_target_label.modulate = Color(0.96, 0.94, 0.82, 1.0)
	_target_label.outline_size = 8
	_target_label.outline_modulate = Color(0.12, 0.16, 0.12, 0.95)
	add_child(_target_label)


func _update_visuals() -> void:
	if not is_instance_valid(_line_mesh) or not is_instance_valid(_target_label):
		return
	var offset := _anchor_endpoint - _player_endpoint
	var distance := offset.length()
	if not is_finite(distance) or distance <= 0.001:
		_clear_visuals(false)
		return
	_line_mesh.global_position = (_player_endpoint + _anchor_endpoint) * 0.5
	_line_mesh.global_basis = Basis(Quaternion(Vector3.UP, offset / distance))
	var width_scale := 0.8 + 0.7 * _normalized_tension
	_line_mesh.scale = Vector3(width_scale, distance, width_scale)
	_target_label.text = _target_label_text
	_target_label.global_position = _anchor_endpoint + Vector3.UP * 0.32
	_line_mesh.visible = true
	_target_label.visible = true


func _clear_visuals(reset_tick: bool = true) -> void:
	_visible = false
	_session_id = &""
	_target_label_text = ""
	_player_endpoint = Vector3.ZERO
	_anchor_endpoint = Vector3.ZERO
	_normalized_tension = 0.0
	if reset_tick:
		_last_physics_tick = -1
	if is_instance_valid(_line_mesh):
		_line_mesh.visible = false
	if is_instance_valid(_target_label):
		_target_label.text = ""
		_target_label.visible = false


func _disconnect_controller() -> void:
	if is_instance_valid(_controller) and _controller.tether_snapshot_updated.is_connected(_on_tether_snapshot_updated):
		_controller.tether_snapshot_updated.disconnect(_on_tether_snapshot_updated)
	_controller = null


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
