extends RefCounted
class_name MotorSnapshot
## CharacterMotor 在物理 tick 结束时发布的只读事实快照。

enum VerticalPhase {
	GROUNDED,
	RISING,
	FALLING
}

var grounded: bool = false
var vertical_phase: int = VerticalPhase.FALLING
var landed_event: bool = false
var landed_event_id: int = 0
var falling_out_of_bounds: bool = false
var velocity_snapshot: Vector3 = Vector3.ZERO
var floor_normal: Vector3 = Vector3.UP
var motion_locked: bool = false
var physics_tick: int = 0
var floor_collider_id: int = 0
var grounded_ticks: int = 0


func _init(
	p_grounded: bool = false,
	p_vertical_phase: int = VerticalPhase.FALLING,
	p_landed_event: bool = false,
	p_falling_out_of_bounds: bool = false,
	p_velocity_snapshot: Vector3 = Vector3.ZERO,
	p_floor_normal: Vector3 = Vector3.UP,
	p_motion_locked: bool = false,
	p_physics_tick: int = 0,
	p_landed_event_id: int = 0,
	p_floor_collider_id: int = 0,
	p_grounded_ticks: int = 0
) -> void:
	grounded = p_grounded
	vertical_phase = p_vertical_phase
	landed_event = p_landed_event
	landed_event_id = p_landed_event_id
	floor_collider_id = p_floor_collider_id
	grounded_ticks = p_grounded_ticks
	falling_out_of_bounds = p_falling_out_of_bounds
	velocity_snapshot = p_velocity_snapshot
	floor_normal = p_floor_normal
	motion_locked = p_motion_locked
	physics_tick = p_physics_tick


func duplicate_snapshot() -> MotorSnapshot:
	return MotorSnapshot.new(
		grounded,
		vertical_phase,
		landed_event,
		falling_out_of_bounds,
		velocity_snapshot,
		floor_normal,
		motion_locked,
		physics_tick,
		landed_event_id,
		floor_collider_id,
		grounded_ticks
	)
