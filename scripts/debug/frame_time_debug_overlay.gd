extends Control
## Debug-only frame timing HUD. Sampling and visibility are independent.
const StatsScript = preload("res://scripts/debug/frame_time_stats.gd")
const EXPORT_PATH := "user://frame_time_retest_records.json"

var _stats: RefCounted
var _details_visible := false
var _summary_button: Button
var _details_label: Label
var _sampling_button: Button
var _scenario_select: OptionButton
var _record_button: Button
var _visibility_button: Button
var _refresh_elapsed := 0.0
var _last_overlay_cost_ms := 0.0
var _scene_name := "first_encounter_graybox"
var _scene_stage := "first_encounter"
var _scenario_id := "normal_move_stop"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(12.0, 76.0)
	_stats = StatsScript.new()
	if not OS.is_debug_build():
		visible = false
		set_process(false)
		return
	visible = false
	_build_panel()
	set_process(true)


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size = Vector2(300.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.055, 0.88)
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
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	_visibility_button = Button.new()
	_visibility_button.text = "帧时间诊断 · F3 隐藏/显示"
	_visibility_button.pressed.connect(func() -> void: visible = false)
	column.add_child(_visibility_button)
	_summary_button = Button.new()
	_summary_button.text = "FPS -- · Frame -- ms"
	_summary_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_summary_button.flat = true
	_summary_button.pressed.connect(_toggle_details)
	column.add_child(_summary_button)
	var controls := HBoxContainer.new()
	column.add_child(controls)
	_sampling_button = Button.new()
	_sampling_button.text = "开始采样"
	_sampling_button.pressed.connect(_toggle_sampling)
	controls.add_child(_sampling_button)
	var clear_button := Button.new()
	clear_button.text = "清空"
	clear_button.pressed.connect(_clear_stats)
	controls.add_child(clear_button)
	var restart_button := Button.new()
	restart_button.text = "重新采样"
	restart_button.pressed.connect(_restart_sampling)
	controls.add_child(restart_button)
	_scenario_select = OptionButton.new()
	for scenario_id in StatsScript.SCENARIOS:
		_scenario_select.add_item(str(StatsScript.SCENARIOS[scenario_id]))
		_scenario_select.set_item_metadata(_scenario_select.item_count - 1, scenario_id)
	_scenario_select.item_selected.connect(_on_scenario_selected)
	column.add_child(_scenario_select)
	var record_row := HBoxContainer.new()
	column.add_child(record_row)
	_record_button = Button.new()
	_record_button.text = "保存本场景记录"
	_record_button.pressed.connect(_save_record)
	record_row.add_child(_record_button)
	var export_button := Button.new()
	export_button.text = "导出 JSON"
	export_button.pressed.connect(_export_records)
	record_row.add_child(export_button)
	_details_label = Label.new()
	_details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details_label.add_theme_font_size_override("font_size", 11)
	_details_label.text = "尚未开始采样"
	column.add_child(_details_label)
	_details_label.visible = false


func _process(delta: float) -> void:
	if not OS.is_debug_build():
		return
	var started_usec := Time.get_ticks_usec()
	if bool(_stats.call("is_sampling")):
		var corrected_ms := maxf(0.0, delta * 1000.0 - _last_overlay_cost_ms)
		_stats.call("add_frame", corrected_ms)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.25:
		_refresh_elapsed = 0.0
		if visible:
			_update_labels()
	_last_overlay_cost_ms = float(Time.get_ticks_usec() - started_usec) / 1000.0


func _update_labels() -> void:
	var data: Dictionary = _stats.call("snapshot")
	var fps := Engine.get_frames_per_second()
	var frame_ms := float(data.get("frame_ms_p50", 0.0))
	_summary_button.text = "FPS %d · P50 %.1f ms · n=%d" % [fps, frame_ms, int(data.get("sample_count", 0))]
	if _details_visible:
		var process_ms := maxf(0.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 - _last_overlay_cost_ms)
		var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_details_label.text = _format_snapshot(data, process_ms, physics_ms)


func _format_snapshot(data: Dictionary, process_ms: float, physics_ms: float) -> String:
	return "场景 %s / 阶段 %s\n采样 %.1fs · 样本 %d · %s\n1%% Low %.1f FPS · P50/P95/P99 %.2f / %.2f / %.2f ms\n最大 %.2f ms\n>16.7ms %d (%.1f%%) · >33.3ms %d (%.1f%%)\nProcess %.2f ms · Physics %.2f ms\n温度 %s → %s\n开始 %s · 结束 %s" % [
		str(data.get("scene_name", "")), str(data.get("scene_stage", "")),
		float(data.get("duration_seconds", 0.0)), int(data.get("sample_count", 0)),
		"采样中" if bool(data.get("sampling", false)) else "已暂停",
		float(data.get("fps_1_percent_low", 0.0)), float(data.get("frame_ms_p50", 0.0)),
		float(data.get("frame_ms_p95", 0.0)), float(data.get("frame_ms_p99", 0.0)),
		float(data.get("frame_ms_max", 0.0)), int(data.get("over_16_7ms_count", 0)),
		float(data.get("over_16_7ms_ratio", 0.0)) * 100.0, int(data.get("over_33_3ms_count", 0)),
		float(data.get("over_33_3ms_ratio", 0.0)) * 100.0, process_ms, physics_ms,
		str(data.get("temperature_start", "N/A")), str(data.get("temperature_end", "N/A")),
		str(data.get("started_at", "N/A")), str(data.get("ended_at", "N/A"))
	]


func _toggle_sampling() -> void:
	var data: Dictionary = _stats.call("snapshot")
	if bool(data.get("sampling", false)):
		_stats.call("stop", "N/A")
	else:
		_stats.call("start", _scene_name, _scene_stage, _scenario_id, "N/A")
	_update_labels()
	_sampling_button.text = "暂停采样" if bool((_stats.call("snapshot") as Dictionary).get("sampling", false)) else "开始采样"


func _restart_sampling() -> void:
	_stats.call("start", _scene_name, _scene_stage, _scenario_id, "N/A")
	_sampling_button.text = "暂停采样"
	_update_labels()


func _clear_stats() -> void:
	_stats.call("clear")
	_sampling_button.text = "开始采样"
	_update_labels()


func _on_scenario_selected(index: int) -> void:
	var was_sampling := bool(_stats.call("is_sampling"))
	var previous: Dictionary = _stats.call("snapshot")
	if int(previous.get("sample_count", 0)) > 0:
		_stats.call("stop", "N/A")
		_stats.call("save_scenario_record")
	_scenario_id = str(_scenario_select.get_item_metadata(index))
	_scene_stage = _scenario_id
	if was_sampling:
		_stats.call("start", _scene_name, _scene_stage, _scenario_id, "N/A")
	_update_labels()


func _save_record() -> void:
	_stats.call("stop", "N/A")
	var current: Dictionary = _stats.call("snapshot")
	var record: Dictionary = {}
	if int(current.get("sample_count", 0)) > 0:
		record = _stats.call("save_scenario_record")
	_sampling_button.text = "开始采样"
	_details_label.text = "已保存场景记录：%s" % str(record.get("scenario_name", "无有效样本"))
	_update_labels()


func _export_records() -> void:
	var json := str(_stats.call("export_json"))
	var file := FileAccess.open(EXPORT_PATH, FileAccess.WRITE)
	if is_instance_valid(file):
		file.store_string(json)
		file.close()
		DisplayServer.clipboard_set(json)
		_details_label.text = "已导出 %s，并复制 JSON 到剪贴板" % EXPORT_PATH
	else:
		_details_label.text = "导出失败：无法写入 %s" % EXPORT_PATH


func _toggle_details() -> void:
	_details_visible = not _details_visible
	_details_label.visible = _details_visible
	_update_labels()
