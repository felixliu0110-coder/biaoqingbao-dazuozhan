extends Control
class_name TouchControls

signal expression_selection_requested(expression_id: StringName)

const MIN_BUTTON_SIDE: float = 64.0
const BASE_BUTTON_SIDE: float = 100.0
const MIN_UI_SCALE: float = MIN_BUTTON_SIDE / BASE_BUTTON_SIDE
## Visual HUD and independent touch regions. InputAdapter owns pointer capture.

@export var adapter_path: NodePath
@export var router_path: NodePath
@export var expression_system_path: NodePath

var _adapter: InputAdapter
var _router: InputRouter
var _expression_system: ExpressionSystem
var _move_zone: Control
var _look_zone: Control
var _jump_zone: Control
var _release_zone: Control
var _expression_entry_button: Button
var _laugh_option_button: Control
var _skeptic_option_button: Control
var _laugh_region_id: int = 0
var _skeptic_region_id: int = 0
var _tether_zone: Control
var _interact_zone: Control
var _release_region_id: int = 0
var _tether_region_id: int = 0
var _interact_region_id: int = 0
var _expression_menu_open: bool = false
var _tether_mode: bool = false
var _tether_active: bool = false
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
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	if not is_instance_valid(_adapter) or not is_instance_valid(_router):
		push_error("TouchControls: InputAdapter or InputRouter path is invalid.")
		return

	_move_zone = _create_region("MoveZone")
	_look_zone = _create_region("LookZone")
	_jump_zone = _create_region("JumpButton")
	_release_zone = _create_region("ReleaseButton")
	_tether_zone = _create_region("TetherButton")
	_tether_zone.visible = false
	_interact_zone = _create_region("InteractButton")
	_interact_zone.visible = false

	_expression_entry_button = _create_expression_button("ExpressionEntryButton")
	_expression_entry_button.visible = false
	_release_zone.visible = false
	_laugh_option_button = _create_region("LaughButton")
	_skeptic_option_button = _create_region("SkepticButton")

	expression_selection_requested.connect(_on_expression_selection_requested)
	_expression_entry_button.pressed.connect(_on_expression_entry_pressed)

	_adapter.register_region(InputIntent.Action.MOVE, _move_zone, 10, false, true, 1.0)
	_adapter.register_region(InputIntent.Action.LOOK, _look_zone, 0)
	_adapter.register_region(InputIntent.Action.JUMP, _jump_zone, 30)
	_laugh_region_id = _adapter.register_region(
		InputIntent.Action.EXPRESSION, _laugh_option_button, 35, false, false, 0.0,
		Callable(self, "_on_laugh_begin_guard")
	)
	_skeptic_region_id = _adapter.register_region(
		InputIntent.Action.EXPRESSION, _skeptic_option_button, 35, false, false, 0.0,
		Callable(self, "_on_skeptic_begin_guard")
	)

	_router.move_intent_changed.connect(_on_move_intent_changed)
	_adapter.move_pointer_visual_changed.connect(_on_move_pointer_visual_changed)
	call_deferred("_layout_regions")
	_sync_expression_controls()


func _exit_tree() -> void:
	if is_instance_valid(_adapter):
		if _tether_region_id > 0:
			_adapter.unregister_region(_tether_region_id)
		if _interact_region_id > 0:
			_adapter.unregister_region(_interact_region_id)
		if _laugh_region_id > 0:
			_adapter.unregister_region(_laugh_region_id)
		if _skeptic_region_id > 0:
			_adapter.unregister_region(_skeptic_region_id)
	if is_instance_valid(_router) and _router.move_intent_changed.is_connected(_on_move_intent_changed):
		_router.move_intent_changed.disconnect(_on_move_intent_changed)
	if is_instance_valid(_adapter) and _adapter.move_pointer_visual_changed.is_connected(_on_move_pointer_visual_changed):
		_adapter.move_pointer_visual_changed.disconnect(_on_move_pointer_visual_changed)
	if is_instance_valid(_expression_entry_button) and _expression_entry_button.pressed.is_connected(_on_expression_entry_pressed):
		_expression_entry_button.pressed.disconnect(_on_expression_entry_pressed)
	if expression_selection_requested.is_connected(_on_expression_selection_requested):
		expression_selection_requested.disconnect(_on_expression_selection_requested)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		call_deferred("_layout_regions")


## Legacy host API: TETHER is registered independently and never replaces EXPRESSION.
func set_tether_mode(enabled: bool) -> void:
	if _tether_mode == enabled:
		return
	_tether_mode = enabled
	_tether_active = false
	if not is_instance_valid(_adapter) or not is_instance_valid(_tether_zone):
		return
	if enabled:
		_tether_zone.visible = true
		_tether_region_id = _adapter.register_region(InputIntent.Action.TETHER, _tether_zone, 36)
	else:
		if _tether_region_id > 0:
			_adapter.unregister_region(_tether_region_id)
			_tether_region_id = 0
		_tether_zone.visible = false
	queue_redraw()


## Legacy host API: only the TETHER button's own label/state changes.
func set_tether_active(active: bool) -> void:
	_tether_active = active and _tether_mode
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


func _create_expression_button(button_name: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = ""
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(button)
	return button


func _on_expression_entry_pressed() -> void:
	_expression_menu_open = not _expression_menu_open
	_sync_expression_controls()
	queue_redraw()


func _on_laugh_option_pressed() -> void:
	_request_expression_selection(ExpressionIds.LAUGH)


func _on_skeptic_option_pressed() -> void:
	_request_expression_selection(ExpressionIds.SKEPTIC)


func _request_expression_selection(expression_id: StringName) -> void:
	expression_selection_requested.emit(expression_id)
	_expression_menu_open = false
	_sync_expression_controls()
	queue_redraw()


func _on_expression_selection_requested(expression_id: StringName) -> void:
	if is_instance_valid(_adapter):
		_adapter.request_expression_selection(expression_id)


func _on_laugh_begin_guard() -> bool:
	_request_expression_selection(ExpressionIds.LAUGH)
	return true


func _on_skeptic_begin_guard() -> bool:
	_request_expression_selection(ExpressionIds.SKEPTIC)
	return true


func _sync_expression_controls() -> void:
	if not is_instance_valid(_expression_entry_button):
		return
	# Direct actions: laugh and skeptic are always visible and fire on tap.
	# The old entry/menu/release steps stay hidden.
	_expression_entry_button.visible = false
	_release_zone.visible = false
	_laugh_option_button.visible = true
	_skeptic_option_button.visible = true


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

	_ui_scale = clampf(minf(layout_rect.size.x / 390.0, layout_rect.size.y / 844.0), MIN_UI_SCALE, 1.35)
	var margin := 28.0 * _ui_scale
	var button_side := maxf(MIN_BUTTON_SIDE, BASE_BUTTON_SIDE * _ui_scale)
	var button_gap := 15.0 * _ui_scale
	_move_radius = 76.0 * _ui_scale
	var safe_origin := layout_rect.position
	var safe_size := layout_rect.size

	_move_zone.position = safe_origin + Vector2(margin + _move_radius, safe_size.y * 0.48)
	_move_zone.size = Vector2(
		maxf(1.0, safe_size.x * 0.42 - _move_radius * 2.0 - margin * 2.0),
		maxf(1.0, safe_size.y * 0.52 - _move_radius - margin)
	)

	# Action cluster anchored to the bottom-right thumb rest position:
	# JUMP is the largest target in the corner, RELEASE and the expression
	# entry arc up-left from it, TETHER takes the reserved slot above
	# RELEASE, and contextual INTERACT sits left of the expression entry.
	# Touch rectangles never overlap each other or the LOOK strip above.
	var half := button_side * 0.5
	var jump_side := button_side * 1.2
	var jump_half := jump_side * 0.5
	var jump_center := Vector2(
		safe_origin.x + safe_size.x - margin - jump_half,
		safe_origin.y + safe_size.y - margin - jump_half
	)
	var release_center := jump_center + Vector2(
		-(jump_half + button_gap + half), -button_side * 0.25
	)
	var expression_center := release_center + Vector2(
		-(button_side + button_gap) * 0.92, -(button_side + button_gap) * 0.92
	)
	var tether_center := release_center + Vector2(0.0, -(button_side + button_gap))
	var interact_center := expression_center + Vector2(-(button_side + button_gap), 0.0)
	# LOOK occupies a dedicated upper-right strip whose bottom edge stops
	# above the action cluster, so the two are geometrically disjoint, not
	# merely separated by hit-test priority. On short screens the strip
	# shrinks instead of letting buttons overlap it.
	var cluster_top := minf(expression_center.y, tether_center.y) - half
	var look_height := clampf(
		cluster_top - button_gap - safe_origin.y,
		safe_size.y * 0.30,
		safe_size.y * 0.49
	)
	_look_zone.position = safe_origin + Vector2(safe_size.x * 0.42, 0.0)
	_look_zone.size = Vector2(safe_size.x * 0.58, look_height)
	_jump_zone.position = jump_center - Vector2.ONE * jump_half
	_jump_zone.size = Vector2.ONE * jump_side
	_release_zone.position = release_center - Vector2.ONE * half
	_release_zone.size = Vector2.ONE * button_side
	_expression_entry_button.position = expression_center - Vector2.ONE * half
	_expression_entry_button.size = Vector2.ONE * button_side
	_laugh_option_button.position = expression_center - Vector2.ONE * half
	_laugh_option_button.size = Vector2.ONE * button_side
	_skeptic_option_button.position = release_center - Vector2.ONE * half
	_skeptic_option_button.size = Vector2.ONE * button_side
	_tether_zone.position = tether_center - Vector2.ONE * half
	_tether_zone.size = Vector2.ONE * button_side
	_interact_zone.position = interact_center - Vector2.ONE * half
	_interact_zone.size = Vector2.ONE * button_side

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
	_draw_button(_jump_zone, "跳跃", false)
	var laugh_selected := (
		is_instance_valid(_expression_system)
		and _expression_system.equipped_expression_id == ExpressionIds.LAUGH
	)
	var skeptic_selected := (
		is_instance_valid(_expression_system)
		and _expression_system.equipped_expression_id == ExpressionIds.SKEPTIC
	)
	_draw_button(_laugh_option_button, "欢笑", laugh_selected)
	_draw_button(_skeptic_option_button, "质疑", skeptic_selected)
	if _tether_mode:
		_draw_button(_tether_zone, "断开" if _tether_active else "牵念", _tether_active)
	if _interact_available:
		_draw_button(_interact_zone, _interact_label, false)


func _draw_button(region: Control, label: String, selected: bool) -> void:
	if not is_instance_valid(region) or not region.visible:
		return
	var center := region.position + region.size * 0.5
	var radius := minf(region.size.x, region.size.y) * 0.42
	var fill := Color(0.18, 0.30, 0.25, 0.78) if selected else Color(0.08, 0.10, 0.12, 0.48)
	var stroke := Color(0.92, 0.82, 0.48, 0.95) if selected else Color(0.96, 0.93, 0.85, 0.72)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 48, stroke, 3.0 if selected else 2.0, true)
	var font := get_theme_default_font()
	if font == null:
		return
	var font_size := maxi(14, int(19.0 * _ui_scale))
	draw_string(font, center + Vector2(-radius * 0.9, font_size * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 1.8, font_size, Color(1.0, 0.98, 0.92, 0.96))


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
