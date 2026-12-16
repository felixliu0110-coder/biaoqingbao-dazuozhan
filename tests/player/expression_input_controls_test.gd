
extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _intents: Array[InputIntent] = []
var _routed_expression_intents: Array[InputIntent] = []
var _rejections: Array[Dictionary] = []
var _selection_requests: Array[StringName] = []
var _pulse_releases: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1152, 648)

	await _test_eic_01_gui_select_laugh()
	await _test_eic_02_gui_select_skeptic()
	await _test_eic_03_release_region_gesture_lifecycle()
	await _test_eic_04_unsupported_expression_is_rejected()

	print("")
	print("Expression input controls tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_eic_01_gui_select_laugh() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-01: runtime fixture is available")
		return

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var entry_button := controls.get("_expression_entry_button") as Button
	var laugh_option := controls.get("_laugh_option_button") as Button

	_selection_requests.clear()
	_expect(is_instance_valid(entry_button) and entry_button.visible, "EIC-01: menu starts closed with the entry visible")
	_expect(is_instance_valid(laugh_option) and not laugh_option.visible, "EIC-01: LAUGH option is hidden while the menu is closed")

	controls.call("_on_expression_entry_pressed")
	_expect(laugh_option.visible, "EIC-01: opening the menu shows the LAUGH option")

	controls.call("_on_laugh_option_pressed")
	_expect(
		_selection_requests.size() == 1 and _selection_requests[0] == ExpressionIds.LAUGH,
		"EIC-01: LAUGH selection emits exactly one selection request"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.LAUGH,
		"EIC-01: GUI LAUGH selection equips LAUGH"
	)
	_expect(
		entry_button.visible and not laugh_option.visible,
		"EIC-01: selection closes the menu and hides the option"
	)
	_expect(
		expression._active_input_sequence == 0,
		"EIC-01: GUI selection does not open an active expression lifecycle"
	)
	_expect(_intents.is_empty(), "EIC-01: GUI selection emits no Adapter Intent")
	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"EIC-01: GUI selection does not acquire an EXPRESSION owner"
	)
	_expect(
		_routed_expression_intents.is_empty(),
		"EIC-01: GUI selection delivers no Router expression phase"
	)

	await _finish_fixture(fixture)


func _test_eic_02_gui_select_skeptic() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-02: runtime fixture is available")
		return

	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var skeptic_option := controls.get("_skeptic_option_button") as Button

	_selection_requests.clear()

	# Equip LAUGH first through the GUI, then switch to SKEPTIC.
	controls.call("_on_expression_entry_pressed")
	controls.call("_on_laugh_option_pressed")
	_expect(
		expression.equipped_expression_id == ExpressionIds.LAUGH,
		"EIC-02: GUI first equips LAUGH before the SKEPTIC switch"
	)

	controls.call("_on_expression_entry_pressed")
	controls.call("_on_skeptic_option_pressed")
	_expect(
		_selection_requests.size() == 2 and _selection_requests[1] == ExpressionIds.SKEPTIC,
		"EIC-02: SKEPTIC selection appends exactly one request"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.SKEPTIC,
		"EIC-02: GUI SKEPTIC selection equips SKEPTIC"
	)
	_expect(
		is_instance_valid(skeptic_option) and not skeptic_option.visible,
		"EIC-02: SKEPTIC option hides again after selection"
	)

	var controls_source := FileAccess.get_file_as_string(
		"res://scripts/input/touch_controls.gd"
	)
	_expect(
		controls_source.contains(
			"and _expression_system.equipped_expression_id == ExpressionIds.LAUGH"
		),
		"EIC-02: LAUGH selected state is derived from equipped_expression_id"
	)
	_expect(
		controls_source.contains(
			"and _expression_system.equipped_expression_id == ExpressionIds.SKEPTIC"
		),
		"EIC-02: SKEPTIC selected state is derived from equipped_expression_id"
	)

	await _finish_fixture(fixture)


func _test_eic_03_release_region_gesture_lifecycle() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-03: runtime fixture is available")
		return

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var release_zone := controls.get("_release_zone") as Control
	var center := _region_center(release_zone)

	_pulse_releases.clear()

	_send_touch(adapter, 11, center, true)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.EXPRESSION, 11),
		"EIC-03: real release touch acquires EXPRESSION ownership"
	)
	_expect(
		_expect_pointer_action(adapter, 11, InputIntent.Action.EXPRESSION),
		"EIC-03: real release touch stores the correct pointer action"
	)

	await _settle()

	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH,
		"EIC-03: real touch reaches ExpressionSystem and activates the equipped expression"
	)
	_expect(
		expression._active_input_sequence > 0,
		"EIC-03: ExpressionSystem records the active input sequence"
	)
	_expect(
		expression._active_actor_id == "player",
		"EIC-03: Bridge forwards the Player actor identity"
	)
	_expect(
		not expression._active_owner_key.is_empty(),
		"EIC-03: ExpressionSystem records the originating input owner"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.BEGIN, 11) == 1,
		"EIC-03: Router delivers exactly one EXPRESSION BEGIN"
	)

	_send_touch(adapter, 11, center, false)
	await _settle()

	_expect(
		expression._active_input_sequence == 0,
		"EIC-03: release closes the ExpressionSystem lifecycle"
	)
	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"EIC-03: release clears the EXPRESSION owner"
	)
	_expect(
		_find_pointer_record(adapter, 11).is_empty(),
		"EIC-03: release clears its pointer record"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.END, 11) == 1,
		"EIC-03: Router delivers the matching EXPRESSION END"
	)
	_expect(
		_pulse_releases.size() == 1
		and StringName(_pulse_releases[0].get("expression_id", &"")) == ExpressionIds.LAUGH
		and String(_pulse_releases[0].get("actor_id", "")) == "player",
		"EIC-03: released expression emits one pulse_released with the Player identity"
	)

	await _finish_fixture(fixture)


func _test_eic_04_unsupported_expression_is_rejected() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-04: runtime fixture is available")
		return

	var expression := fixture["expression"] as ExpressionSystem
	var before := expression.equipped_expression_id
	_rejections.clear()

	var accepted := expression.request_expression_selection(&"unsupported_test_expression", "player")

	_expect(not accepted, "EIC-04: unsupported expression type is rejected")
	_expect(
		expression.equipped_expression_id == before,
		"EIC-04: rejected expression type does not change the equipped expression"
	)
	_expect(
		not _rejections.is_empty()
		and StringName(_rejections.back().get("code", &"")) == &"unsupported_expression",
		"EIC-04: unsupported expression emits the rejection diagnostic"
	)

	var controls_source := FileAccess.get_file_as_string(
		"res://scripts/input/touch_controls.gd"
	)
	var ids_source := FileAccess.get_file_as_string(
		"res://scripts/player/expression_ids.gd"
	)

	_expect(
		controls_source.count("InputIntent.Action.EXPRESSION") == 1,
		"EIC-04: TouchControls registers exactly one EXPRESSION region (the release region)"
	)
	_expect(
		controls_source.contains("_release_zone")
		and controls_source.contains("_expression_entry_button")
		and not controls_source.contains("_on_laugh_begin_guard")
		and not controls_source.contains("_on_skeptic_begin_guard"),
		"EIC-04: release region and GUI entry are present, old begin guards are gone"
	)
	_expect(
		ids_source.contains("const LAUGH")
		and ids_source.contains("const SKEPTIC")
		and ids_source.count("const ") == 2,
		"EIC-04: ExpressionIds declares exactly the two supported expression IDs"
	)
	_expect(
		controls_source.contains(
			"and _expression_system.equipped_expression_id == ExpressionIds.LAUGH"
		)
		and controls_source.contains(
			"and _expression_system.equipped_expression_id == ExpressionIds.SKEPTIC"
		),
		"EIC-04: selected-state derivation remains tied to equipped_expression_id"
	)

	await _finish_fixture(fixture)


func _make_fixture() -> Dictionary:
	_intents.clear()
	_routed_expression_intents.clear()
	_rejections.clear()
	_selection_requests.clear()
	_pulse_releases.clear()

	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	if not is_instance_valid(packed):
		push_error("EIC fixture: player_runtime_lab.tscn failed to load.")
		return {}

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await _settle()

	var adapter := scene.get_node_or_null("InputSystem/InputAdapter") as InputAdapter
	var router := scene.get_node_or_null("InputSystem/InputRouter") as InputRouter
	var expression := scene.get_node_or_null("ExpressionSystem") as ExpressionSystem
	var bridge := scene.get_node_or_null("PlayerInputBridge") as PlayerInputBridge

	if not is_instance_valid(adapter) \
		or not is_instance_valid(router) \
		or not is_instance_valid(expression) \
		or not is_instance_valid(bridge):
		push_error("EIC fixture: required runtime nodes are missing.")
		scene.queue_free()
		await _settle()
		return {}

	adapter.consume_captured_events = false
	expression.release_cooldown_seconds = 0.0
	expression.maximum_hold_seconds = 10.0

	adapter.intent_emitted.connect(_on_intent_emitted)
	router.expression_phase_received.connect(_on_expression_phase_received)
	expression.expression_rejected.connect(_on_expression_rejected)
	expression.pulse_released.connect(_on_pulse_released)

	var controls := Control.new()
	controls.name = "TestTouchControls"
	controls.set_script(load("res://scripts/input/touch_controls.gd"))
	controls.set("adapter_path", NodePath("../InputSystem/InputAdapter"))
	controls.set("router_path", NodePath("../InputSystem/InputRouter"))
	controls.set("expression_system_path", NodePath("../ExpressionSystem"))
	scene.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.expression_selection_requested.connect(_on_selection_requested)

	await _settle()

	return {
		"scene": scene,
		"adapter": adapter,
		"router": router,
		"expression": expression,
		"controls": controls,
	}


func _finish_fixture(fixture: Dictionary) -> void:
	var scene := fixture.get("scene") as Node
	if is_instance_valid(scene):
		scene.queue_free()
	await _settle()


func _settle() -> void:
	await process_frame
	await physics_frame
	await process_frame
	await physics_frame


func _region_center(region: Control) -> Vector2:
	return region.get_global_transform_with_canvas() * (region.size * 0.5)


func _send_touch(
	adapter: InputAdapter,
	pointer_id: int,
	position: Vector2,
	pressed: bool,
	canceled: bool = false
) -> void:
	var event := InputEventScreenTouch.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.pressed = pressed
	event.canceled = canceled
	adapter._input(event)


func _find_pointer_record(adapter: InputAdapter, pointer_id: int) -> Dictionary:
	for record_value in adapter._pointers.values():
		var record: Dictionary = record_value
		if int(record.get("pointer_id", -1)) == pointer_id:
			return record
	return {}


func _expect_owner_pointer(adapter: InputAdapter, action: int, pointer_id: int) -> bool:
	if not adapter._action_owners.has(action):
		return false
	var owner_key := str(adapter._action_owners[action])
	if not adapter._pointers.has(owner_key):
		return false
	var record: Dictionary = adapter._pointers[owner_key]
	return (
		int(record.get("pointer_id", -1)) == pointer_id
		and int(record.get("action", InputAdapter.CAPTURE_ONLY_ACTION)) == action
	)


func _expect_pointer_action(adapter: InputAdapter, pointer_id: int, action: int) -> bool:
	var record := _find_pointer_record(adapter, pointer_id)
	return (
		not record.is_empty()
		and int(record.get("action", InputAdapter.CAPTURE_ONLY_ACTION)) == action
	)


func _count_intents(action: int, phase: int, pointer_id: int) -> int:
	var count := 0
	for intent in _intents:
		if intent.action == action and intent.phase == phase and intent.pointer_id == pointer_id:
			count += 1
	return count


func _count_routed_expression(phase: int, pointer_id: int) -> int:
	var count := 0
	for intent in _routed_expression_intents:
		if intent.phase == phase and intent.pointer_id == pointer_id:
			count += 1
	return count


func _on_intent_emitted(intent: InputIntent) -> void:
	_intents.append(intent.duplicate_intent())


func _on_expression_phase_received(intent: InputIntent) -> void:
	_routed_expression_intents.append(intent.duplicate_intent())


func _on_expression_rejected(code: StringName, sequence: int) -> void:
	_rejections.append({
		"code": code,
		"sequence": sequence,
	})


func _on_selection_requested(expression_id: StringName) -> void:
	_selection_requests.append(expression_id)


func _on_pulse_released(pulse_token: StringName, expression_id: StringName, input_sequence: int, actor_id: String) -> void:
	_pulse_releases.append({
		"pulse_token": pulse_token,
		"expression_id": expression_id,
		"input_sequence": input_sequence,
		"actor_id": actor_id,
	})


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
