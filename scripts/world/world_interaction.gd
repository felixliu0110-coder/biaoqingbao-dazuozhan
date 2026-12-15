extends Node
class_name WorldInteraction
## 世界效果唯一结算入口。负责 PulseToken 幂等与 TargetHandle 二次校验。

signal interaction_result(
	pulse_token: StringName,
	status: int,
	reason: StringName,
	target: Node3D
)
signal accepted_fact(
	pulse_token: StringName,
	expression_id: StringName,
	target: Node3D
)
signal world_interaction_diagnostic(code: StringName, details: Dictionary)

enum Status {
	IN_PROGRESS,
	ACCEPTED,
	REJECTED
}

@export var target_resolver_path: NodePath
@export var expression_system_path: NodePath
@export var actor_path: NodePath
@export var camera_controller_path: NodePath
@export_range(0.5, 12.0, 0.1) var pulse_max_range: float = 5.0
@export_range(1.0, 89.0, 1.0) var pulse_max_angle_degrees: float = 42.0
@export_range(0.1, 2.5, 0.1) var eye_height: float = 1.35

var _resolver: TargetResolver
var _expression_system: ExpressionSystem
var _actor: Node3D
var _camera_controller: Node
var _ledger: Dictionary = {} # Retained until clear_session_ledger(): pulse tokens are session-lifetime idempotency keys.
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_bind_runtime_from_paths()


func _enter_tree() -> void:
	# Keep the session ledger, but restore the event subscription after re-entry.
	if _initialized:
		_bind_runtime_from_paths()


func _exit_tree() -> void:
	_disconnect_expression_hook()


func _bind_runtime_from_paths() -> void:
	if not target_resolver_path.is_empty():
		_resolver = _resolve_node(target_resolver_path) as TargetResolver
	if not expression_system_path.is_empty():
		var next_expression_system := _resolve_node(expression_system_path) as ExpressionSystem
		if next_expression_system != _expression_system:
			_disconnect_expression_hook()
			_expression_system = next_expression_system
	if not actor_path.is_empty():
		_actor = _resolve_node(actor_path) as Node3D
	if not camera_controller_path.is_empty():
		_camera_controller = _resolve_node(camera_controller_path)

	if not is_instance_valid(_resolver):
		_diagnostic(&"resolver_missing", {"path": str(target_resolver_path)})
		return
	if not is_instance_valid(_expression_system):
		_diagnostic(&"expression_system_missing", {"path": str(expression_system_path)})
		return
	if not _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.connect(_on_pulse_released)


func _disconnect_expression_hook() -> void:
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)


func bind_runtime(
	resolver: TargetResolver,
	expression_system: ExpressionSystem,
	actor: Node3D,
	camera_controller: Node
) -> void:
	if expression_system != _expression_system:
		_disconnect_expression_hook()
	_resolver = resolver
	_expression_system = expression_system
	_actor = actor
	_camera_controller = camera_controller
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)


func settle_resolution_result(
	pulse_token: StringName,
	expression_id: StringName,
	resolve_result: TargetResolveResult
) -> Dictionary:
	if pulse_token.is_empty():
		return _make_result(Status.REJECTED, &"invalid_token", null)
	if _ledger.has(pulse_token):
		return get_result(pulse_token)

	_ledger[pulse_token] = {
		"status": Status.IN_PROGRESS,
		"reason": &"in_progress",
		"target": null,
		"expression_id": expression_id,
	}

	if not is_instance_valid(resolve_result) or resolve_result.pulse_token != pulse_token:
		return _finalize(pulse_token, Status.REJECTED, &"invalid_resolve_result", null)

	if resolve_result.outcome != TargetResolveResult.Outcome.RESOLVED:
		return _finalize(
			pulse_token,
			Status.REJECTED,
			_failure_code_to_reason(resolve_result.failure_code),
			null
		)

	var handle := resolve_result.target_handle
	if not is_instance_valid(_resolver) or not _resolver.validate_handle(handle):
		return _finalize(pulse_token, Status.REJECTED, &"invalid_target_handle", null)

	var target := handle.target
	if not target.has_method("can_receive_expression"):
		return _finalize(pulse_token, Status.REJECTED, &"unsupported_target", target)
	var can_receive: Variant = target.call("can_receive_expression", expression_id)
	if not (can_receive is bool and can_receive):
		return _finalize(pulse_token, Status.REJECTED, &"target_busy", target)

	if not target.has_method("receive_expression"):
		return _finalize(pulse_token, Status.REJECTED, &"unsupported_target", target)

	var accepted: Variant = target.call("receive_expression", pulse_token, expression_id)
	if accepted is bool and accepted:
		return _finalize(pulse_token, Status.ACCEPTED, &"accepted", target)
	return _finalize(pulse_token, Status.REJECTED, &"target_rejected", target)


func get_result(pulse_token: StringName) -> Dictionary:
	if not _ledger.has(pulse_token):
		return {}
	var record: Dictionary = _ledger[pulse_token]
	return record.duplicate(true)


func clear_session_ledger() -> void:
	_ledger.clear()
	if is_instance_valid(_resolver):
		_resolver.begin_new_session()


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int,
	_actor_id: String
) -> void:
	if _ledger.has(pulse_token):
		return
	if not is_instance_valid(_resolver) or not is_instance_valid(_actor):
		_finalize(pulse_token, Status.REJECTED, &"world_interaction_unavailable", null)
		return

	var direction := Vector3.FORWARD
	if is_instance_valid(_camera_controller):
		if _camera_controller.has_method("get_aim_forward"):
			direction = _camera_controller.get_aim_forward()
		elif _camera_controller.has_method("get_flat_forward"):
			direction = _camera_controller.get_flat_forward()

	var origin := _actor.global_position + Vector3.UP * eye_height
	var resolve_result := _resolver.resolve_request(
		pulse_token,
		expression_id,
		origin,
		direction,
		pulse_max_range,
		pulse_max_angle_degrees,
		_actor
	)
	settle_resolution_result(pulse_token, expression_id, resolve_result)


func _finalize(
	pulse_token: StringName,
	status: int,
	reason: StringName,
	target: Node3D
) -> Dictionary:
	var expression_id: StringName = &""
	if _ledger.has(pulse_token):
		var previous: Dictionary = _ledger[pulse_token]
		expression_id = previous.get("expression_id", &"")

	var record := {
		"status": status,
		"reason": reason,
		"target": target,
		"expression_id": expression_id,
	}
	_ledger[pulse_token] = record

	interaction_result.emit(pulse_token, status, reason, target)
	if status == Status.ACCEPTED:
		accepted_fact.emit(pulse_token, expression_id, target)
	return record.duplicate(true)


func _make_result(status: int, reason: StringName, target: Node3D) -> Dictionary:
	return {
		"status": status,
		"reason": reason,
		"target": target,
	}


func _failure_code_to_reason(failure_code: int) -> StringName:
	match failure_code:
		TargetResolveResult.FailureCode.NO_TARGET:
			return &"no_target"
		TargetResolveResult.FailureCode.OUT_OF_RANGE:
			return &"out_of_range"
		TargetResolveResult.FailureCode.OCCLUDED:
			return &"occluded"
		TargetResolveResult.FailureCode.UNSUPPORTED:
			return &"unsupported"
		TargetResolveResult.FailureCode.TARGET_BUSY:
			return &"target_busy"
	return &"resolution_failed"


func _resolve_node(path: NodePath) -> Node:
	if path.is_empty():
		return null
	return get_node_or_null(path)


func _diagnostic(code: StringName, details: Dictionary) -> void:
	world_interaction_diagnostic.emit(code, details)
