extends RefCounted
class_name TetherSnapshot
## Read-only-by-contract result of one tether session physics tick.

var session_id: StringName = &""
var context_id: StringName = &""
var target_id: StringName = &""
var active: bool = false
var physics_tick: int = 0
var player_endpoint: Vector3 = Vector3.ZERO
var anchor_endpoint: Vector3 = Vector3.ZERO
var distance: float = 0.0
var normalized_tension: float = 0.0
var direction_to_anchor: Vector3 = Vector3.ZERO
var validity: StringName = &"inactive"


func _init(
	p_session_id: StringName = &"",
	p_context_id: StringName = &"",
	p_target_id: StringName = &"",
	p_active: bool = false,
	p_physics_tick: int = 0,
	p_player_endpoint: Vector3 = Vector3.ZERO,
	p_anchor_endpoint: Vector3 = Vector3.ZERO,
	p_distance: float = 0.0,
	p_normalized_tension: float = 0.0,
	p_direction_to_anchor: Vector3 = Vector3.ZERO,
	p_validity: StringName = &"inactive"
) -> void:
	session_id = p_session_id
	context_id = p_context_id
	target_id = p_target_id
	active = p_active
	physics_tick = p_physics_tick
	player_endpoint = p_player_endpoint
	anchor_endpoint = p_anchor_endpoint
	distance = p_distance
	normalized_tension = p_normalized_tension
	direction_to_anchor = p_direction_to_anchor
	validity = p_validity


func duplicate_snapshot() -> TetherSnapshot:
	return TetherSnapshot.new(
		session_id,
		context_id,
		target_id,
		active,
		physics_tick,
		player_endpoint,
		anchor_endpoint,
		distance,
		normalized_tension,
		direction_to_anchor,
		validity
	)
