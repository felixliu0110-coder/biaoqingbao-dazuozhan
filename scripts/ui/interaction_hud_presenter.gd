extends Node
class_name InteractionHudPresenter
## 将当前有效交互焦点呈现到唯一的情境交互按钮。

@export var interaction_system_path: NodePath
@export var touch_controls_path: NodePath

var _interaction_system: InteractionSystem
var _touch_controls: TouchControls


func _ready() -> void:
	_interaction_system = get_node_or_null(interaction_system_path) as InteractionSystem
	_touch_controls = get_node_or_null(touch_controls_path) as TouchControls
	if not is_instance_valid(_interaction_system) or not is_instance_valid(_touch_controls):
		push_error("InteractionHudPresenter requires InteractionSystem and TouchControls.")
		return

	_interaction_system.focus_changed.connect(_on_focus_changed)
	_on_focus_changed(
		_interaction_system.get_focused_target(),
		_interaction_system.get_focused_label()
	)


func _on_focus_changed(target: Node3D, display_label: StringName) -> void:
	if not is_instance_valid(_touch_controls):
		return
	var available := is_instance_valid(target)
	_touch_controls.set_interact_available(available)
	if available:
		_touch_controls.set_interaction_label(String(display_label))
