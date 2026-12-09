extends Label
class_name SafeAreaHudLabel
## Keeps the top-left status text inside Android's unobscured display area.
## TouchControls remains independently positioned and routed.

@export var safe_margin: float = 22.0

var _preferred_width: float = 538.0


func _ready() -> void:
	_preferred_width = maxf(size.x, 1.0)
	var viewport := get_viewport()
	if is_instance_valid(viewport) and not viewport.size_changed.is_connected(_apply_safe_area):
		viewport.size_changed.connect(_apply_safe_area)
	call_deferred("_apply_safe_area")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_SIZE_CHANGED:
		if is_inside_tree():
			call_deferred("_apply_safe_area")


func _apply_safe_area() -> void:
	if not is_inside_tree() or not is_instance_valid(get_viewport()):
		return

	var safe_rect := Rect2(Vector2.ZERO, get_viewport_rect().size)
	if OS.get_name() == "Android":
		var physical_safe_rect := DisplayServer.get_display_safe_area()
		if physical_safe_rect.size.x > 0 and physical_safe_rect.size.y > 0:
			# DisplayServer returns physical-screen coordinates. Convert both
			# corners through the inverse viewport screen transform before using
			# them in this HUD's viewport-sized CanvasLayer.
			var screen_to_viewport := get_viewport().get_screen_transform().affine_inverse()
			var safe_start := screen_to_viewport * Vector2(physical_safe_rect.position)
			var safe_end := screen_to_viewport * Vector2(physical_safe_rect.end)
			safe_rect = Rect2(safe_start, safe_end - safe_start).abs()

	var margin := maxf(safe_margin, 0.0)
	var available_width := maxf(1.0, safe_rect.size.x - margin * 2.0)
	position = safe_rect.position + Vector2(margin, margin)
	size.x = minf(_preferred_width, available_width)
