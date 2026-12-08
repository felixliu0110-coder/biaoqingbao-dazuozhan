extends Node
class_name DiscoveryFeedbackPresenter
## Presents newly earned discoveries without replacing the chapter instruction HUD.

@export var level_flow_path: NodePath
@export var discovery_label_path: NodePath

var _level_flow: LevelFlow
var _discovery_label: Label
var _active_tween: Tween
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_bind_scene_services()


func _enter_tree() -> void:
	if _initialized:
		_bind_scene_services()


func _exit_tree() -> void:
	_disconnect_level_flow()
	if is_instance_valid(_active_tween):
		_active_tween.kill()
		_active_tween = null


func _bind_scene_services() -> void:
	var next_flow := get_node_or_null(level_flow_path) as LevelFlow
	_discovery_label = get_node_or_null(discovery_label_path) as Label
	if next_flow != _level_flow:
		_disconnect_level_flow()
		_level_flow = next_flow
	if not is_instance_valid(_level_flow) or not is_instance_valid(_discovery_label):
		push_error("DiscoveryFeedbackPresenter requires LevelFlow and a discovery Label.")
		return
	if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
	_discovery_label.visible = false


func _disconnect_level_flow() -> void:
	if is_instance_valid(_level_flow) and _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)


func _on_milestone_confirmed(milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
	match milestone_id:
		LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED:
			_show_discovery("发现记录 · 静息回声种\n你等到了它自己的节奏。")
		LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED:
			_show_discovery("发现记录 · 根回声种\n它没有重复旧回声，而是在等你亲自来到这里。")
		LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY:
			_show_discovery("发现记录 · 旧落点\n它记住了位置，却没记住条件。")
		LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING:
			_show_discovery("发现记录 · 真正的落点\n不是记住旧位置，而是确认现在能站稳的地方。")
		LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN:
			_show_discovery("发现记录 · 相同的误读\n树林重复旧方向，营地把笑声当成喝彩。回应发生了，不代表理解发生了。")
		LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN:
			_show_discovery("发现记录 · 模仿的边界\n复制动作和位置，不等于理解当时的条件。")


func _show_discovery(message: String) -> void:
	if not is_instance_valid(_discovery_label):
		return
	if is_instance_valid(_active_tween):
		_active_tween.kill()
	_discovery_label.text = message
	_discovery_label.modulate.a = 1.0
	_discovery_label.visible = true
	_active_tween = create_tween()
	_active_tween.tween_interval(2.6)
	_active_tween.tween_property(_discovery_label, "modulate:a", 0.0, 0.4)
	_active_tween.tween_callback(func() -> void:
		if is_instance_valid(_discovery_label):
			_discovery_label.visible = false
	)
