extends Node3D
class_name TestExpressionTarget
## TargetResolver / WorldInteraction 自动化测试目标。

var supported_expression: StringName = &"laugh"
var busy: bool = false
var accept_requests: bool = true
var receive_count: int = 0
var received_tokens: Dictionary = {}


func supports_expression(expression_id: StringName) -> bool:
	return expression_id == supported_expression


func is_expression_target_busy() -> bool:
	return busy


func get_expression_point() -> Vector3:
	return global_position


func can_receive_expression(expression_id: StringName) -> bool:
	return (
		not busy
		and accept_requests
		and expression_id == supported_expression
	)


func receive_expression(pulse_token: StringName, expression_id: StringName) -> bool:
	if received_tokens.has(pulse_token) or not can_receive_expression(expression_id):
		return false
	received_tokens[pulse_token] = true
	receive_count += 1
	return true
