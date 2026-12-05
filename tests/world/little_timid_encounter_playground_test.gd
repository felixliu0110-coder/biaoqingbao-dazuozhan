extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/little_timid_encounter_playground.tscn") as PackedScene
	_expect(is_instance_valid(packed), "playground scene resource loads")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame

	var encounter := scene.get_node("LittleTimidRootGorge/RouteEvidence/EncounterController") as LittleTimidEncounterController
	var tether := scene.get_node("TetherSessionController") as TetherSessionController
	var controls := scene.get_node("HUD/TouchControls") as TouchControls
	var near_anchor := scene.get_node("LittleTimidRootGorge/Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	var far_anchor := scene.get_node("LittleTimidRootGorge/Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	var bridge := scene.get_node("LittleTimidRootGorge/Mechanisms/RootBridge") as RootBridgeController
	var companion := scene.get_node("LittleTimidRootGorge/Characters/LittleTimid") as LittleTimidCompanion

	_expect(is_instance_valid(encounter), "playground composes the real encounter controller")
	_expect(is_instance_valid(tether) and is_instance_valid(controls), "playground composes real TETHER service and touch controls")
	_expect(encounter.is_run_active() and not encounter.get_run_id().is_empty(), "host binds services and starts a valid encounter run")
	_expect(tether.get("_context_id") == encounter.get_run_id() and tether.get("_context_active"), "TETHER session context is bound to the active encounter run")
	_expect(controls.get("_ability_action") == InputIntent.Action.TETHER and controls.get("_ability_label") == "牵念", "on-device ability region starts in TETHER mode")
	_expect(is_instance_valid(near_anchor) and near_anchor.supports_tether(), "near vine anchor is registered as a TETHER target")
	_expect(is_instance_valid(far_anchor) and far_anchor.supports_tether(), "far vine anchor is registered as a TETHER target")
	_expect(is_instance_valid(bridge) and bridge.get_run_id() == encounter.get_run_id(), "root bridge receives the same active run")
	_expect(is_instance_valid(companion) and companion.get_run_id() == encounter.get_run_id(), "Little Timid companion receives the same active run")

	scene.free()
	print("")
	print("Little Timid encounter playground tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
