extends Control
class_name TouchControls
## Visual-only HUD regions. InputAdapter owns all touch capture and routing.

@export var adapter_path: NodePath
@export var router_path: NodePath

var _adapter: InputAdapter
var _router: InputRouter
var _move_zone: Control
var _look_zone: Control
var _jump_zone: Control
var _expression_zone: Control
var _ability_region_id: int = 0
var _ability_action: int = InputIntent.Action.EXPRESSION
var _ability_label: String = "欢笑"
var _tether_active: bool = false
var _interact_zone: Control
var _interact_region_id: int = 0
var _interact_available: bool = false
var _interact_label: String = "交互"
var _move_vector: Vector2 = Vector2.ZERO
var _move_center: Vector2 = Vector2.ZERO
var _move_visible: bool = false
var _move_radius: float = 0.0
var _ui_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_adapter = get_node_or_null(adapter_path) as InputAdapter
	_router = get_node_or_null(router_path) as InputRouter
	if not is_instance_valid(_adapter) or not is_instance_valid(_router):
		push_error("TouchControls: InputAdapter or InputRouter path is invalid.")
		return

	_move_zone = _create_region("MoveZone")
	_look_zone = _create_region("LookZone")
	_jump_zone = _create_region("JumpButton")
	_expression_zone = _create_region("ExpressionButton")
	_interact_zone = _create_region("InteractButton")
	_interact_zone.visible = false

	_adapter.register_region(InputIntent.Action.MOVE, _move_zone, 10, false, true, 1.0)
	_adapter.register_region(InputIntent.Action.LOOK, _look_zone, 0)
	_adapter.register_region(InputIntent.Action.JUMP, _jump_zone, 30)
	_ability_region_id = _adapter.register_region(_ability_action, _expression_zone, 30)
	_router.move_intent_changed.connect(_on_move_intent_changed)
	_adapter.move_pointer_visual_changed.connect(_on_move_pointer_visual_changed)
	call_deferred("_layout_regions")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		call_deferred("_layout_regions")



## Switch the shared ability button. unregister_region cancels any active pointer first.
func set_tether_mode(enabled: bool) -> void:
	var next_action := InputIntent.Action.TETHER if enabled else InputIntent.Action.EXPRESSION
	if _ability_action == next_action:
		return
	if is_instance_valid(_adapter) and _ability_region_id > 0:
		_adapter.unregister_region(_ability_region_id)
		_ability_region_id = 0
	_ability_action = next_action
	_tether_active = false
	_ability_label = "牵念" if enabled else "欢笑"
	if is_instance_valid(_adapter) and is_instance_valid(_expression_zone):
		_ability_region_id = _adapter.register_region(_ability_action, _expression_zone, 30)
	queue_redraw()


func set_tether_active(active: bool) -> void:
	_tether_active = active and _ability_action == InputIntent.Action.TETHER
	_ability_label = "断开" if _tether_active else ("牵念" if _ability_action == InputIntent.Action.TETHER else "欢笑")
	queue_redraw()


func set_interaction_label(label: String) -> void:
	_interact_label = label if not label.is_empty() else "交互"
	queue_redraw()


func set_interact_available(available: bool) -> void:
	if _interact_available == available:
		return
	_interact_available = available
	if not is_instance_valid(_adapter) or not is_instance_valid(_interact_zone):
		return
	if _interact_available:
		_interact_zone.visible = true
		_interact_region_id = _adapter.register_region(InputIntent.Action.INTERACT, _interact_zone, 40)
	else:
		if _interact_region_id > 0:
			_adapter.unregister_region(_interact_region_id)
			_interact_region_id = 0
		_interact_zone.visible = false
	queue_redraw()


func _create_region(region_name: String) -> Control:
	var region := Control.new()
	region.name = region_name
	region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region.focus_mode = Control.FOCUS_NONE
	add_child(region)
	return region


func _layout_regions(safe_rect_override: Rect2 = Rect2()) -> void:
	if not is_instance_valid(_move_zone) or size.x <= 0.0 or size.y <= 0.0:
		return

	var layout_rect := safe_rect_override
	if layout_rect.size.x <= 0.0 or layout_rect.size.y <= 0.0:
		layout_rect = Rect2(Vector2.ZERO, size)
		if OS.get_name() == "Android":
			var viewport := get_viewport()
			var physical_safe_rect := DisplayServer.get_display_safe_area()
			if is_instance_valid(viewport) and physical_safe_rect.size.x > 0 and physical_safe_rect.size.y > 0:
				var screen_to_viewport := viewport.get_screen_transform().affine_inverse()
				var safe_start := screen_to_viewport * Vector2(physical_safe_rect.position)
				var safe_end := screen_to_viewport * Vector2(physical_safe_rect.end)
				var safe_viewport_rect := Rect2(safe_start, safe_end - safe_start).abs()
				var viewport_to_local := get_global_transform_with_canvas().affine_inverse()
				var local_start := viewport_to_local * safe_viewport_rect.position
				var local_end := viewport_to_local * safe_viewport_rect.end
				layout_rect = Rect2(local_start, local_end - local_start).abs()

	layout_rect = layout_rect.intersection(Rect2(Vector2.ZERO, size))
	if layout_rect.size.x <= 0.0 or layout_rect.size.y <= 0.0:
		layout_rect = Rect2(Vector2.ZERO, size)

	_ui_scale = clampf(minf(layout_rect.size.x / 390.0, layout_rect.size.y / 844.0), 0.78, 1.35)
	var margin := 28.0 * _ui_scale
	var button_side := 112.0 * _ui_scale
	var button_gap := 18.0 * _ui_scale
	var button_lift := 0.0 * _ui_scale
	_move_radius = 76.0 * _ui_scale
	var safe_origin := layout_rect.position
	var safe_size := layout_rect.size

	# MOVE may begin anywhere in the inset lower-left quadrant; the joystick itself
	# appears at that touch's origin and remains owned by that pointer until release.
	_move_zone.position = safe_origin + Vector2(margin + _move_radius, safe_size.y * 0.48)
	_move_zone.size = Vector2(
		maxf(1.0, safe_size.x * 0.42 - _move_radius * 2.0 - margin * 2.0),
		maxf(1.0, safe_size.y * 0.52 - _move_radius - margin)
	)
	_look_zone.position = safe_origin + Vector2(safe_size.x * 0.42, 0.0)
	_look_zone.size = Vector2(safe_size.x * 0.58, safe_size.y)
	# Keep the action cluster within comfortable right-thumb reach instead of
	# pinning it to the bottom-right corner. Both primary buttons share a raised
	# baseline; the ability button sits one button-width inward from JUMP.
	var action_center_x := safe_origin.x + safe_size.x * 0.78
	var action_center_y := safe_origin.y + safe_size.y * 0.72
	var jump_left := action_center_x - button_side * 0.5
	var jump_top := action_center_y - button_side * 0.5
	_jump_zone.position = Vector2(jump_left, jump_top)
	_jump_zone.size = Vector2(button_side, button_side)
	_expression_zone.position = Vector2(jump_left - button_side - button_gap, jump_top)
	_expression_zone.size = Vector2(button_side, button_side)
	_interact_zone.position = Vector2(jump_left, jump_top - button_side - button_gap)
	_interact_zone.size = Vector2(button_side, button_side)

	if is_instance_valid(_adapter):
		_adapter.update_region_dynamic_radius(_move_zone, _move_radius)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_move_zone):
		return
	if _move_visible:
		draw_circle(_move_center, _move_radius, Color(0.08, 0.10, 0.12, 0.28))
		draw_arc(_move_center, _move_radius, 0.0, TAU, 48, Color(0.94, 0.91, 0.82, 0.55), 2.0, true)
		draw_circle(_move_center + _move_vector * _move_radius * 0.62, _move_radius * 0.31, Color(0.95, 0.93, 0.87, 0.55))
	_draw_button(_jump_zone, "跳跃")
	_draw_button(_expression_zone, _ability_label)
	if _interact_available:
		_draw_button(_interact_zone, _interact_label)


func _draw_button(region: Control, label: String) -> void:
	if not is_instance_valid(region) or not region.visible:
		return
	var center := region.position + region.size * 0.5
	var radius := minf(region.size.x, region.size.y) * 0.47
	draw_circle(center, radius, Color(0.08, 0.10, 0.12, 0.48))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.96, 0.93, 0.85, 0.72), 2.0, true)
	var font := get_theme_default_font()
	if font == null:
		return
	var font_size := maxi(14, int(19.0 * _ui_scale))
	draw_string(font, center + Vector2(0.0, font_size * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 1.8, font_size, Color(1.0, 0.98, 0.92, 0.96))


func _on_move_intent_changed(direction: Vector2, _sequence: int) -> void:
	_move_vector = direction.limit_length(1.0)
	queue_redraw()


func _on_move_pointer_visual_changed(phase: int, center: Vector2, direction: Vector2, _pointer_id: int) -> void:
	if phase == InputIntent.Phase.BEGIN or phase == InputIntent.Phase.UPDATE:
		_move_visible = true
		_move_center = get_global_transform_with_canvas().affine_inverse() * center
		_move_vector = direction.limit_length(1.0)
	else:
		_move_visible = false
		_move_vector = Vector2.ZERO
	queue_redraw()
