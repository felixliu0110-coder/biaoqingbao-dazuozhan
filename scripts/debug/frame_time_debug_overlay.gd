extends Control
## Debug-only frame timing HUD. Presentation-only; never reads or writes gameplay state.

var _elapsed: float = 0.0
var _smoothed_frame_ms: float = 0.0
var _details_visible: bool = true
var _summary_button: Button
var _details_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(12.0, 76.0)
	if not OS.is_debug_build():
		visible = false
		set_process(false)
		return
	_build_panel()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_toggle_details()


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size = Vector2(220.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.055, 0.82)
	style.border_color = Color(0.55, 0.68, 0.72, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)

	_summary_button = Button.new()
	_summary_button.text = "FPS --  ·  Frame -- ms"
	_summary_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_summary_button.flat = true
	_summary_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_summary_button.pressed.connect(_toggle_details)
	column.add_child(_summary_button)

	_details_label = Label.new()
	_details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details_label.add_theme_font_size_override("font_size", 12)
	_details_label.text = "Process -- ms\nPhysics -- ms"
	column.add_child(_details_label)


func _process(delta: float) -> void:
	if not OS.is_debug_build() or delta <= 0.0:
		return
	var frame_ms := delta * 1000.0
	_smoothed_frame_ms = frame_ms if _smoothed_frame_ms <= 0.0 else lerpf(_smoothed_frame_ms, frame_ms, 1.0 - exp(-delta * 5.0))
	_elapsed += delta
	if _elapsed < 0.15:
		return
	_elapsed = 0.0
	_summary_button.text = "FPS %d  ·  Frame %.1f ms" % [Engine.get_frames_per_second(), _smoothed_frame_ms]
	if _details_visible:
		var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_details_label.text = "Process %.2f ms\nPhysics %.2f ms" % [process_ms, physics_ms]


func _toggle_details() -> void:
	_details_visible = not _details_visible
	_details_label.visible = _details_visible
