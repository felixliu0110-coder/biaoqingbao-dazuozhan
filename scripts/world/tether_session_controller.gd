extends Node
class_name TetherSessionController
## Owns one held tether session. Reads Motor facts; never writes player motion.

signal tether_snapshot_updated(snapshot: TetherSnapshot)
signal session_state_changed(state: int, session_id: StringName)
signal session_rejected(reason: StringName, input_sequence: int)
signal controller_diagnostic(code: StringName, details: Dictionary)

enum State {
	IDLE,
	ACTIVE
}

@export var actor_path: NodePath
@export var motor_path: NodePath
@export var camera_controller_path: NodePath
@export var target_resolver_path: NodePath
@export_range(0.1, 3.0, 0.05) var eye_height: float = 1.35
@export_range(0.5, 15.0, 0.1) var target_acquisition_range: float = 6.0
@export_range(1.0, 89.0, 1.0) var target_max_angle_degrees: float = 35.0
@export_range(0.0, 10.0, 0.05) var slack_distance: float = 1.0
@export_range(1.1, 20.0, 0.1) var max_tether_distance: float = 7.0

var _actor: Node3D
var _motor: CharacterMotor
var _camera_controller: Node
var _resolver: TetherTargetResolver
var _state: int = State.IDLE
var _active_handle: TetherTargetHandle
var _active_owner_key: String = ""
var _active_session_id: StringName = &""
var _active_context_id: StringName = &""
var _context_id: StringName = &"world"
var _context_active: bool = true
var _next_session_sequence: int = 1
var _last_physics_tick: int = -1
var _last_snapshot: TetherSnapshot = TetherSnapshot.new()
var _initialized: bool = false


func _ready() -> void:
	_initialized = true
	_bind_runtime_from_paths()


func _enter_tree() -> void:
	if _initialized:
		call_deferred("_bind_runtime_after_enter_tree")


func _exit_tree() -> void:
	_cancel_active(&"scene_unloaded")
	_disconnect_motor()


func _bind_runtime_after_enter_tree() -> void:
	if is_inside_tree():
		_bind_runtime_from_paths()


func _bind_runtime_from_paths() -> void:
	var actor := get_node_or_null(actor_path) as Node3D if not actor_path.is_empty() else null
	var motor := get_node_or_null(motor_path) as CharacterMotor if not motor_path.is_empty() else null
	var camera := get_node_or_null(camera_controller_path) if not camera_controller_path.is_empty() else null
	var resolver := get_node_or_null(target_resolver_path) as TetherTargetResolver if not target_resolver_path.is_empty() else null
	bind_runtime(resolver, motor, actor, camera)


func bind_runtime(
	resolver: TetherTargetResolver,
	motor: CharacterMotor,
	actor: Node3D,
	camera_controller: Node = null
) -> void:
	var dependencies_changed := (
		resolver != _resolver or motor != _motor or actor != _actor
	)
	if dependencies_changed:
		_cancel_active(&"runtime_rebound")
		_disconnect_motor()
	_resolver = resolver
	_motor = motor
	_actor = actor
	_camera_controller = camera_controller
	if is_instance_valid(_motor):
		if not _motor.snapshot_updated.is_connected(_on_motor_snapshot_updated):
			_motor.snapshot_updated.connect(_on_motor_snapshot_updated)
		_last_physics_tick = _motor.get_snapshot().physics_tick
	else:
		_last_physics_tick = -1


func set_context(context_id: StringName, active: bool = true) -> void:
	if context_id.is_empty():
		active = false
	if context_id != _context_id or active != _context_active:
		_cancel_active(&"context_changed")
	_context_id = context_id
	_context_active = active


func handle_tether_intent(intent: InputIntent) -> void:
	if not is_instance_valid(intent) or intent.action != InputIntent.Action.TETHER:
		return
	var owner_key := _input_owner_key(intent)
	match intent.phase:
		InputIntent.Phase.BEGIN:
			_begin_session(intent, owner_key)
		InputIntent.Phase.END:
			if owner_key == _active_owner_key:
				_cancel_active(&"released")
			elif _state == State.ACTIVE:
				controller_diagnostic.emit(&"non_owner_terminal_ignored", {
					"sequence": intent.sequence,
					"owner": owner_key,
				})
		InputIntent.Phase.CANCEL:
			if owner_key == _active_owner_key:
				_cancel_active(&"input_cancelled")
			elif _state == State.ACTIVE:
				controller_diagnostic.emit(&"non_owner_terminal_ignored", {
					"sequence": intent.sequence,
					"owner": owner_key,
				})


func cancel_input(reason: int) -> void:
	_cancel_active(_cancel_reason_name(reason))


func get_state() -> int:
	return _state


func get_active_session_id() -> StringName:
	return _active_session_id


func get_last_snapshot() -> TetherSnapshot:
	return _last_snapshot.duplicate_snapshot()


func _begin_session(intent: InputIntent, owner_key: String) -> void:
	if _state == State.ACTIVE:
		if owner_key == _active_owner_key:
			return
		session_rejected.emit(&"session_busy", intent.sequence)
		return
	if not _context_active or _context_id.is_empty():
		session_rejected.emit(&"context_inactive", intent.sequence)
		return
	if not is_finite(slack_distance) or not is_finite(max_tether_distance) or slack_distance < 0.0 or max_tether_distance <= slack_distance:
		session_rejected.emit(&"invalid_tension_config", intent.sequence)
		return
	if not is_instance_valid(_actor) or not _actor.is_inside_tree():
		session_rejected.emit(&"actor_unavailable", intent.sequence)
		return
	if not is_instance_valid(_motor) or not is_instance_valid(_resolver):
		session_rejected.emit(&"runtime_unavailable", intent.sequence)
		return

	var direction := _get_aim_forward()
	if direction.is_zero_approx():
		session_rejected.emit(&"invalid_aim", intent.sequence)
		return
	var origin := _actor.global_position + Vector3.UP * eye_height
	var result := _resolver.resolve_target(
		origin,
		direction,
		target_acquisition_range,
		target_max_angle_degrees,
		_actor
	)
	if not bool(result.get("resolved", false)):
		var failure: StringName = result.get("failure", &"no_target")
		session_rejected.emit(failure, intent.sequence)
		return
	var handle: TetherTargetHandle = result.get("handle")
	if not _resolver.validate_handle(handle):
		session_rejected.emit(&"invalid_target_handle", intent.sequence)
		return

	_active_handle = handle.duplicate_handle()
	_active_owner_key = owner_key
	_active_context_id = _context_id
	_active_session_id = StringName("tether_%d_%d" % [get_instance_id(), _next_session_sequence])
	_next_session_sequence += 1
	_state = State.ACTIVE
	_last_physics_tick = _motor.get_snapshot().physics_tick - 1
	session_state_changed.emit(_state, _active_session_id)
	_on_motor_snapshot_updated(_motor.get_snapshot())


func _on_motor_snapshot_updated(snapshot: MotorSnapshot) -> void:
	if _state != State.ACTIVE or not is_instance_valid(snapshot):
		return
	if snapshot.physics_tick <= _last_physics_tick:
		return
	_last_physics_tick = snapshot.physics_tick
	if snapshot.motion_locked or snapshot.falling_out_of_bounds:
		_cancel_active(&"player_unavailable")
		return
	if _active_context_id != _context_id or not _context_active:
		_cancel_active(&"context_changed")
		return
	if not is_instance_valid(_actor) or not _actor.is_inside_tree():
		_cancel_active(&"actor_unavailable")
		return
	if not is_instance_valid(_resolver) or not _resolver.validate_handle(_active_handle):
		_cancel_active(&"target_invalidated")
		return

	var origin := _actor.global_position + Vector3.UP * eye_height
	if not _resolver.validate_line_of_sight(_active_handle, origin, _actor):
		_cancel_active(&"occluded")
		return
	if not _active_handle.target.has_method("supports_tether") or not bool(_active_handle.target.call("supports_tether")):
		_cancel_active(&"target_unsupported")
		return
	if _active_handle.target.has_method("is_tether_busy"):
		var busy_value: Variant = _active_handle.target.call("is_tether_busy")
		if busy_value is bool and busy_value:
			_cancel_active(&"target_busy")
			return
	var player_endpoint := _actor.global_position
	var anchor_endpoint: Variant = _active_handle.target.call("get_tether_point") if _active_handle.target.has_method("get_tether_point") else _active_handle.target.global_position
	if not (anchor_endpoint is Vector3) or not _is_finite_vector(player_endpoint) or not _is_finite_vector(anchor_endpoint):
		_cancel_active(&"invalid_endpoint")
		return
	var offset: Vector3 = anchor_endpoint - player_endpoint
	var distance := offset.length()
	if not is_finite(distance) or distance >= max_tether_distance:
		_cancel_active(&"out_of_range")
		return
	var tension := 0.0
	if distance > slack_distance:
		var usable_span := max_tether_distance - slack_distance
		if usable_span <= 0.0:
			_cancel_active(&"invalid_tension_config")
			return
		tension = clampf((distance - slack_distance) / usable_span, 0.0, 1.0)
	var direction := offset.normalized() if distance > 0.0001 else Vector3.ZERO
	_publish_snapshot(TetherSnapshot.new(
		_active_session_id,
		_active_context_id,
		_active_handle.stable_target_id,
		true,
		snapshot.physics_tick,
		player_endpoint,
		anchor_endpoint,
		distance,
		tension,
		direction,
		&"valid"
	))


func _cancel_active(reason: StringName) -> void:
	if _state != State.ACTIVE:
		return
	var tick := _last_physics_tick
	if is_instance_valid(_motor):
		tick = maxi(tick, _motor.get_snapshot().physics_tick)
	var inactive := TetherSnapshot.new(
		_active_session_id,
		_active_context_id,
		_active_handle.stable_target_id if is_instance_valid(_active_handle) else &"",
		false,
		tick,
		Vector3.ZERO,
		Vector3.ZERO,
		0.0,
		0.0,
		Vector3.ZERO,
		reason
	)
	# Publish inactive before dropping the handle so every consumer clears tension.
	_publish_snapshot(inactive)
	_state = State.IDLE
	var previous_session_id := _active_session_id
	_active_handle = null
	_active_owner_key = ""
	_active_context_id = &""
	_active_session_id = &""
	session_state_changed.emit(_state, previous_session_id)


func _publish_snapshot(snapshot: TetherSnapshot) -> void:
	_last_snapshot = snapshot.duplicate_snapshot()
	tether_snapshot_updated.emit(_last_snapshot.duplicate_snapshot())


func _get_aim_forward() -> Vector3:
	if is_instance_valid(_camera_controller):
		if _camera_controller.has_method("get_aim_forward"):
			var aim: Variant = _camera_controller.call("get_aim_forward")
			if aim is Vector3 and _is_finite_vector(aim) and aim.length_squared() > 0.0001:
				return aim.normalized()
		if _camera_controller.has_method("get_flat_forward"):
			var flat: Variant = _camera_controller.call("get_flat_forward")
			if flat is Vector3 and _is_finite_vector(flat) and flat.length_squared() > 0.0001:
				return flat.normalized()
	if is_instance_valid(_actor):
		return (-_actor.global_transform.basis.z).normalized()
	return Vector3.ZERO


func _input_owner_key(intent: InputIntent) -> String:
	return "%d:%d:%d" % [intent.source, intent.device_id, intent.pointer_id]


func _cancel_reason_name(reason: int) -> StringName:
	match reason:
		InputIntent.CancelReason.FOCUS_LOST:
			return &"focus_lost"
		InputIntent.CancelReason.APP_PAUSED:
			return &"app_paused"
		InputIntent.CancelReason.TOUCH_CANCELLED:
			return &"touch_cancelled"
		InputIntent.CancelReason.SCENE_CHANGED:
			return &"scene_changed"
		InputIntent.CancelReason.INPUT_DISABLED:
			return &"input_disabled"
	return &"cancelled"


func _disconnect_motor() -> void:
	if is_instance_valid(_motor) and _motor.snapshot_updated.is_connected(_on_motor_snapshot_updated):
		_motor.snapshot_updated.disconnect(_on_motor_snapshot_updated)


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)


