extends SceneTree

var _passed: int = 0
var _failed: int = 0

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var packed := load("res://scenes/encounters/little_timid_root_gorge.tscn") as PackedScene
	_expect(is_instance_valid(packed), "root gorge scene loads with companion behavior")
	if not is_instance_valid(packed):
		quit(1)
		return
	var encounter := packed.instantiate()
	root.add_child(encounter)
	await process_frame
	var companion := encounter.get_node("Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(companion), "little timid companion instance exists")
	var run_id := StringName("companion_behavior_test:1")
	_expect(companion.begin_run(run_id), "companion accepts a non-empty run")
	_expect(companion.get_state() == LittleTimidCompanion.State.OBSERVING, "new run begins in observing state")
	_expect(not companion.set_player_tether_active(true, &"stale_run"), "companion rejects stale run tether input")
	_expect(not companion.is_anchor_fact_active(), "stale tether cannot create anchor fact")
	companion.set_wind_state(&"GUST", 0.9, run_id)
	companion.set_player_tether_active(true, run_id)
	for i in range(5):
		companion.advance_behavior(0.1)
	_expect(companion.get_state() == LittleTimidCompanion.State.ALERTED, "unsafe gust prevents approach")
	companion.set_wind_state(&"WEAK", 0.12, run_id)
	for i in range(100):
		companion.advance_behavior(0.1)
	_expect(companion.is_anchor_fact_active(), "safe tethered behavior reaches and settles at fixed anchor")
	_expect(companion.get_state() == LittleTimidCompanion.State.FIXED_ANCHOR_ACTIVE, "fixed contribution has an explicit active state")
	_expect(companion.set_player_tether_active(false, run_id), "player may release tether after companion has fixed the anchor")
	_expect(companion.is_anchor_fact_active(), "completed companion contribution persists independently of player tether")
	companion.set_wind_state(&"GUST", 0.95, run_id)
	_expect(companion.is_anchor_fact_active(), "wind changes do not falsify the companion's physical holding fact")
	companion.end_run(run_id)
	_expect(not companion.is_anchor_fact_active(), "run end revokes temporary companion contribution")
	_expect(not companion.set_player_tether_active(true, run_id), "ended run rejects late tether input")

	var runtime_host_scene := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	var runtime_host := runtime_host_scene.instantiate()
	root.add_child(runtime_host)
	await process_frame
	runtime_host.get_node("World/TetherAnchor").queue_free()
	await process_frame
	var resolver := runtime_host.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := runtime_host.get_node("TetherSessionController") as TetherSessionController
	var player := runtime_host.get_node("Player") as Node3D
	var motor := runtime_host.get_node("Player/CharacterMotor") as CharacterMotor
	var encounter2 := packed.instantiate()
	runtime_host.add_child(encounter2)
	await process_frame
	await physics_frame
	var controller2 := encounter2.get_node("RouteEvidence/EncounterController") as LittleTimidEncounterController
	var companion2 := encounter2.get_node("Characters/LittleTimid") as LittleTimidCompanion
	var bridge2 := encounter2.get_node("Mechanisms/RootBridge") as RootBridgeController
	_expect(controller2.bind_runtime(tether, resolver, player, motor), "encounter controller binds parent-owned runtime services")
	controller2.begin_run()
	var begin := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 1, InputIntent.Source.TOUCH, 0, 71, Time.get_ticks_usec(), InputIntent.CancelReason.NONE)
	tether.handle_tether_intent(begin)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "integration TETHER BEGIN resolves an encounter vine anchor")
	for i in range(100):
		companion2.advance_behavior(0.1)
	_expect(companion2.is_anchor_fact_active(), "valid TETHER snapshots drive companion to its anchor through encounter authority")
	_expect(bridge2.get_state() == RootBridgeController.State.PASSAGE_STABLE, "bridge opens only after behavior-confirmed companion fact")
	controller2.abort_run(&"integration_cleanup")
	_expect(not companion2.is_anchor_fact_active(), "encounter abort revokes integrated companion fact")
	_expect(bridge2.get_state() == RootBridgeController.State.UNSTABLE, "encounter abort closes bridge state")
	runtime_host.free()
	encounter.free()
	print("")
	print("Little Timid companion behavior tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
