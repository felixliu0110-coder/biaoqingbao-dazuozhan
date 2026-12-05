extends Node
class_name InteractionHudPresenter
## 将当前有效交互焦点呈现到唯一的情境交互按钮。

@export var interaction_system_path: NodePath
@export var touch_controls_path: NodePath

var _interaction_system: InteractionSystem
var _touch_controls: TouchControls
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_bind_scene_services()


func _enter_tree() -> void:
	# _ready() does not run again when this presenter is re-added.
	if _initialized:
		_bind_scene_services()


func _exit_tree() -> void:
	_disconnect_focus_hook()
	_clear_interaction_prompt()


func _bind_scene_services() -> void:
	_touch_controls = get_node_or_null(touch_controls_path) as TouchControls
	var next_interaction_system := get_node_or_null(interaction_system_path) as InteractionSystem
	if next_interaction_system != _interaction_system:
		_disconnect_focus_hook()
		_interaction_system = next_interaction_system

	if not is_instance_valid(_interaction_system) or not is_instance_valid(_touch_controls):
		push_error("InteractionHudPresenter requires InteractionSystem and TouchControls.")
		_clear_interaction_prompt()
		return

	if not _interaction_system.focus_changed.is_connected(_on_focus_changed):
		_interaction_system.focus_changed.connect(_on_focus_changed)
	_on_focus_changed(
		_interaction_system.get_focused_target(),
		_interaction_system.get_focused_label()
	)


func _disconnect_focus_hook() -> void:
	if (
		is_instance_valid(_interaction_system)
		and _interaction_system.focus_changed.is_connected(_on_focus_changed)
	):
		_interaction_system.focus_changed.disconnect(_on_focus_changed)


func _clear_interaction_prompt() -> void:
	if is_instance_valid(_touch_controls):
		_touch_controls.set_interact_available(false)


func _on_focus_changed(target: Node3D, display_label: StringName) -> void:
	if not is_instance_valid(_touch_controls):
		return
	var available := is_instance_valid(target)
	_touch_controls.set_interact_available(available)
	if available:
		_touch_controls.set_interaction_label(String(display_label))
