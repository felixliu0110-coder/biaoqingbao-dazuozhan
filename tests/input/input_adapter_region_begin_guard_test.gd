extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _adapter: InputAdapter
var _zone: Control
var _intents: Array[InputIntent] = []
var _guard_state: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_guard_state = {"calls": 0, "allow": true}
	_adapter = InputAdapter.new()
	_adapter.consume_captured_events = false
	root.add_child(_adapter)
	_adapter.intent_emitted.connect(_on_intent_emitted)

	_zone = Control.new()
	_zone.position = Vector2.ZERO
	_zone.size = Vector2(200.0, 200.0)
	root.add_child(_zone)

	# TETHER is an independent discrete Action owner. The mutable dictionary
	# keeps the closure's call counter and allow flag observable to every case.
	var begin_guard := func() -> bool:
		_guard_state["calls"] = int(_guard_state.get("calls", 0)) + 1
		return bool(_guard_state.get("allow", false))
	var region_id := _adapter.register_region(
		InputIntent.Action.TETHER,
		_zone,
		20,
		false,
		false,
		0.0,
		begin_guard
	)
	_expect(region_id > 0, "test region registers the independent TETHER action")

	_test_g01_guard_true_emits_begin()
	_test_g02_guard_false_is_capture_only_and_does_not_own_action()
	_test_g03_capture_only_end_emits_nothing()
	_test_g04_capture_only_cancel_emits_nothing()
	_test_g05_busy_check_precedes_guard()
	_test_g06_busy_pointer_release_preserves_first_owner()
	_test_g07_same_adapter_recaptures_after_release()

	print("")
	print("InputAdapter region begin guard tests: %d passed, %d failed" % [_passed, _failed])
	_adapter.free()
	_zone.free()
	quit(0 if _failed == 0 else 1)


func _test_g01_guard_true_emits_begin() -> void:
	_clear_intents()
	_guard_state["allow"] = true
	var calls_before := int(_guard_state["calls"])
	_send_touch(101, true)
	_expect(int(_guard_state["calls"]) == calls_before + 1, "G01: accepted press invokes guard once")
	_expect(_intents.size() == 1, "G01: accepted press emits exactly one intent")
	_expect_intent(0, InputIntent.Phase.BEGIN, 101, "G01: accepted press emits TETHER BEGIN with pointer id")
	_send_touch(101, false)
	_expect(_intents.size() == 2, "G01: accepted release emits one terminal intent")
	_expect_intent(1, InputIntent.Phase.END, 101, "G01: accepted release emits TETHER END with pointer id")


func _test_g02_guard_false_is_capture_only_and_does_not_own_action() -> void:
	_clear_intents()
	_guard_state["allow"] = false
	var calls_before := int(_guard_state["calls"])
	_send_touch(102, true)
	_expect(int(_guard_state["calls"]) == calls_before + 1, "G02: rejected press invokes guard once")
	_expect(_intents.is_empty(), "G02: guard false emits no BEGIN and creates no pulse-triggering intent")

	# A second pointer can acquire the same Action while the rejected pointer
	# remains down, proving capture-only did not occupy the Action owner.
	_guard_state["allow"] = true
	_send_touch(122, true)
	_expect(_intents.size() == 1, "G02: another pointer acquires the Action while capture-only pointer is held")
	_expect_intent(0, InputIntent.Phase.BEGIN, 122, "G02: only the accepted pointer emits BEGIN")
	_send_touch(102, false)
	_expect(_intents.size() == 1, "G02: capture-only pointer release emits no END")
	_send_touch(122, false)
	_expect(_intents.size() == 2, "G02: accepted pointer still receives its END")
	_expect_intent(1, InputIntent.Phase.END, 122, "G02: accepted pointer owns the terminal END")


func _test_g03_capture_only_end_emits_nothing() -> void:
	_clear_intents()
	_guard_state["allow"] = false
	_send_touch(103, true)
	_send_touch(103, false)
	_expect(_intents.is_empty(), "G03: capture-only pointer END emits no END or other intent")


func _test_g04_capture_only_cancel_emits_nothing() -> void:
	_clear_intents()
	_guard_state["allow"] = false
	_send_touch(104, true)
	_send_touch(104, false, true)
	_expect(_intents.is_empty(), "G04: capture-only pointer CANCEL emits no CANCEL or other intent")


func _test_g05_busy_check_precedes_guard() -> void:
	_clear_intents()
	_guard_state["allow"] = true
	var calls_before := int(_guard_state["calls"])
	_send_touch(105, true)
	_expect(int(_guard_state["calls"]) == calls_before + 1, "G05: first pointer invokes guard and acquires TETHER")
	_expect(_intents.size() == 1, "G05: first pointer emits its BEGIN")

	var calls_with_owner := int(_guard_state["calls"])
	_send_touch(106, true)
	_expect(
		int(_guard_state["calls"]) == calls_with_owner,
		"G05: busy second pointer is rejected before the guard closure is called"
	)
	_expect(_intents.size() == 1, "G05: busy second pointer emits no second BEGIN")


func _test_g06_busy_pointer_release_preserves_first_owner() -> void:
	# G05 leaves pointer 105 as the real owner and pointer 106 as capture-only.
	_send_touch(106, false)
	_expect(_intents.size() == 1, "G06: releasing the busy capture-only pointer emits no terminal intent")

	# A third pointer must still see pointer 105 as owner after pointer 106 ends.
	var calls_with_first_owner := int(_guard_state["calls"])
	_send_touch(116, true)
	_expect(
		int(_guard_state["calls"]) == calls_with_first_owner,
		"G06: releasing the busy pointer does not clear the first pointer's Action owner"
	)
	_expect(_intents.size() == 1, "G06: third pointer remains capture-only while first owner is active")
	_send_touch(116, false)
	_expect(_intents.size() == 1, "G06: third pointer release does not emit a terminal intent")

	_send_touch(105, false)
	_expect(_intents.size() == 2, "G06: original owner still emits its terminal intent")
	_expect_intent(1, InputIntent.Phase.END, 105, "G06: original pointer retains ownership through its END")


func _test_g07_same_adapter_recaptures_after_release() -> void:
	_clear_intents()
	_guard_state["allow"] = true
	var calls_before := int(_guard_state["calls"])
	_send_touch(107, true)
	_expect(int(_guard_state["calls"]) == calls_before + 1, "G07: same Adapter invokes guard again after prior owner release")
	_expect(_intents.size() == 1, "G07: new pointer captures the released Action")
	_expect_intent(0, InputIntent.Phase.BEGIN, 107, "G07: recaptured pointer emits BEGIN")
	_send_touch(107, false)
	_expect(_intents.size() == 2, "G07: recaptured pointer completes its lifecycle")
	_expect_intent(1, InputIntent.Phase.END, 107, "G07: recaptured pointer emits END")


func _send_touch(pointer_id: int, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.device = 0
	event.index = pointer_id
	event.position = Vector2(100.0, 100.0)
	event.pressed = pressed
	event.canceled = canceled
	# Drive the same InputEvent entry point used by the runtime _input path.
	_adapter._input(event)


func _expect_intent(index: int, phase: int, pointer_id: int, description: String) -> void:
	if index >= _intents.size():
		_expect(false, description + " (missing intent)")
		return
	var intent := _intents[index]
	_expect(
		intent.action == InputIntent.Action.TETHER
		and intent.phase == phase
		and intent.pointer_id == pointer_id,
		description
	)


func _clear_intents() -> void:
	_intents.clear()


func _on_intent_emitted(intent: InputIntent) -> void:
	_intents.append(intent)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
