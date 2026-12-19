extends Node
class_name ExpressionAbilityController
## Contextual expressions take priority; self-only abilities are used only when no target accepts the pulse.

const LAUGH_HOP_IMPULSE: float = 4.2
const REVEAL_RADIUS: float = 8.0
const REVEAL_DURATION: float = 4.0
const REVEAL_SCALE: float = 1.35
const REVEAL_GROUP: StringName = &"skeptic_revealable"

@export var expression_system_path: NodePath
@export var motor_path: NodePath
@export var player_path: NodePath
@export var world_interaction_path: NodePath

var _expression_system: ExpressionSystem
var _motor: CharacterMotor
var _player: Node3D
var _world_interaction: WorldInteraction
var _handled_pulses: Dictionary = {}
var _revealed: Dictionary = {}
var _reveal_time_left: float = 0.0


func _ready() -> void:
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_player = get_node_or_null(player_path) as Node3D
	_world_interaction = get_node_or_null(world_interaction_path) as WorldInteraction
	if is_instance_valid(_expression_system):
		_expression_system.pulse_released.connect(_on_pulse_released)


func _exit_tree() -> void:
	if is_instance_valid(_expression_system) and _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	_restore_revealed()


func _process(delta: float) -> void:
	if _reveal_time_left <= 0.0:
		return
	_reveal_time_left -= delta
	if _reveal_time_left <= 0.0:
		_restore_revealed()


func _on_pulse_released(pulse_token: StringName, expression_id: StringName, _input_sequence: int, _actor_id: String) -> void:
	if _handled_pulses.has(pulse_token):
		return
	_handled_pulses[pulse_token] = true
	call_deferred("_dispatch_self_ability", pulse_token, expression_id)


func _dispatch_self_ability(pulse_token: StringName, expression_id: StringName) -> void:
	if is_instance_valid(_world_interaction):
		var result := _world_interaction.get_result(pulse_token)
		if not result.is_empty():
			if int(result.get("status", WorldInteraction.Status.REJECTED)) == WorldInteraction.Status.ACCEPTED:
				return
			var reason: StringName = result.get("reason", &"")
			if reason not in [&"no_target", &"out_of_range", &"occluded", &"unsupported", &"resolution_failed"]:
				return
	if expression_id == ExpressionIds.LAUGH:
		_apply_laugh_hop(pulse_token)
	elif expression_id == ExpressionIds.SKEPTIC:
		_apply_skeptic_reveal()


func _apply_laugh_hop(pulse_token: StringName) -> void:
	if not is_instance_valid(_motor):
		return
	if not _motor.get_snapshot().grounded:
		return
	_motor.try_apply_external_impulse(
		Vector3.UP * LAUGH_HOP_IMPULSE,
		StringName("laugh_hop:%s" % pulse_token)
	)


func _apply_skeptic_reveal() -> void:
	if not is_instance_valid(_player):
		return
	_reveal_time_left = REVEAL_DURATION
	for node in get_tree().get_nodes_in_group(REVEAL_GROUP):
		var target := node as Node3D
		if not is_instance_valid(target):
			continue
		if target.global_position.distance_to(_player.global_position) > REVEAL_RADIUS:
			continue
		if not _revealed.has(target):
			_revealed[target] = [target.scale, target.visible]
		target.visible = true
		target.scale = (_revealed[target][0] as Vector3) * REVEAL_SCALE


func _restore_revealed() -> void:
	for target in _revealed:
		if is_instance_valid(target):
			(target as Node3D).scale = _revealed[target][0]
			(target as Node3D).visible = _revealed[target][1]
	_revealed.clear()
	_reveal_time_left = 0.0
