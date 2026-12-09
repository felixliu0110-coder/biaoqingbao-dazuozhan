extends Node
class_name LevelCompletionPresenter
## 将 LevelFlow 的权威完成事实转换为清晰的 HUD 反馈。

@export var level_flow_path: NodePath
@export var completion_label_path: NodePath

var _level_flow: LevelFlow
var _completion_label: Label
var _default_label_text: String = ""
var _initialized: bool = false


func _ready() -> void:
	_completion_label = get_node_or_null(completion_label_path) as Label
	if is_instance_valid(_completion_label):
		_default_label_text = _completion_label.text
	_initialized = true
	_bind_scene_services()


func _enter_tree() -> void:
	# Restore subscriptions when the same presenter instance re-enters the scene.
	if _initialized:
		_bind_scene_services()


func _exit_tree() -> void:
	_disconnect_level_flow_hooks()


func _bind_scene_services() -> void:
	_completion_label = get_node_or_null(completion_label_path) as Label
	var next_level_flow := get_node_or_null(level_flow_path) as LevelFlow
	if next_level_flow != _level_flow:
		_disconnect_level_flow_hooks()
		_level_flow = next_level_flow

	if not is_instance_valid(_level_flow) or not is_instance_valid(_completion_label):
		push_error("LevelCompletionPresenter requires LevelFlow and a completion Label.")
		return

	if not _level_flow.level_completed.is_connected(_on_level_completed):
		_level_flow.level_completed.connect(_on_level_completed)
	if not _level_flow.level_completion_saved.is_connected(_on_level_completion_saved):
		_level_flow.level_completion_saved.connect(_on_level_completion_saved)
	if not _level_flow.progress_save_failed.is_connected(_on_progress_save_failed):
		_level_flow.progress_save_failed.connect(_on_progress_save_failed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)

	if _level_flow.is_level_completed():
		_show_completion()


func _disconnect_level_flow_hooks() -> void:
	if not is_instance_valid(_level_flow):
		return
	if _level_flow.level_completed.is_connected(_on_level_completed):
		_level_flow.level_completed.disconnect(_on_level_completed)
	if _level_flow.level_completion_saved.is_connected(_on_level_completion_saved):
		_level_flow.level_completion_saved.disconnect(_on_level_completion_saved)
	if _level_flow.progress_save_failed.is_connected(_on_progress_save_failed):
		_level_flow.progress_save_failed.disconnect(_on_progress_save_failed)
	if _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.disconnect(_on_progress_restored)


func _on_level_completed(_snapshot: ProgressSnapshot) -> void:
	_show_completion()


func _on_level_completion_saved(_snapshot: ProgressSnapshot) -> void:
	_show_completion()


func _on_progress_save_failed(_reason: StringName) -> void:
	if is_instance_valid(_level_flow) and _level_flow.is_level_completed():
		_show_completion()


func _on_progress_restored(_snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(_completion_label) or not is_instance_valid(_level_flow):
		return
	if _level_flow.is_level_completed():
		_show_completion()
		return
	_completion_label.text = _default_label_text
	_completion_label.visible = true


func _show_completion() -> void:
	if not is_instance_valid(_completion_label) or not is_instance_valid(_level_flow):
		return
	if _level_flow.is_level_completion_saved():
		_completion_label.text = "抵达高台！\n世界回应了你的欢笑。\n进度已保存。"
	else:
		_completion_label.text = "抵达高台！\n世界回应了你的欢笑。\n本局已完成，进度暂未保存。"
	_completion_label.visible = true
