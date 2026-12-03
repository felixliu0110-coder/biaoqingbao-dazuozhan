extends Node
class_name LevelCompletionPresenter
## 将 LevelFlow 的权威完成事实转换为清晰的 HUD 反馈。

@export var level_flow_path: NodePath
@export var completion_label_path: NodePath

var _level_flow: LevelFlow
var _completion_label: Label


func _ready() -> void:
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_completion_label = get_node_or_null(completion_label_path) as Label
	if not is_instance_valid(_level_flow) or not is_instance_valid(_completion_label):
		push_error("LevelCompletionPresenter requires LevelFlow and a completion Label.")
		return

	_level_flow.level_completed.connect(_on_level_completed)
	if _level_flow.is_level_completed():
		_show_completion()


func _on_level_completed(_snapshot: ProgressSnapshot) -> void:
	_show_completion()


func _show_completion() -> void:
	if not is_instance_valid(_completion_label):
		return
	_completion_label.text = "抵达高台！\n世界回应了你的欢笑。"
	_completion_label.visible = true
