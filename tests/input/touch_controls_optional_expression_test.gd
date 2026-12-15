extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _adapter: InputAdapter
var _router: InputRouter
var _controls: Control
var _expression_intents: Array[InputIntent] = []
var _tether_intents: Array[InputIntent] = []
var _expression_phases: Array[InputIntent] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1152, 648)

	_adapter = InputAdapter.new()
	_adapter.name = "InputAdapter"
	_adapter.consume_captured_events = false
	root.add_child(_adapter)
	_adapter.intent_emitted.connect(_on_intent_emitted)

	_router = InputRouter.new()
	_router.name = "InputRouter"
	_router.adapter_path = NodePath("../InputAdapter")
	root.add_child(_router)
	_router.expression_phase_received.connect(_on_expression_phase_received)
	await process_frame

	_controls = _make_controls(
		"TouchControlsWithoutExpressionSystem",
		NodePath("../InputAdapter"),
		NodePath("../InputRouter")
	)
	root.add_child(_controls)
	_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	await process_frame

	_test_optional_expression_initialization()
	await _test_expression_capture_only()
	await _test_draw_without_expression_system()
	await _test_tether_lifecycle_without_expression_system()
	await _test_required_dependencies()

	_controls.queue_free()
	_router.queue_free()
	_adapter.queue_free()
	await process_frame

	print("")
	print("TouchControls optional ExpressionSystem tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_optional_expression_initialization() -> void:
	_expect(_controls.get("_expression_system") == null, "ExpressionSystem is absent in the fixture")
	_expect(is_instance_valid(_controls.get("_adapter")), "TouchControls resolves its required InputAdapter")
	_expect(is_instance_valid(_controls.get("_router")), "TouchControls resolves its required InputRouter")
	_expect(is_instance_valid(_controls.get("_move_zone")), "TouchControls initializes MOVE without ExpressionSystem")
	_expect(is_instance_valid(_controls.get("_look_zone")), "TouchControls initializes LOOK without ExpressionSystem")
	_expect(is_instance_valid(_controls.get("_laugh_zone")), "TouchControls creates the guarded LAUGH region without ExpressionSystem")
	_expect(is_instance_valid(_controls.get("_skeptic_zone")), "TouchControls creates the guarded SKEPTIC region without ExpressionSystem")
	_expect(is_instance_valid(_controls.get("_tether_zone")), "TouchControls creates the independent TETHER zone without ExpressionSystem")


func _test_expression_capture_only() -> void:
	var laugh_zone := _controls.get("_laugh_zone") as Control
	var skeptic_zone := _controls.get("_skeptic_zone") as Control
	_expect(is_instance_valid(laugh_zone) and is_instance_valid(skeptic_zone), "both expression hit regions exist")
	if not is_instance_valid(laugh_zone) or not is_instance_valid(skeptic_zone):
		return

	var laugh_center := _region_center(laugh_zone)
	_send_touch(_adapter, 41, laugh_center, true)
	_send_drag(_adapter, 41, laugh_center + Vector2(8.0, 0.0), Vector2(8.0, 0.0))
	var laugh_record := _find_pointer_record(_adapter, 41)
	_expect(not laugh_record.is_empty(), "LAUGH press is retained as a captured pointer")
	_expect(
		int(laugh_record.get("action", 0)) == InputAdapter.CAPTURE_ONLY_ACTION,
		"LAUGH press without ExpressionSystem is stored as CAPTURE_ONLY_ACTION"
	)
	_expect(
		not _adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"LAUGH capture-only pointer does not acquire the EXPRESSION action owner"
	)
	_send_touch(_adapter, 41, laugh_center, false)
	_expect(_find_pointer_record(_adapter, 41).is_empty(), "LAUGH capture-only pointer is cleared by its matching release")

	var skeptic_center := _region_center(skeptic_zone)
	_send_touch(_adapter, 42, skeptic_center, true)
	_send_drag(_adapter, 42, skeptic_center + Vector2(8.0, 0.0), Vector2(8.0, 0.0))
	var skeptic_record := _find_pointer_record(_adapter, 42)
	_expect(not skeptic_record.is_empty(), "SKEPTIC press is retained as a captured pointer")
	_expect(
		int(skeptic_record.get("action", 0)) == InputAdapter.CAPTURE_ONLY_ACTION,
		"SKEPTIC press without ExpressionSystem is stored as CAPTURE_ONLY_ACTION"
	)
	_expect(
		not _adapter._action_owners.has(InputIntent.Action.EXPRESSION),
		"SKEPTIC capture-only pointer does not acquire the EXPRESSION action owner"
	)
	_send_touch(_adapter, 42, skeptic_center, false)
	_expect(_find_pointer_record(_adapter, 42).is_empty(), "SKEPTIC capture-only pointer is cleared by its matching release")

	_expect(_expression_intents.is_empty(), "rejected LAUGH/SKEPTIC presses and releases emit no EXPRESSION BEGIN/END/CANCEL")
	_expect(_expression_phases.is_empty(), "rejected LAUGH/SKEPTIC presses do not reach InputRouter expression phases")


func _test_draw_without_expression_system() -> void:
	_controls.queue_redraw()
	await process_frame
	await process_frame
	_expect(_controls.get("_expression_system") == null, "draw frame runs while ExpressionSystem remains null")
	_expect(is_instance_valid(_controls.get("_laugh_zone")), "LAUGH draw target remains valid without ExpressionSystem")
	_expect(is_instance_valid(_controls.get("_skeptic_zone")), "SKEPTIC draw target remains valid without ExpressionSystem")
	var production_source := FileAccess.get_file_as_string("res://scripts/input/touch_controls.gd")
	_expect(
		production_source.contains("and _expression_system.equipped_expression_id == ExpressionIds.LAUGH"),
		"_draw derives LAUGH selected state through a null-short-circuit expression"
	)
	_expect(
		production_source.contains("and _expression_system.equipped_expression_id == ExpressionIds.SKEPTIC"),
		"_draw derives SKEPTIC selected state through a null-short-circuit expression"
	)
	_expect(not _has_expression_owner(), "draw frame does not create an EXPRESSION owner")


func _test_tether_lifecycle_without_expression_system() -> void:
	_controls.call("set_tether_mode", true)
	await process_frame
	var tether_zone := _controls.get("_tether_zone") as Control
	var tether_region_id := int(_controls.get("_tether_region_id"))
	_expect(is_instance_valid(tether_zone), "TETHER zone exists without ExpressionSystem")
	_expect(tether_region_id > 0, "set_tether_mode(true) registers TETHER with InputAdapter")
	if not is_instance_valid(tether_zone) or tether_region_id <= 0:
		return

	var tether_center := _region_center(tether_zone)
	_send_touch(_adapter, 73, tether_center, true)
	var active_record := _find_pointer_record(_adapter, 73)
	_expect(not active_record.is_empty(), "real TETHER region press creates an active Adapter pointer")
	_expect(
		int(active_record.get("action", 0)) == InputIntent.Action.TETHER,
		"real TETHER region press is captured as TETHER, not capture-only"
	)
	_expect(
		_adapter._action_owners.has(InputIntent.Action.TETHER),
		"real TETHER press acquires the TETHER action owner"
	)
	_expect(
		_tether_intents.size() == 1
		and _tether_intents[0].phase == InputIntent.Phase.BEGIN
		and _tether_intents[0].pointer_id == 73,
		"real TETHER press emits BEGIN with its original pointer id"
	)

	_controls.call("set_tether_mode", false)
	_expect(
		_tether_intents.size() == 2
		and _tether_intents[1].phase == InputIntent.Phase.CANCEL
		and _tether_intents[1].pointer_id == 73,
		"unregistering active TETHER emits CANCEL for the original pointer id"
	)
	_expect(
		_tether_intents.size() == 2
		and _tether_intents[1].cancel_reason == InputIntent.CancelReason.OWNER_REMOVED,
		"TETHER unregister CANCEL carries OWNER_REMOVED"
	)
	_expect(int(_controls.get("_tether_region_id")) == 0, "TETHER unregister clears its region id")
	_expect(not tether_zone.visible, "TETHER unregister hides its region")
	_expect(_find_pointer_record(_adapter, 73).is_empty(), "TETHER unregister removes the original active pointer")
	_expect(
		not _adapter._action_owners.has(InputIntent.Action.TETHER),
		"TETHER unregister releases the TETHER action owner"
	)


func _test_required_dependencies() -> void:
	var missing_adapter := _make_controls(
		"TouchControlsMissingAdapter",
		NodePath("../MissingAdapter"),
		NodePath("../InputRouter")
	)
	root.add_child(missing_adapter)
	await process_frame
	_expect(
		missing_adapter.get("_move_zone") == null,
		"missing required Adapter makes _ready return before any input zone is built"
	)
	missing_adapter.queue_free()
	await process_frame

	var missing_router := _make_controls(
		"TouchControlsMissingRouter",
		NodePath("../InputAdapter"),
		NodePath("../MissingRouter")
	)
	root.add_child(missing_router)
	await process_frame
	_expect(
		missing_router.get("_move_zone") == null,
		"missing required Router makes _ready return before any input zone is built"
	)
	missing_router.queue_free()
	await process_frame


func _make_controls(node_name: String, resolved_adapter_path: NodePath, resolved_router_path: NodePath) -> Control:
	var controls := Control.new()
	controls.name = node_name
	controls.set_script(load("res://scripts/input/touch_controls.gd"))
	controls.set("adapter_path", resolved_adapter_path)
	controls.set("router_path", resolved_router_path)
	# Deliberately do not set expression_system_path or create an ExpressionSystem.
	return controls


func _region_center(region: Control) -> Vector2:
	return region.get_global_transform_with_canvas() * (region.size * 0.5)


func _send_touch(adapter: InputAdapter, pointer_id: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.pressed = pressed
	adapter._input(event)



func _send_drag(adapter: InputAdapter, pointer_id: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.screen_relative = relative
	adapter._input(event)

func _find_pointer_record(adapter: InputAdapter, pointer_id: int) -> Dictionary:
	for record_value in adapter._pointers.values():
		var record: Dictionary = record_value
		if int(record.get("pointer_id", -1)) == pointer_id:
			return record
	return {}


func _has_expression_owner() -> bool:
	return _adapter._action_owners.has(InputIntent.Action.EXPRESSION)


func _on_intent_emitted(intent: InputIntent) -> void:
	if intent.action == InputIntent.Action.EXPRESSION:
		_expression_intents.append(intent.duplicate_intent())
	elif intent.action == InputIntent.Action.TETHER:
		_tether_intents.append(intent.duplicate_intent())


func _on_expression_phase_received(intent: InputIntent) -> void:
	_expression_phases.append(intent.duplicate_intent())


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
