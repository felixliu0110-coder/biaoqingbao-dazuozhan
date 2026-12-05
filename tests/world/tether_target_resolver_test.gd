extends SceneTree

class TetherableNode extends Node3D:
	var busy: bool = false
	var supported: bool = true

	func supports_tether() -> bool:
		return supported

	func get_tether_point() -> Vector3:
		return global_position

	func is_tether_busy() -> bool:
		return busy


class AlwaysVisibleResolver extends TetherTargetResolver:
	func _has_line_of_sight(_target: Node3D, _origin: Vector3, _destination: Vector3, _actor: Node3D) -> bool:
		return true


var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_generation_handle_invalidates_on_unregister()
	_test_replacement_target_gets_new_generation()
	_test_resolver_selects_best_candidate_deterministically()
	_test_resolver_rejects_busy_and_unsupported_targets()
	_test_resolver_rejects_out_of_range_and_invalid_input()
	print("")
	print("TetherTargetResolver tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_generation_handle_invalidates_on_unregister() -> void:
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var target := TetherableNode.new()
	root.add_child(target)
	var generation := resolver.register_tether_target(target, &"root_anchor")
	var handle := TetherTargetHandle.new(&"root_anchor", generation, target, target.global_position)
	_expect(generation > 0, "registered tether target receives generation")
	_expect(resolver.validate_handle(handle), "current tether handle validates")
	resolver.unregister_tether_target(&"root_anchor")
	_expect(not resolver.validate_handle(handle), "unregister invalidates previous tether handle")
	resolver.free()
	target.free()


func _test_replacement_target_gets_new_generation() -> void:
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var first := TetherableNode.new()
	root.add_child(first)
	var first_generation := resolver.register_tether_target(first, &"replaceable_anchor")
	var first_handle := TetherTargetHandle.new(&"replaceable_anchor", first_generation, first)
	resolver.unregister_tether_target(&"replaceable_anchor")
	var second := TetherableNode.new()
	root.add_child(second)
	var second_generation := resolver.register_tether_target(second, &"replaceable_anchor")
	var second_handle := TetherTargetHandle.new(&"replaceable_anchor", second_generation, second)
	_expect(second_generation > first_generation, "replacement registration advances generation")
	_expect(not resolver.validate_handle(first_handle), "old instance handle cannot validate after replacement")
	_expect(resolver.validate_handle(second_handle), "new instance handle validates")
	resolver.free()
	first.free()
	second.free()


func _test_resolver_selects_best_candidate_deterministically() -> void:
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var actor := Node3D.new()
	root.add_child(actor)
	var far := TetherableNode.new()
	far.position = Vector3(0.0, 0.0, -4.0)
	root.add_child(far)
	var near := TetherableNode.new()
	near.position = Vector3(0.0, 0.0, -2.0)
	root.add_child(near)
	resolver.register_tether_target(far, &"far_anchor")
	resolver.register_tether_target(near, &"near_anchor")
	var result := resolver.resolve_target(Vector3.ZERO, Vector3.FORWARD, 6.0, 25.0, actor)
	_expect(bool(result.get("resolved", false)), "valid tether anchor resolves")
	if bool(result.get("resolved", false)):
		var handle: TetherTargetHandle = result.get("handle")
		_expect(handle.target == near, "resolver prefers nearer anchor at equal alignment")
		_expect(resolver.validate_handle(handle), "resolved handle validates against registry")
	resolver.free()
	actor.free()
	far.free()
	near.free()


func _test_resolver_rejects_busy_and_unsupported_targets() -> void:
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var actor := Node3D.new()
	root.add_child(actor)
	var busy := TetherableNode.new()
	busy.position = Vector3(0.0, 0.0, -2.0)
	busy.busy = true
	root.add_child(busy)
	resolver.register_tether_target(busy, &"busy_anchor")
	var busy_result := resolver.resolve_target(Vector3.ZERO, Vector3.FORWARD, 5.0, 30.0, actor)
	_expect(not bool(busy_result.get("resolved", true)), "busy anchor is not selected")
	_expect(busy_result.get("failure") == &"target_busy", "busy anchor returns target_busy")
	resolver.unregister_tether_target(&"busy_anchor")
	var unsupported := TetherableNode.new()
	unsupported.supported = false
	root.add_child(unsupported)
	_expect(resolver.register_tether_target(unsupported, &"unsupported_anchor") == 0, "unsupported target cannot register")
	resolver.free()
	actor.free()
	busy.free()
	unsupported.free()


func _test_resolver_rejects_out_of_range_and_invalid_input() -> void:
	var resolver := AlwaysVisibleResolver.new()
	root.add_child(resolver)
	var actor := Node3D.new()
	root.add_child(actor)
	var target := TetherableNode.new()
	target.position = Vector3(0.0, 0.0, -8.0)
	root.add_child(target)
	resolver.register_tether_target(target, &"distant_anchor")
	var distant := resolver.resolve_target(Vector3.ZERO, Vector3.FORWARD, 4.0, 30.0, actor)
	_expect(distant.get("failure") == &"out_of_range", "distant anchor is rejected")
	var invalid_direction := resolver.resolve_target(Vector3.ZERO, Vector3.ZERO, 4.0, 30.0, actor)
	_expect(invalid_direction.get("failure") == &"out_of_range", "zero aim direction is rejected")
	resolver.free()
	actor.free()
	target.free()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
