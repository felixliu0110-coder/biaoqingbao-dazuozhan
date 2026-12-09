extends Node
class_name HudSafeAreaLayout
## Keeps HUD text/actions inside the platform safe area without changing touch capture.

@export var status_path: NodePath
@export var replay_path: NodePath

var _status: Control
var _replay: Control
var _viewport: Viewport


func _ready() -> void:
	_status = get_node_or_null(status_path) as Control
	_replay = get_node_or_null(replay_path) as Control
	_viewport = get_viewport()
	if not is_instance_valid(_status) or not is_instance_valid(_replay) or not is_instance_valid(_viewport):
		push_error("HudSafeAreaLayout: required HUD controls or viewport are missing.")
		set_process(false)
		return
	_viewport.size_changed.connect(_on_viewport_size_changed)
	call_deferred("_apply_platform_safe_area")


func _on_viewport_size_changed() -> void:
	call_deferred("_apply_platform_safe_area")


func _apply_platform_safe_area() -> void:
	if not is_instance_valid(_viewport):
		return
	var viewport_size := _viewport.get_visible_rect().size
	var safe_rect := Rect2(Vector2.ZERO, viewport_size)
	if OS.get_name() == "Android":
		var physical_safe_rect := DisplayServer.get_display_safe_area()
		if physical_safe_rect.size.x > 0 and physical_safe_rect.size.y > 0:
			var screen_to_viewport := _viewport.get_screen_transform().affine_inverse()
			var safe_start := screen_to_viewport * Vector2(physical_safe_rect.position)
			var safe_end := screen_to_viewport * Vector2(physical_safe_rect.end)
			safe_rect = Rect2(safe_start, safe_end - safe_start).abs()
	_apply_safe_rect(safe_rect)


func _apply_safe_rect(safe_rect: Rect2) -> void:
	if not is_instance_valid(_status) or not is_instance_valid(_replay):
		return
	var viewport_size := _viewport.get_visible_rect().size if is_instance_valid(_viewport) else Vector2.ZERO
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var bounds := Rect2(Vector2.ZERO, viewport_size)
	var usable := safe_rect.intersection(bounds)
	if usable.size.x <= 0.0 or usable.size.y <= 0.0:
		usable = bounds

	_apply_relative_anchors(_status, usable, Vector4(0.12, 0.04, 0.88, 0.18))
	_apply_relative_anchors(_replay, usable, Vector4(0.37, 0.20, 0.63, 0.29))


func _apply_relative_anchors(control: Control, safe_rect: Rect2, relative: Vector4) -> void:
	var viewport_size := _viewport.get_visible_rect().size
	control.anchor_left = (safe_rect.position.x + safe_rect.size.x * relative.x) / viewport_size.x
	control.anchor_top = (safe_rect.position.y + safe_rect.size.y * relative.y) / viewport_size.y
	control.anchor_right = (safe_rect.position.x + safe_rect.size.x * relative.z) / viewport_size.x
	control.anchor_bottom = (safe_rect.position.y + safe_rect.size.y * relative.w) / viewport_size.y
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
