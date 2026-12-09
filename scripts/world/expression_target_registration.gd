extends Node
class_name ExpressionTargetRegistration
## 将场景中的表达目标注册到 TargetResolver；离开树时撤销注册。

signal registration_failed(code: StringName, stable_instance_id: StringName)

@export var resolver_path: NodePath
@export var target_path: NodePath = NodePath("..")
@export var stable_instance_id: StringName = &""

var _resolver: TargetResolver
var _target: Node3D
var _registered: bool = false
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_register_target()


func _enter_tree() -> void:
	# _ready() is not called again when a node is re-added to the tree.
	if _initialized:
		_register_target()


func _exit_tree() -> void:
	_unregister_target()


func _register_target() -> void:
	_resolver = get_node_or_null(resolver_path) as TargetResolver
	var target_candidate := get_node_or_null(target_path)
	_target = target_candidate as Node3D if target_candidate is Node3D else null

	if not is_instance_valid(_resolver):
		registration_failed.emit(&"resolver_missing", stable_instance_id)
		return
	if not is_instance_valid(_target) or stable_instance_id.is_empty():
		registration_failed.emit(&"target_or_id_missing", stable_instance_id)
		return

	if _registered:
		return
	_registered = _resolver.register_expression_target(_target, stable_instance_id) > 0
	if not _registered:
		registration_failed.emit(&"registration_rejected", stable_instance_id)


func _unregister_target() -> void:
	if _registered and is_instance_valid(_resolver):
		_resolver.unregister_expression_target(stable_instance_id)
	_registered = false
