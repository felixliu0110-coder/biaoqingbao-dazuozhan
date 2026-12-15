extends Node
## Bridges the player's expression lifecycle to the player's own presentation rig.
## This node does not own expression input or NPC acceptance.

@export var expression_system_path: NodePath = NodePath("../ExpressionSystem")
@export var motion_visual_path: NodePath = NodePath("../Player/VisualRoot/MotionVisual")

var _expression_system: ExpressionSystem
var _motion_visual: AXiaoPlayerMotionVisual
var _preparing_expression_id: StringName = &""
var _preparing_input_sequence: int = 0
var _connected: bool = false


func _ready() -> void:
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_motion_visual = get_node_or_null(motion_visual_path) as AXiaoPlayerMotionVisual
	if not is_instance_valid(_expression_system):
		push_error("ExpressionPoseBridge requires a valid ExpressionSystem at: %s" % expression_system_path)
		set_process(false)
		return
	if not is_instance_valid(_motion_visual):
		push_error("ExpressionPoseBridge requires a valid Player MotionVisual at: %s" % motion_visual_path)
		set_process(false)
		return
	_expression_system.expression_started.connect(_on_expression_started)
	_expression_system.pulse_released.connect(_on_pulse_released)
	_expression_system.expression_cancelled.connect(_on_expression_cancelled)
	_connected = true


func _exit_tree() -> void:
	if is_instance_valid(_motion_visual):
		_motion_visual.clear_preparing_pose()
	if not _connected or not is_instance_valid(_expression_system):
		return
	if _expression_system.expression_started.is_connected(_on_expression_started):
		_expression_system.expression_started.disconnect(_on_expression_started)
	if _expression_system.pulse_released.is_connected(_on_pulse_released):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	if _expression_system.expression_cancelled.is_connected(_on_expression_cancelled):
		_expression_system.expression_cancelled.disconnect(_on_expression_cancelled)
	_connected = false


func _on_expression_started(expression_id: StringName, input_sequence: int) -> void:
	_handle_expression_started(expression_id, input_sequence)


func _on_pulse_released(
	_pulse_token: StringName,
	expression_id: StringName,
	input_sequence: int,
	_actor_id: String
) -> void:
	_handle_pulse_released(expression_id, input_sequence)


func _on_expression_cancelled(
	expression_id: StringName,
	input_sequence: int,
	_reason: int
) -> void:
	_handle_expression_cancelled(expression_id, input_sequence)


func _handle_expression_started(expression_id: StringName, input_sequence: int) -> void:
	if not is_instance_valid(_motion_visual):
		return
	if expression_id != ExpressionIds.LAUGH and expression_id != ExpressionIds.SKEPTIC:
		return
	if input_sequence <= 0 or input_sequence <= _preparing_input_sequence:
		return
	if not _preparing_expression_id.is_empty():
		_motion_visual.clear_preparing_pose()
	_preparing_expression_id = expression_id
	_preparing_input_sequence = input_sequence
	if not _motion_visual.set_preparing_pose(expression_id):
		_preparing_expression_id = &""
		_preparing_input_sequence = 0
		push_error("ExpressionPoseBridge received an unsupported preparation expression: %s" % expression_id)


func _handle_pulse_released(expression_id: StringName, input_sequence: int) -> void:
	if not _matches_preparation(expression_id, input_sequence):
		return
	# Synchronous, ordered handoff: preparation is removed before the one-shot pulse starts.
	_motion_visual.clear_preparing_pose()
	_preparing_expression_id = &""
	_preparing_input_sequence = 0
	_motion_visual.play_pose(expression_id)


func _handle_expression_cancelled(expression_id: StringName, input_sequence: int) -> void:
	if not _matches_preparation(expression_id, input_sequence):
		return
	_motion_visual.clear_preparing_pose()
	_preparing_expression_id = &""
	_preparing_input_sequence = 0


func _matches_preparation(expression_id: StringName, input_sequence: int) -> bool:
	return (
		is_instance_valid(_motion_visual)
		and not _preparing_expression_id.is_empty()
		and expression_id == _preparing_expression_id
		and input_sequence == _preparing_input_sequence
	)
