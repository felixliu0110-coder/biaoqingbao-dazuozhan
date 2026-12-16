
extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _intents: Array[InputIntent] = []
var _routed_expression_intents: Array[InputIntent] = []
var _rejections: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1152, 648)

	await _test_eic_01_laugh_entry_and_actor_identity()
	await _test_eic_02_skeptic_entry_and_selected_derivation()
	await _test_eic_03_active_expression_rejects_switch()
	await _test_eic_04_unsupported_expression_is_rejected()

	print("")
	print("Expression input controls tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_eic_01_laugh_entry_and_actor_identity() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-01: runtime fixture is available")
		return

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var laugh_zone := controls.get("_laugh_zone") as Control
	var laugh_id := int(controls.get("_laugh_region_id"))
	var center := _region_center(laugh_zone)

	var guard := _get_region_guard(adapter, laugh_id)
	_expect(guard.is_valid(), "EIC-01: LAUGH region exposes its registered begin guard")
	if guard.is_valid():
		_expect(bool(guard.call()), "EIC-01: LAUGH guard accepts while ExpressionSystem is idle")

	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"EIC-01: direct guard observation does not acquire an Adapter owner"
	)

	_send_touch(adapter, 11, center, true)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.EXPRESSION, 11),
		"EIC-01: real LAUGH touch acquires EXPRESSION ownership"
	)
	_expect(
		_expect_pointer_action(adapter, 11, InputIntent.Action.EXPRESSION),
		"EIC-01: real LAUGH touch stores the correct pointer action"
	)

	await _settle()

	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH,
		"EIC-01: real touch reaches ExpressionSystem and activates LAUGH"
	)
	_expect(
		expression._active_input_sequence > 0,
		"EIC-01: ExpressionSystem records the active input sequence"
	)
	_expect(
		expression._active_actor_id == "player",
		"EIC-01: Bridge forwards the Player actor identity"
	)
	_expect(
		not expression._active_owner_key.is_empty(),
		"EIC-01: ExpressionSystem records the originating input owner"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.BEGIN, 11) == 1,
		"EIC-01: Router delivers exactly one LAUGH EXPRESSION BEGIN"
	)

	_send_touch(adapter, 11, center, false)
	await _settle()

	_expect(
		expression._active_input_sequence == 0,
		"EIC-01: real LAUGH release closes the ExpressionSystem lifecycle"
	)
	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"EIC-01: LAUGH release clears the EXPRESSION owner"
	)
	_expect(
		_find_pointer_record(adapter, 11).is_empty(),
		"EIC-01: LAUGH release clears its pointer record"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.END, 11) == 1,
		"EIC-01: Router delivers the matching LAUGH EXPRESSION END"
	)

	await _finish_fixture(fixture)


func _test_eic_02_skeptic_entry_and_selected_derivation() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-02: runtime fixture is available")
		return

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var skeptic_zone := controls.get("_skeptic_zone") as Control
	var skeptic_id := int(controls.get("_skeptic_region_id"))
	var center := _region_center(skeptic_zone)

	var guard := _get_region_guard(adapter, skeptic_id)
	_expect(guard.is_valid(), "EIC-02: SKEPTIC region exposes its registered begin guard")
	if guard.is_valid():
		_expect(bool(guard.call()), "EIC-02: SKEPTIC guard accepts while ExpressionSystem is idle")

	_send_touch(adapter, 21, center, true)

	_expect(
		expression.equipped_expression_id == ExpressionIds.SKEPTIC,
		"EIC-02: real SKEPTIC touch equips SKEPTIC"
	)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.EXPRESSION, 21),
		"EIC-02: real SKEPTIC touch acquires EXPRESSION ownership"
	)

	await _settle()

	_expect(
		expression._active_expression_id == ExpressionIds.SKEPTIC,
		"EIC-02: real SKEPTIC touch reaches ExpressionSystem"
	)
	_expect(
		expression._active_actor_id == "player",
		"EIC-02: SKEPTIC BEGIN retains the Bridge actor identity"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.BEGIN, 21) == 1,
		"EIC-02: Router delivers the SKEPTIC EXPRESSION BEGIN"
	)

	_send_touch(adapter, 21, center, false)
	await _settle()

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


func _test_eic_03_active_expression_rejects_switch() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "EIC-03: runtime fixture is available")
		return

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var laugh_zone := controls.get("_laugh_zone") as Control
	var skeptic_zone := controls.get("_skeptic_zone") as Control
	var laugh_id := int(controls.get("_laugh_region_id"))
	var skeptic_id := int(controls.get("_skeptic_region_id"))
	var laugh_center := _region_center(laugh_zone)
	var skeptic_center := _region_center(skeptic_zone)

	_send_touch(adapter, 31, laugh_center, true)
	await _settle()

	var active_sequence := expression._active_input_sequence
	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH and active_sequence > 0,
		"EIC-03: LAUGH is active before the attempted switch"
	)

	var skeptic_guard := _get_region_guard(adapter, skeptic_id)
	_expect(skeptic_guard.is_valid(), "EIC-03: SKEPTIC guard is registered")
	if skeptic_guard.is_valid():
		_expect(
			not bool(skeptic_guard.call()),
			"EIC-03: direct SKEPTIC guard observation returns false while LAUGH is active"
		)

	var skeptic_begin_count := _count_intents(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.BEGIN,
		32
	)

	_send_touch(adapter, 32, skeptic_center, true)

	var rejected_record := _find_pointer_record(adapter, 32)
	_expect(
		not rejected_record.is_empty()
		and int(rejected_record.get("action", 0)) == InputAdapter.CAPTURE_ONLY_ACTION,
		"EIC-03: competing real SKEPTIC touch is retained as capture-only"
	)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.EXPRESSION, 31),
		"EIC-03: competing touch does not replace the original LAUGH owner"
	)
	_expect(
		_count_intents(InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, 32)
			== skeptic_begin_count,
		"EIC-03: rejected SKEPTIC touch emits no EXPRESSION BEGIN"
	)

	await _settle()

	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH
		and expression._active_input_sequence == active_sequence
		and expression._active_actor_id == "player",
		"EIC-03: rejected switch preserves the original active LAUGH lifecycle"
	)
	_expect(
		expression.equipped_expression_id == ExpressionIds.LAUGH,
		"EIC-03: rejected switch preserves the equipped expression"
	)

	_send_touch(adapter, 32, skeptic_center, false)
	_expect(
		_find_pointer_record(adapter, 32).is_empty(),
		"EIC-03: capture-only SKEPTIC pointer is cleared by its terminal event"
	)
	_expect(
		_count_intents(InputIntent.Action.EXPRESSION, InputIntent.Phase.END, 32) == 0,
		"EIC-03: capture-only SKEPTIC release emits no EXPRESSION END"
	)

	_send_touch(adapter, 31, laugh_center, false)
	await _settle()

	_expect(
		expression._active_input_sequence == 0,
		"EIC-03: original LAUGH pointer can still complete its lifecycle"
	)
	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION)
		and adapter._pointers.is_empty(),
		"EIC-03: both touch lifecycles leave no Adapter owner or pointer"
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

	var accepted := expression.set_equipped_expression(&"unsupported_test_expression")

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
		controls_source.count("InputIntent.Action.EXPRESSION") == 2,
		"EIC-04: TouchControls registers exactly two EXPRESSION regions"
	)
	_expect(
		controls_source.contains("_laugh_zone")
		and controls_source.contains("_skeptic_zone")
		and controls_source.contains("_on_laugh_begin_guard")
		and controls_source.contains("_on_skeptic_begin_guard"),
		"EIC-04: the two supported expression controls and guards are present"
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

	var controls := Control.new()
	controls.name = "TestTouchControls"
	controls.set_script(load("res://scripts/input/touch_controls.gd"))
	controls.set("adapter_path", NodePath("../InputSystem/InputAdapter"))
	controls.set("router_path", NodePath("../InputSystem/InputRouter"))
	controls.set("expression_system_path", NodePath("../ExpressionSystem"))
	scene.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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


func _get_region_guard(adapter: InputAdapter, region_id: int) -> Callable:
	for region_value in adapter._regions:
		var region: Dictionary = region_value
		if int(region.get("id", 0)) == region_id:
			var guard: Callable = region.get("begin_guard", Callable())
			return guard
	return Callable()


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


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
