extends Node3D
class_name TetherableAnchor
## Environment-only tether endpoint. It never moves the player or applies force.

@export var resolver_path: NodePath
@export var stable_target_id: StringName = &""
@export var tether_point_path: NodePath

var _resolver: TetherTargetResolver
var _enabled: bool = true
var _busy: bool = false
var _ready_once: bool = false


func _ready() -> void:
	_ready_once = true
	_bind_resolver_from_path()
	_register_if_available()


func _enter_tree() -> void:
	if _ready_once:
		call_deferred("_rebind_after_enter_tree")


func _exit_tree() -> void:
	_unregister()


func bind_resolver(resolver: TetherTargetResolver) -> void:
	if resolver == _resolver:
		_register_if_available()
		return
	_unregister()
	_resolver = resolver
	_register_if_available()


func set_tether_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if _enabled:
		_register_if_available()
	else:
		_unregister()


func set_tether_busy(busy: bool) -> void:
	_busy = busy


func supports_tether() -> bool:
	return _enabled and is_inside_tree()


func is_tether_busy() -> bool:
	return _busy


func get_tether_point() -> Vector3:
	if not tether_point_path.is_empty():
		var point_node := get_node_or_null(tether_point_path) as Node3D
		if is_instance_valid(point_node):
			return point_node.global_position
	return global_position


func _bind_resolver_from_path() -> void:
	if resolver_path.is_empty():
		return
	_resolver = get_node_or_null(resolver_path) as TetherTargetResolver


func _rebind_after_enter_tree() -> void:
	if not is_inside_tree():
		return
	_bind_resolver_from_path()
	_register_if_available()


func _register_if_available() -> void:
	if not _enabled or not is_inside_tree() or not is_instance_valid(_resolver):
		return
	if stable_target_id.is_empty():
		push_warning("TetherableAnchor requires a stable_target_id.")
		return
	_resolver.register_tether_target(self, stable_target_id)


func _unregister() -> void:
	if is_instance_valid(_resolver) and not stable_target_id.is_empty():
		_resolver.unregister_tether_target(stable_target_id)
