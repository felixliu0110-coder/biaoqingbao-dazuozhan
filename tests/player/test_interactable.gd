extends Node3D
class_name TestInteractable
## InteractionSystem 自动化测试目标。

var available: bool = true
var accept_requests: bool = true
var request_count: int = 0
var last_sequence: int = 0


func can_interact(_actor: Node3D) -> bool:
	return available


func get_interaction_point() -> Vector3:
	return global_position + Vector3.UP


func get_interaction_label() -> StringName:
	return &"调查"


func request_interaction(_actor: Node3D, sequence: int) -> bool:
	request_count += 1
	last_sequence = sequence
	return accept_requests
