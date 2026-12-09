extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_anchor_registration_busy_and_disable_lifecycle()
	print("")
	print("TetherableAnchor tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_anchor_registration_busy_and_disable_lifecycle() -> void:
	var resolver := TetherTargetResolver.new()
	root.add_child(resolver)
	var anchor := TetherableAnchor.new()
	anchor.stable_target_id = &"test_anchor"
	root.add_child(anchor)
	anchor.bind_resolver(resolver)
	var generation := resolver.register_tether_target(anchor, &"test_anchor")
	var handle := TetherTargetHandle.new(&"test_anchor", generation, anchor, anchor.global_position)
	_expect(anchor.supports_tether(), "enabled anchor declares tether support")
	_expect(resolver.validate_handle(handle), "anchor registration creates a valid resolver handle")
	anchor.set_tether_busy(true)
	_expect(anchor.is_tether_busy(), "anchor exposes its busy state")
	anchor.set_tether_enabled(false)
	_expect(not anchor.supports_tether() and not resolver.validate_handle(handle), "disabling anchor invalidates active generation handle")
	anchor.set_tether_enabled(true)
	var replacement_generation := resolver.register_tether_target(anchor, &"test_anchor")
	_expect(replacement_generation > generation, "reenabling anchor registers a fresh generation")
	resolver.free()
	anchor.free()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
