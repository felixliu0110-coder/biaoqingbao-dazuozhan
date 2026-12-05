extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed), "player runtime lab scene loads")
	if not is_instance_valid(packed):
		quit(1)
		return
	var host := packed.instantiate()
	root.add_child(host)
	await process_frame
	await physics_frame

	var resolver := host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := host.get_node("TetherSessionController") as TetherSessionController
	var player := host.get_node("Player") as Node3D
	var motor := host.get_node("Player/CharacterMotor") as CharacterMotor
	host.get_node("World/TetherAnchor").queue_free()
	await process_frame

	var encounter_packed := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(encounter_packed), "root gorge encounter scene loads")
	if not is_instance_valid(encounter_packed):
		host.free()
		quit(1)
		return
	var encounter := encounter_packed.instantiate()
	host.add_child(encounter)
	await process_frame
	var controller := encounter.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var near_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	var far_anchor := encounter.get_node("Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	_expect(is_instance_valid(controller), "encounter controller exists")
	_expect(controller.bind_runtime(tether, resolver, player, motor), "encounter accepts parent-owned player services")
	_expect(near_anchor.supports_tether() and far_anchor.supports_tether(), "both encounter vine anchors register through injected resolver")

	var first_run := controller.begin_run()
	_expect(not first_run.is_empty() and controller.is_run_active(), "begin_run creates an active encounter context")
	_expect(first_run == tether_context(tether), "encounter run context is installed in tether authority")

	var intent := InputIntent.new(
		InputIntent.Action.TETHER,
		InputIntent.Phase.BEGIN,
		Vector2.ZERO,
		1,
		InputIntent.Source.TOUCH,
		0,
		51,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)
	tether.handle_tether_intent(intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "active encounter allows tether BEGIN against its anchor")
	controller.abort_run(&"test_reset")
	_expect(not controller.is_run_active(), "abort_run closes encounter run")
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "aborting encounter immediately cancels active tether session")
	_expect(tether.get_last_snapshot().active == false, "aborting encounter publishes inactive tether snapshot")

	var second_run := controller.begin_run()
	_expect(not second_run.is_empty() and second_run != first_run, "retry creates a fresh non-reused run context")
	tether.handle_tether_intent(intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "fresh run can establish a new tether session")
	controller.finish_run()
	_expect(tether.get_state() == TetherSessionController.State.IDLE, "finishing encounter closes any active tether session")

	host.free()
	print("")
	print("Little Timid encounter runtime tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func tether_context(controller: TetherSessionController) -> StringName:
	return controller._context_id


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
