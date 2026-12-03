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


func _ready() -> void:
	_resolver = get_node_or_null(resolver_path) as TargetResolver
	var target_candidate := get_node_or_null(target_path)
	if target_candidate is Node3D:
		_target = target_candidate as Node3D

	if not is_instance_valid(_resolver):
		registration_failed.emit(&"resolver_missing", stable_instance_id)
		return
	if not is_instance_valid(_target) or stable_instance_id.is_empty():
		registration_failed.emit(&"target_or_id_missing", stable_instance_id)
		return

	_registered = _resolver.register_expression_target(_target, stable_instance_id) > 0
	if not _registered:
		registration_failed.emit(&"registration_rejected", stable_instance_id)


func _exit_tree() -> void:
	if _registered and is_instance_valid(_resolver):
		_resolver.unregister_expression_target(stable_instance_id)
	_registered = false
