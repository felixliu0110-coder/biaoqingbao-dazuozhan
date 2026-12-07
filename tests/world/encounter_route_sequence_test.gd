extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _selected_events: int = 0
var _completed_events: int = 0
var _advanced_events: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var sequence := EncounterRouteSequence.new()
	_expect(not sequence.configure_routes({}), "empty route table is rejected")
	_expect(sequence.configure_routes({
		&"direct_bridge": [&"direct_entry", &"bridge_commit", &"east_exit"],
		&"observation_detour": [&"observation_entry", &"observation_stand", &"root_branch_pass", &"anchor_side_arrival", &"bridge_commit", &"east_exit"]
	}), "two authored routes with a shared bridge segment are accepted")
	sequence.route_selected.connect(_on_route_selected)
	sequence.gate_advanced.connect(_on_gate_advanced)
	sequence.route_completed.connect(_on_route_completed)
	_expect(not sequence.begin_run(&""), "empty run identity is rejected")
	_expect(sequence.begin_run(&"run_a"), "valid run begins")
	_expect(not sequence.consume_gate(&"bridge_commit", &"run_a"), "shared downstream gate cannot start a route")
	_expect(not sequence.consume_gate(&"direct_entry", &"stale_run"), "stale run gate evidence is rejected")
	_expect(sequence.consume_gate(&"direct_entry", &"run_a"), "direct route locks on its unique first gate")
	_expect(sequence.get_selected_route_id() == &"direct_bridge", "selected route identity is stable")
	_expect(sequence.get_next_gate_id() == &"bridge_commit", "next required gate is exposed")
	_expect(not sequence.consume_gate(&"east_exit", &"run_a"), "skipping the bridge commit gate is rejected")
	_expect(not sequence.consume_gate(&"observation_stand", &"run_a"), "gates from the other route cannot be mixed in")
	_expect(sequence.get_selected_route_id() == &"direct_bridge", "invalid mixed evidence does not switch the locked route")
	_expect(sequence.consume_gate(&"bridge_commit", &"run_a"), "direct route accepts its next ordered gate")
	_expect(sequence.consume_gate(&"east_exit", &"run_a"), "direct route completes at its authored exit")
	_expect(sequence.get_completed_route_id() == &"direct_bridge", "completed route is reported exactly")
	_expect(not sequence.consume_gate(&"east_exit", &"run_a"), "completed route cannot be replayed")
	_expect(_selected_events == 1 and _completed_events == 1, "selection and completion each emit once")
	sequence.end_run(&"stale_run")
	_expect(sequence.is_run_active(), "stale run cannot end the active route context")
	sequence.end_run(&"run_a")
	_expect(not sequence.is_run_active(), "matching run end clears temporary route evidence")
	var advanced_before_observation := _advanced_events
	_expect(sequence.begin_run(&"run_b"), "fresh run can begin")
	_expect(sequence.consume_gate(&"observation_entry", &"run_b"), "observation route can be selected in a fresh run")
	_expect(sequence.consume_gate(&"observation_stand", &"run_b"), "observation stand advances in order")
	_expect(_advanced_events == advanced_before_observation + 2, "accepted route gates emit one ordered advancement event each")
	_expect(not sequence.consume_gate(&"root_branch_pass", &"run_a"), "previous run cannot advance the new route")
	_expect(sequence.consume_gate(&"root_branch_pass", &"run_b"), "root branch advances the observation route")
	_expect(sequence.consume_gate(&"anchor_side_arrival", &"run_b"), "anchor side advances the observation route")
	_expect(sequence.consume_gate(&"bridge_commit", &"run_b"), "shared bridge gate is valid after observation route gates")
	_expect(sequence.consume_gate(&"east_exit", &"run_b"), "observation route completes at the common exit")
	_expect(sequence.get_completed_route_id() == &"observation_detour", "observation route identity is preserved")
	sequence.end_run()
	_expect(not sequence.consume_gate(&"direct_entry", &"run_b"), "ended run rejects late gate evidence")

	var invalid := EncounterRouteSequence.new()
	_expect(not invalid.configure_routes({
		&"route_a": [&"same_start", &"a_exit"],
		&"route_b": [&"same_start", &"b_exit"]
	}), "ambiguous route start gates are rejected")
	_expect(not invalid.configure_routes({&"route_a": [&"only_one_gate"]}), "route with fewer than two gates is rejected")
	_expect(not invalid.configure_routes({&"route_a": [&"entry", &"entry"]}), "duplicate gate inside one route is rejected")

	print("")
	print("EncounterRouteSequence tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _on_route_selected(_route_id: StringName, _run_id: StringName) -> void:
	_selected_events += 1


func _on_route_completed(_route_id: StringName, _run_id: StringName) -> void:
	_completed_events += 1


func _on_gate_advanced(_gate_id: StringName, _route_id: StringName, _run_id: StringName) -> void:
	_advanced_events += 1


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
