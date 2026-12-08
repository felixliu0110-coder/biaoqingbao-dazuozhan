extends Node
class_name ExperienceJournalPresenter
## A compact, optional journal of confirmed player experiences.
## It only displays facts already present in the authoritative progress snapshot.

@export var level_flow_path: NodePath
@export var hud_layer: int = 20

const JOURNAL_ENTRIES: Array[Dictionary] = [
	{"id": "met_a_xiao", "group": "生命", "title": "阿笑", "body": "在森林入口遇见了努力帮助植物的阿笑。"},
	{"id": "seed_activated", "group": "经历", "title": "种子第一次回应", "body": "你的欢笑让共振种子真正启动。"},
	{"id": "seed_landed_valid", "group": "经历", "title": "种子找到落点", "body": "种子落在有效的平台上，弹性路线由此成立。"},
	{"id": "player_reached_high_platform", "group": "地点", "title": "蘑菇高台", "body": "你亲自抵达了种子帮助开启的高处。"},
	{"id": "observed_stale_echo", "group": "经历", "title": "迟到的回声", "body": "远处的枝条重复了旧节奏，却没有再次改变真实受力。"},
	{"id": "found_quiet_echo_seed", "group": "收藏", "title": "静息回声种", "body": "你等到了假节奏停顿，发现了藏在其中的种子。"},
	{"id": "shared_quiet_echo_seed", "group": "共同经历", "title": "把发现带给阿笑", "body": "你回到阿笑身边，亲自分享了静息回声种。"},
	{"id": "revealed_quiet_echo_return_path", "group": "路线", "title": "回声留下的路", "body": "你把分享过的发现与两处误读联系起来，在旧种荚旁等到节奏停顿，再次欢笑让隐藏根桥显现。"},
	{"id": "found_quiet_echo_return_path", "group": "地点", "title": "根桥尽头", "body": "你亲自跳过新显现的根桥，并在尽头的平台上站稳。"},
	{"id": "observed_shared_correction", "group": "经历", "title": "一起修正", "body": "村民开始检查彼此看到的事实，而不是继续猜测。"},
	{"id": "observed_reciprocal_echo", "group": "经历", "title": "相互回应", "body": "回声森林的远枝回应，让你看见回应不只是复制动作。"},
	{"id": "observed_applause_misread", "group": "经历", "title": "被误读的喝彩", "body": "吓人团把你的笑声当成了喝彩。"},
	{"id": "observed_mimic_stale_copy", "group": "经历", "title": "旧落点", "body": "模仿者记住了过去的位置，却没记住当时的条件。"},
	{"id": "found_true_root_landing", "group": "地点", "title": "真正的落点", "body": "你亲自站稳在此刻有效的根台上。"},
	{"id": "interrupted_mimic_copy", "group": "经历", "title": "打断旧复制", "body": "你利用旧回声与现场条件，打断了模仿者的过时复制。"},
	{"id": "connected_misread_pattern", "group": "组合发现", "title": "相同的误读", "body": "树林重复旧方向，营地把笑声当成喝彩。回应发生了，不代表理解发生了。"},
	{"id": "connected_mimic_pattern", "group": "组合发现", "title": "模仿的边界", "body": "复制动作和位置，不等于理解当时的条件。"},
	{"id": "found_root_echo_seed", "group": "收藏", "title": "根回声种", "body": "你在古树高处找到了没有被旧回声替代的真实发现。"},
	{"id": "shared_root_echo_seed", "group": "共同经历", "title": "分享根回声种", "body": "你把古树高处的发现带回给阿笑。"},
	{"id": "found_root_return_echo", "group": "收藏", "title": "回程的另一条路", "body": "你在回程根台上亲自触发并找到隐藏侧支。"},
	{"id": "answered_root_heart", "group": "经历", "title": "回答古树之心", "body": "你完成了与古树之心的真实互动，出口路线因此开放。"},
	{"id": "observed_canopy_pause_signal", "group": "发现", "title": "树冠的停顿", "body": "你在高处等到两片叶子同时静下来，发现回声也会用沉默传递条件。"}
]

var _level_flow: LevelFlow
var _canvas: CanvasLayer
var _open_button: Button
var _panel: PanelContainer
var _count_label: Label
var _entries_box: VBoxContainer
var _entry_ids: Array[StringName] = []
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_build_journal_ui()
	_bind_level_flow()


func _enter_tree() -> void:
	if _initialized:
		_bind_level_flow()


func _exit_tree() -> void:
	_disconnect_level_flow()


func _build_journal_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "ExperienceJournalLayer"
	_canvas.layer = hud_layer
	add_child(_canvas)

	_open_button = Button.new()
	_open_button.name = "OpenJournalButton"
	_open_button.text = "表情簿 0"
	_open_button.tooltip_text = "回看已经亲自经历的事情"
	_open_button.anchor_left = 1.0
	_open_button.anchor_right = 1.0
	_open_button.offset_left = -142.0
	_open_button.offset_right = -18.0
	_open_button.offset_top = 18.0
	_open_button.offset_bottom = 62.0
	_open_button.pressed.connect(_toggle_journal)
	_canvas.add_child(_open_button)

	_panel = PanelContainer.new()
	_panel.name = "ExperienceJournalPanel"
	_panel.anchor_left = 0.12
	_panel.anchor_top = 0.12
	_panel.anchor_right = 0.88
	_panel.anchor_bottom = 0.88
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.105, 0.12, 0.105, 0.97)
	panel_style.border_color = Color(0.72, 0.63, 0.43, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 18.0
	panel_style.content_margin_right = 18.0
	panel_style.content_margin_top = 14.0
	panel_style.content_margin_bottom = 14.0
	_panel.add_theme_stylebox_override("panel", panel_style)
	_canvas.add_child(_panel)

	var column := VBoxContainer.new()
	column.name = "JournalColumn"
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)

	var header := HBoxContainer.new()
	header.name = "JournalHeader"
	column.add_child(header)
	var title := Label.new()
	title.text = "表情簿 · 旅途留下的记录"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	header.add_child(title)
	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "收起"
	close_button.pressed.connect(_close_journal)
	header.add_child(close_button)

	_count_label = Label.new()
	_count_label.text = "还没有新的记录。去森林里看看吧。"
	_count_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_count_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_entries_box = VBoxContainer.new()
	_entries_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_entries_box)


func _bind_level_flow() -> void:
	var next_flow := get_node_or_null(level_flow_path) as LevelFlow
	if next_flow != _level_flow:
		_disconnect_level_flow()
		_level_flow = next_flow
	if not is_instance_valid(_level_flow):
		return
	if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)
	_refresh_from_snapshot(_level_flow.get_progress_snapshot())


func _disconnect_level_flow() -> void:
	if not is_instance_valid(_level_flow):
		return
	if _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)
	if _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.disconnect(_on_progress_restored)


func _on_milestone_confirmed(_milestone_id: StringName, snapshot: ProgressSnapshot) -> void:
	_refresh_from_snapshot(snapshot)


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_refresh_from_snapshot(snapshot)


func _refresh_from_snapshot(snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(snapshot):
		return
	_entry_ids.clear()
	for entry in JOURNAL_ENTRIES:
		var entry_id := StringName(entry["id"])
		if snapshot.has_milestone(entry_id):
			_entry_ids.append(entry_id)
	if is_instance_valid(_open_button):
		_open_button.text = "表情簿 %d" % _entry_ids.size()
	if is_instance_valid(_count_label):
		_count_label.text = "已经留下 %d 段经历。这里只记录你亲自确认过的事实。" % _entry_ids.size()
	_render_entries()


func _render_entries() -> void:
	if not is_instance_valid(_entries_box):
		return
	for child in _entries_box.get_children():
		child.queue_free()
	for entry in JOURNAL_ENTRIES:
		var entry_id := StringName(entry["id"])
		if not _entry_ids.has(entry_id):
			continue
		var card := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.19, 0.205, 0.17, 0.92)
		style.set_corner_radius_all(7)
		style.content_margin_left = 12.0
		style.content_margin_right = 12.0
		style.content_margin_top = 8.0
		style.content_margin_bottom = 8.0
		card.add_theme_stylebox_override("panel", style)
		_entries_box.add_child(card)
		var copy := VBoxContainer.new()
		copy.add_theme_constant_override("separation", 3)
		card.add_child(copy)
		var heading := Label.new()
		heading.text = "%s  ·  %s" % [entry["group"], entry["title"]]
		heading.add_theme_color_override("font_color", Color(0.96, 0.84, 0.61))
		heading.add_theme_font_size_override("font_size", 17)
		copy.add_child(heading)
		var detail := Label.new()
		detail.text = str(entry["body"])
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_theme_color_override("font_color", Color(0.91, 0.91, 0.84))
		copy.add_child(detail)


func _toggle_journal() -> void:
	if not is_instance_valid(_panel):
		return
	_panel.visible = not _panel.visible


func _close_journal() -> void:
	if is_instance_valid(_panel):
		_panel.visible = false


func is_journal_open() -> bool:
	return is_instance_valid(_panel) and _panel.visible


func get_entry_ids() -> Array[StringName]:
	return _entry_ids.duplicate()
