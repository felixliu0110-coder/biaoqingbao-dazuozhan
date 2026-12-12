extends Node
class_name CharacterMotor
## 玩家运动的唯一权威写入者。除本脚本外，不得写入 body.velocity / transform。

signal snapshot_updated(snapshot: MotorSnapshot)
signal landed(snapshot: MotorSnapshot)
signal left_ground(snapshot: MotorSnapshot)
signal out_of_bounds(snapshot: MotorSnapshot)
signal motion_reset(snapshot: MotorSnapshot)
signal impulse_rejected(source_token: StringName, reason: StringName)

@export var body_path: NodePath = NodePath("..")
@export_range(0.1, 20.0, 0.1) var move_speed: float = 5.0
@export_range(0.1, 100.0, 0.1) var ground_acceleration: float = 24.0
@export_range(0.1, 100.0, 0.1) var ground_deceleration: float = 30.0
@export_range(1.0, 30.0, 0.5) var turn_sharpness: float = 14.0
@export_range(0.1, 40.0, 0.1) var jump_velocity: float = 7.0
@export_range(0.1, 50.0, 0.1) var gravity: float = 20.0
@export var world_fall_limit_y: float = -30.0
@export_range(1, 30, 1) var jump_request_ttl_ticks: int = 6
@export_range(1.0, 30.0, 0.5) var max_external_horizontal_impulse: float = 16.0
@export_range(1.0, 40.0, 0.5) var max_external_vertical_impulse: float = 24.0

var _body: CharacterBody3D
var _move_direction: Vector3 = Vector3.ZERO
var _facing_direction: Vector3 = Vector3.ZERO
var _pending_jump_sequence: int = 0
var _pending_jump_expiry_tick: int = -1
var _pending_impulses: Array[Dictionary] = []
var _pending_impulse_tokens: Dictionary = {}
var _last_consumed_jump_sequence: int = 0
var _consumed_tokens: Dictionary = {}
var _motion_locked: bool = false
var _physics_tick: int = 0
var _landed_event_id: int = 0
var _previous_grounded: bool = false
var _suppress_next_landed_event: bool = false
var _snapshot: MotorSnapshot = MotorSnapshot.new()
var _last_floor_collider_id: int = 0
var _grounded_ticks: int = 0


func _ready() -> void:
	var candidate := get_node_or_null(body_path)
	if not candidate is CharacterBody3D:
		push_error("CharacterMotor requires a CharacterBody3D at body_path.")
		set_physics_process(false)
		return

	_body = candidate as CharacterBody3D
	# Moving platforms are part of the Motor contract: follow floor-layer bodies
	# and inherit their last velocity when leaving (including a jump).
	_body.platform_floor_layers = 0xFFFFFFFF
	_body.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	_previous_grounded = _body.is_on_floor()
	_snapshot = _build_snapshot(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_body):
		return

	_physics_tick += 1
	var was_grounded := _previous_grounded

	if _motion_locked:
		_body.velocity = Vector3.ZERO
		_pending_jump_sequence = 0
		_pending_jump_expiry_tick = -1
		_pending_impulses.clear()
		_pending_impulse_tokens.clear()
		_facing_direction = Vector3.ZERO
	else:
		_apply_pending_impulses()
		_consume_jump_request()
		_apply_horizontal_motion(delta)
		_apply_facing_rotation(delta)
		if not _body.is_on_floor():
			_body.velocity.y -= gravity * delta
		elif _body.velocity.y < 0.0:
			_body.velocity.y = 0.0

	_body.move_and_slide()

	var grounded := _body.is_on_floor()
	var landed_now := grounded and not was_grounded and not _suppress_next_landed_event
	var left_ground_now := not grounded and was_grounded
	if landed_now:
		_landed_event_id += 1
	# Keep suppression active while airborne; clear it only after the first real post-reset contact.
	if grounded and _suppress_next_landed_event:
		_suppress_next_landed_event = false
	_previous_grounded = grounded
	_snapshot = _build_snapshot(landed_now)

	snapshot_updated.emit(_snapshot.duplicate_snapshot())
	if landed_now:
		landed.emit(_snapshot.duplicate_snapshot())
	if left_ground_now:
		left_ground.emit(_snapshot.duplicate_snapshot())
	if _snapshot.falling_out_of_bounds:
		out_of_bounds.emit(_snapshot.duplicate_snapshot())


## 接收世界空间水平移动方向；归一化和速度积分只在 Motor 内完成。
func set_move_direction(direction: Vector3) -> void:
	if not _is_finite_vector(direction):
		return
	var horizontal := Vector3(direction.x, 0.0, direction.z)
	_move_direction = horizontal.limit_length(1.0)


func stop_horizontal_motion() -> void:
	_move_direction = Vector3.ZERO


## 给接触型世界物体读取玩家当前的水平移动意图；不暴露内部可写状态。
func get_requested_horizontal_velocity() -> Vector3:
	return _move_direction * move_speed


## 接收玩家应朝向的世界空间方向；实际旋转仍由 Motor 在物理 tick 写入。
func set_facing_direction(direction: Vector3) -> void:
	if not _is_finite_vector(direction):
		return
	var horizontal := Vector3(direction.x, 0.0, direction.z)
	if horizontal.length_squared() > 0.0001:
		_facing_direction = horizontal.normalized()


## 跳跃请求是离散事件，sequence 用于去重，过期时间按物理 tick 计算。
func request_jump(sequence: int) -> bool:
	if sequence <= 0 or _motion_locked:
		return false
	if sequence <= _last_consumed_jump_sequence or sequence == _pending_jump_sequence:
		return false
	_pending_jump_sequence = sequence
	_pending_jump_expiry_tick = _physics_tick + jump_request_ttl_ticks
	return true


func request_external_impulse(impulse: Vector3, source_token: StringName) -> bool:
	if source_token.is_empty():
		impulse_rejected.emit(source_token, &"empty_token")
		return false
	if _motion_locked:
		impulse_rejected.emit(source_token, &"motion_locked")
		return false
	if not _is_finite_vector(impulse):
		impulse_rejected.emit(source_token, &"non_finite")
		return false
	if Vector2(impulse.x, impulse.z).length() > max_external_horizontal_impulse:
		impulse_rejected.emit(source_token, &"horizontal_limit")
		return false
	if absf(impulse.y) > max_external_vertical_impulse:
		impulse_rejected.emit(source_token, &"vertical_limit")
		return false
	if _consumed_tokens.has(source_token) or _pending_impulse_tokens.has(source_token):
		return false

	_pending_impulses.append({
		"impulse": impulse,
		"token": source_token,
	})
	_pending_impulse_tokens[source_token] = true
	return true


## 对需要原子结算的世界交互立即提交冲量。
## 返回 true 时，速度已在 Motor 内更新且 token 已登记；不会留下可被重生/锁定静默清除的待处理请求。
func try_apply_external_impulse(impulse: Vector3, source_token: StringName) -> bool:
	if source_token.is_empty():
		impulse_rejected.emit(source_token, &"empty_token")
		return false
	if not is_instance_valid(_body) or _motion_locked:
		impulse_rejected.emit(source_token, &"motion_locked")
		return false
	if not _is_finite_vector(impulse):
		impulse_rejected.emit(source_token, &"non_finite")
		return false
	if Vector2(impulse.x, impulse.z).length() > max_external_horizontal_impulse:
		impulse_rejected.emit(source_token, &"horizontal_limit")
		return false
	if absf(impulse.y) > max_external_vertical_impulse:
		impulse_rejected.emit(source_token, &"vertical_limit")
		return false
	if _consumed_tokens.has(source_token) or _pending_impulse_tokens.has(source_token):
		return false

	_body.velocity += impulse
	_remember_consumed_token(source_token)
	return true


func cancel_jump_request(sequence: int = 0) -> void:
	if sequence == 0 or sequence == _pending_jump_sequence:
		_pending_jump_sequence = 0
		_pending_jump_expiry_tick = -1


func cancel_pending_input() -> void:
	_move_direction = Vector3.ZERO
	cancel_jump_request()


func set_motion_locked(locked: bool) -> void:
	_motion_locked = locked
	if locked:
		_move_direction = Vector3.ZERO
		_pending_jump_sequence = 0
		_pending_jump_expiry_tick = -1
		_pending_impulses.clear()
		_pending_impulse_tokens.clear()


## 重生/检查点恢复唯一入口；首个后续物理 tick 不伪造落地边沿。
func reset_motion(destination: Transform3D) -> void:
	if not is_instance_valid(_body):
		return

	_body.velocity = Vector3.ZERO
	_move_direction = Vector3.ZERO
	_facing_direction = Vector3.ZERO
	_pending_jump_sequence = 0
	_pending_jump_expiry_tick = -1
	_pending_impulses.clear()
	_pending_impulse_tokens.clear()
	_body.global_transform = destination
	_body.force_update_transform()
	_previous_grounded = false
	_last_floor_collider_id = 0
	_grounded_ticks = 0
	_suppress_next_landed_event = true
	_snapshot = MotorSnapshot.new(
		false,
		MotorSnapshot.VerticalPhase.FALLING,
		false,
		_body.global_position.y < world_fall_limit_y,
		Vector3.ZERO,
		Vector3.UP,
		_motion_locked,
		_physics_tick,
		_landed_event_id
	)
	# Invalidate encounter sampling before publishing the reset snapshot; otherwise
	# a consumer could join the pre-reset and post-reset positions into one segment.
	motion_reset.emit(_snapshot.duplicate_snapshot())
	snapshot_updated.emit(_snapshot.duplicate_snapshot())


func get_snapshot() -> MotorSnapshot:
	return _snapshot.duplicate_snapshot()


## Consecutive grounded physics ticks, owned by the motor and reset on loss of floor contact.
func get_grounded_ticks() -> int:
	return _grounded_ticks


func _consume_jump_request() -> void:
	if _pending_jump_sequence <= 0:
		return
	if _physics_tick > _pending_jump_expiry_tick:
		_pending_jump_sequence = 0
		_pending_jump_expiry_tick = -1
		return
	if _body.is_on_floor():
		_body.velocity.y = jump_velocity
		_last_consumed_jump_sequence = _pending_jump_sequence
		_pending_jump_sequence = 0
		_pending_jump_expiry_tick = -1


func _apply_facing_rotation(delta: float) -> void:
	if _facing_direction.is_zero_approx():
		return
	var target_yaw := atan2(-_facing_direction.x, -_facing_direction.z)
	var weight := 1.0 - exp(-turn_sharpness * delta)
	_body.global_rotation.y = lerp_angle(_body.global_rotation.y, target_yaw, weight)


func _apply_horizontal_motion(delta: float) -> void:
	var target := _move_direction * move_speed
	var acceleration := ground_acceleration if not _move_direction.is_zero_approx() else ground_deceleration
	var horizontal := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	horizontal = horizontal.move_toward(target, acceleration * delta)
	_body.velocity.x = horizontal.x
	_body.velocity.z = horizontal.z


func _apply_pending_impulses() -> void:
	if _pending_impulses.is_empty():
		return

	for request in _pending_impulses:
		var token: StringName = request["token"]
		_pending_impulse_tokens.erase(token)
		if _consumed_tokens.has(token):
			continue
		_body.velocity += request["impulse"]
		_remember_consumed_token(token)
	_pending_impulses.clear()


func _remember_consumed_token(token: StringName) -> void:
	# Source tokens are idempotency keys for this Motor instance lifetime.
	# Never evict an old token: a delayed replay must not become a fresh impulse.
	_consumed_tokens[token] = true


func _build_snapshot(landed_now: bool) -> MotorSnapshot:
	var grounded := _body.is_on_floor()
	var vertical_phase := MotorSnapshot.VerticalPhase.FALLING
	if grounded:
		vertical_phase = MotorSnapshot.VerticalPhase.GROUNDED
	elif _body.velocity.y > 0.05:
		vertical_phase = MotorSnapshot.VerticalPhase.RISING

	var floor_normal := _body.get_floor_normal() if grounded else Vector3.UP
	var floor_collider_id := _get_floor_collider_id(grounded, floor_normal)
	if grounded:
		if floor_collider_id > 0:
			_last_floor_collider_id = floor_collider_id
		else:
			# Godot can report a grounded body on a zero-motion tick without a new
			# slide-collision record. Preserve the last confirmed support while
			# grounded; clear it immediately when floor contact is lost.
			floor_collider_id = _last_floor_collider_id
	else:
		_last_floor_collider_id = 0
	var stable_grounded := grounded and not _motion_locked and floor_normal.y >= cos(deg_to_rad(50.0)) and floor_collider_id > 0
	_grounded_ticks = _grounded_ticks + 1 if stable_grounded else 0
	return MotorSnapshot.new(
		grounded,
		vertical_phase,
		landed_now,
		_body.global_position.y < world_fall_limit_y,
		_body.velocity,
		floor_normal,
		_motion_locked,
		_physics_tick,
		_landed_event_id,
		floor_collider_id,
		_grounded_ticks
	)


func _get_floor_collider_id(grounded: bool, floor_normal: Vector3) -> int:
	if not grounded or not is_instance_valid(_body):
		return 0
	var best_alignment := 0.95
	var best_collider_id := 0
	for index in range(_body.get_slide_collision_count()):
		var collision := _body.get_slide_collision(index)
		if not is_instance_valid(collision):
			continue
		var alignment := collision.get_normal().dot(floor_normal)
		if alignment < best_alignment:
			continue
		var collider := collision.get_collider()
		if collider is CollisionObject3D:
			best_alignment = alignment
			best_collider_id = collider.get_instance_id()
	return best_collider_id


func _is_finite_vector(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)
