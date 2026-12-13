extends CharacterBody3D
class_name ResonanceSeed
## 种子拥有自己的运动与 FSM；不直接写玩家运动状态。

signal state_changed(previous_state: int, current_state: int, activation_token: StringName)
signal seed_landed_valid(activation_token: StringName)
signal bounce_ready(activation_token: StringName)
signal bounce_consumed(contact_token: StringName, activation_token: StringName)
signal return_started(reason: StringName)
signal seed_returned(activation_token: StringName)

enum State {
	DORMANT,
	LAUNCHED,
	SETTLING,
	BOUNCE_READY,
	COOLDOWN,
	RETURNING
}

@export var landing_zone_path: NodePath
@export var support_body_path: NodePath = NodePath("SupportBody")
@export var support_collision_shape_path: NodePath = NodePath("SupportBody/SupportCollision")
@export var contact_gate_path: NodePath = NodePath("../BounceSurface/ContactGate")
@export var support_body_offset: Vector3 = Vector3(0.0, -0.06, 0.0)
@export var landing_target_offset: Vector3 = Vector3.ZERO
@export_range(0.2, 2.0, 0.05) var launch_flight_time: float = 0.9
@export_range(1.0, 40.0, 0.5) var gravity: float = 18.0
@export_range(0.5, 8.0, 0.1) var launch_timeout_seconds: float = 2.5
@export_range(0.2, 5.0, 0.1) var settling_timeout_seconds: float = 1.8
@export_range(0.5, 10.0, 0.1) var bounce_ready_timeout_seconds: float = 7.0
@export_range(0.1, 5.0, 0.1) var cooldown_seconds: float = 1.0
@export_range(0.5, 20.0, 0.5) var return_speed: float = 5.0
@export_range(0.05, 1.0, 0.05) var return_snap_distance: float = 0.2
@export_range(1.0, 30.0, 0.5) var settling_horizontal_deceleration: float = 12.0
@export_range(2.0, 30.0, 0.5) var maximum_travel_distance: float = 12.0

var _state: int = State.DORMANT
var _home_transform: Transform3D
var _landing_zone: SeedLandingZone
var _active_landing_zone: SeedLandingZone
var _support_body: StaticBody3D
var _support_collision_shape: CollisionShape3D
var _contact_gate: Area3D
var _support_collision_layer: int = 1
var _support_collision_layer_captured: bool = false
var _activation_token: StringName = &""
var _flight_elapsed: float = 0.0
var _settling_elapsed: float = 0.0
var _stable_landing_ticks: int = 0
var _bounce_ready_elapsed: float = 0.0
var _cooldown_elapsed: float = 0.0
var _activation_results: Dictionary = {}
var _consumed_contact_tokens: Dictionary = {}
var _reserved_contact_tokens: Dictionary = {}


func _ready() -> void:
	_home_transform = global_transform
	process_physics_priority = -100
	_resolve_support_nodes()
	_set_support_enabled(false)
	if not landing_zone_path.is_empty():
		var candidate := get_node_or_null(landing_zone_path)
		if candidate is SeedLandingZone:
			_landing_zone = candidate as SeedLandingZone


func _physics_process(delta: float) -> void:
	if _state == State.BOUNCE_READY:
		_sync_support_transform()
	match _state:
		State.LAUNCHED:
			_flight_elapsed += delta
			velocity.y -= gravity * delta
			move_and_slide()
			if global_position.distance_to(_home_transform.origin) > maximum_travel_distance:
				request_return(&"left_safe_range")
			elif _flight_elapsed > launch_timeout_seconds:
				request_return(&"launch_timeout")

		State.SETTLING:
			_settling_elapsed += delta
			var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
			horizontal_velocity = horizontal_velocity.move_toward(
				Vector3.ZERO,
				settling_horizontal_deceleration * delta
			)
			velocity.x = horizontal_velocity.x
			velocity.z = horizontal_velocity.z
			velocity.y -= gravity * delta
			move_and_slide()
			if is_instance_valid(_active_landing_zone) and _active_landing_zone.is_valid_landing_contact(self):
				_stable_landing_ticks += 1
			else:
				_stable_landing_ticks = 0

			if (
				is_instance_valid(_active_landing_zone)
				and _stable_landing_ticks >= _active_landing_zone.required_stable_ticks
			):
				velocity = Vector3.ZERO
				_set_state(State.BOUNCE_READY)
				seed_landed_valid.emit(_activation_token)
				bounce_ready.emit(_activation_token)
			elif _settling_elapsed > settling_timeout_seconds:
				request_return(&"invalid_landing")

		State.BOUNCE_READY:
			velocity = Vector3.ZERO
			_bounce_ready_elapsed += delta
			if _bounce_ready_elapsed > bounce_ready_timeout_seconds:
				request_return(&"bounce_window_expired")

		State.COOLDOWN:
			velocity = Vector3.ZERO
			_cooldown_elapsed += delta
			_move_toward_home(delta)
			if (
				_cooldown_elapsed >= cooldown_seconds
				and global_position.distance_to(_home_transform.origin) <= return_snap_distance
			):
				_finish_return()

		State.RETURNING:
			velocity = Vector3.ZERO
			_move_toward_home(delta)
			if global_position.distance_to(_home_transform.origin) <= return_snap_distance:
				_finish_return()


func get_state() -> int:
	return _state


func get_activation_token() -> StringName:
	return _activation_token


func supports_expression(expression_id: StringName) -> bool:
	return expression_id == &"laugh"


func is_expression_target_busy() -> bool:
	return _state != State.DORMANT


func can_receive_expression(expression_id: StringName) -> bool:
	return (
		expression_id == &"laugh"
		and _state == State.DORMANT
		and is_instance_valid(_landing_zone)
	)


func get_expression_point() -> Vector3:
	return global_position + Vector3.UP * 0.18


func receive_expression(pulse_token: StringName, expression_id: StringName) -> bool:
	if pulse_token.is_empty():
		return false
	if _activation_results.has(pulse_token):
		return bool(_activation_results[pulse_token])

	var accepted := can_receive_expression(expression_id)
	_remember_activation_result(pulse_token, accepted)
	if not accepted:
		return false

	_activation_token = pulse_token
	_begin_launch()
	return true


func notify_landing_zone_entered(zone: SeedLandingZone) -> void:
	if zone != _landing_zone or _state != State.LAUNCHED:
		return
	_active_landing_zone = zone
	_settling_elapsed = 0.0
	_stable_landing_ticks = 0
	_set_state(State.SETTLING)


func notify_landing_zone_exited(zone: SeedLandingZone) -> void:
	if zone == _active_landing_zone:
		_active_landing_zone = null
		_stable_landing_ticks = 0


func can_consume_bounce(contact_token: StringName) -> bool:
	return (
		not contact_token.is_empty()
		and _state == State.BOUNCE_READY
		and not _consumed_contact_tokens.has(contact_token)
		and not _reserved_contact_tokens.has(contact_token)
	)


## 两阶段弹跳事务的准备阶段：只保留 token，不改变种子状态。
func reserve_bounce_contact(contact_token: StringName) -> bool:
	if not can_consume_bounce(contact_token):
		return false
	_reserved_contact_tokens[contact_token] = true
	return true


## Motor 拒绝冲量时释放 reservation，允许相同接触 token 重试。
func release_bounce_reservation(contact_token: StringName) -> bool:
	if not _reserved_contact_tokens.has(contact_token):
		return false
	_reserved_contact_tokens.erase(contact_token)
	return true


## 仅在 Motor 已同步提交冲量后调用；reservation 保证此提交不会被其他接触抢占。
func commit_bounce_reservation(contact_token: StringName) -> bool:
	if (
		not _reserved_contact_tokens.has(contact_token)
		or _state != State.BOUNCE_READY
		or _consumed_contact_tokens.has(contact_token)
	):
		return false
	_reserved_contact_tokens.erase(contact_token)
	_remember_contact_token(contact_token)
	_cooldown_elapsed = 0.0
	_set_state(State.COOLDOWN)
	bounce_consumed.emit(contact_token, _activation_token)
	return true


func consume_bounce(contact_token: StringName) -> bool:
	if not reserve_bounce_contact(contact_token):
		return false
	return commit_bounce_reservation(contact_token)


func request_return(reason: StringName) -> void:
	if _state == State.DORMANT or _state == State.RETURNING:
		return
	_set_support_enabled(false)
	velocity = Vector3.ZERO
	_set_state(State.RETURNING)
	return_started.emit(reason)


func restore_bounce_ready() -> bool:
	if not is_instance_valid(_landing_zone):
		return false
	_set_support_enabled(false)
	var previous_state := _state
	# A restore starts a fresh contact transaction; no in-flight reservation survives it.
	_reserved_contact_tokens.clear()
	global_transform = _landing_zone.get_seed_resting_transform()
	force_update_transform()
	velocity = Vector3.ZERO
	_active_landing_zone = _landing_zone
	_flight_elapsed = 0.0
	_settling_elapsed = 0.0
	_stable_landing_ticks = 0
	_bounce_ready_elapsed = 0.0
	_cooldown_elapsed = 0.0
	_activation_token = &"restored_seed"
	_set_state(State.BOUNCE_READY)
	return previous_state != State.BOUNCE_READY or _state == State.BOUNCE_READY


func force_reset() -> void:
	_set_support_enabled(false)
	_reserved_contact_tokens.clear()
	velocity = Vector3.ZERO
	global_transform = _home_transform
	force_update_transform()
	_active_landing_zone = null
	_flight_elapsed = 0.0
	_settling_elapsed = 0.0
	_stable_landing_ticks = 0
	_bounce_ready_elapsed = 0.0
	_cooldown_elapsed = 0.0
	_activation_token = &""
	_set_state(State.DORMANT)


func _begin_launch() -> void:
	if not is_instance_valid(_landing_zone):
		request_return(&"landing_zone_missing")
		return

	var target_position := _landing_zone.global_position + landing_target_offset
	var offset := target_position - global_position
	var flight_time := maxf(launch_flight_time, 0.1)
	velocity = Vector3(
		offset.x / flight_time,
		(offset.y + 0.5 * gravity * flight_time * flight_time) / flight_time,
		offset.z / flight_time
	)
	_flight_elapsed = 0.0
	_settling_elapsed = 0.0
	_stable_landing_ticks = 0
	_bounce_ready_elapsed = 0.0
	_active_landing_zone = null
	_set_state(State.LAUNCHED)


func _move_toward_home(delta: float) -> void:
	global_position = global_position.move_toward(
		_home_transform.origin,
		return_speed * delta
	)


func _finish_return() -> void:
	_set_support_enabled(false)
	var completed_token := _activation_token
	global_transform = _home_transform
	force_update_transform()
	velocity = Vector3.ZERO
	_active_landing_zone = null
	_flight_elapsed = 0.0
	_settling_elapsed = 0.0
	_stable_landing_ticks = 0
	_bounce_ready_elapsed = 0.0
	_cooldown_elapsed = 0.0
	_activation_token = &""
	_set_state(State.DORMANT)
	seed_returned.emit(completed_token)


func _set_state(next_state: int) -> void:
	if next_state != State.BOUNCE_READY:
		_set_support_enabled(false)
	if _state == next_state:
		if next_state == State.BOUNCE_READY:
			_sync_support_transform()
			_set_support_enabled(true)
		return
	var previous_state := _state
	_state = next_state
	if _state == State.BOUNCE_READY:
		_sync_support_transform()
		_set_support_enabled(true)
	state_changed.emit(previous_state, _state, _activation_token)


func _resolve_support_nodes() -> void:
	if not is_instance_valid(_support_body) and not support_body_path.is_empty():
		_support_body = get_node_or_null(support_body_path) as StaticBody3D
	if is_instance_valid(_support_body):
		_support_body.top_level = true
		if not _support_collision_layer_captured:
			_support_collision_layer = _support_body.collision_layer
			_support_collision_layer_captured = true
	if not is_instance_valid(_support_collision_shape) and not support_collision_shape_path.is_empty():
		_support_collision_shape = get_node_or_null(support_collision_shape_path) as CollisionShape3D
	if not is_instance_valid(_contact_gate) and not contact_gate_path.is_empty():
		_contact_gate = get_node_or_null(contact_gate_path) as Area3D


func _sync_support_transform() -> void:
	_resolve_support_nodes()
	if not is_instance_valid(_support_body):
		return
	var support_transform := global_transform
	support_transform.origin += global_basis * support_body_offset
	_support_body.global_transform = support_transform
	_support_body.force_update_transform()


func _set_support_enabled(enabled: bool) -> void:
	_resolve_support_nodes()
	if enabled:
		_sync_support_transform()
	if is_instance_valid(_support_collision_shape):
		_support_collision_shape.set_deferred("disabled", not enabled)
	if is_instance_valid(_support_body):
		_support_body.set_deferred(
			"collision_layer",
			_support_collision_layer if enabled else 0
		)
	if is_instance_valid(_contact_gate):
		_contact_gate.set_deferred("monitoring", enabled)


func _remember_activation_result(token: StringName, accepted: bool) -> void:
	# Pulse tokens are idempotency keys for the entire seed instance lifetime.
	# Do not evict old results: replaying an old accepted token must never launch again.
	_activation_results[token] = accepted


func _remember_contact_token(token: StringName) -> void:
	# Contact tokens remain consumed for the entire seed instance lifetime.
	# A later BounceReady cycle must not make an old token valid again.
	_consumed_contact_tokens[token] = true
