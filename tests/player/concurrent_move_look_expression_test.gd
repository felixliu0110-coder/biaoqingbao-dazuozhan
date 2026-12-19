extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _intents: Array[InputIntent] = []
var _routed_expression_intents: Array[InputIntent] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1152, 648)

	await _test_mle_01_three_independent_owners()
	await _test_mle_02_parallel_updates_are_stable()
	await _test_mle_03_expression_ends_independently()
	await _test_mle_04_single_action_early_release(true)
	await _test_mle_04_single_action_early_release(false)
	await _test_mle_05_expression_outlives_move_and_look()
	await _test_mle_06_release_order(
		[
			InputIntent.Action.EXPRESSION,
			InputIntent.Action.MOVE,
			InputIntent.Action.LOOK,
		],
		"MLE-06-A"
	)
	await _test_mle_06_release_order(
		[
			InputIntent.Action.MOVE,
			InputIntent.Action.EXPRESSION,
			InputIntent.Action.LOOK,
		],
		"MLE-06-B"
	)
	await _test_mle_06_release_order(
		[
			InputIntent.Action.LOOK,
			InputIntent.Action.MOVE,
			InputIntent.Action.EXPRESSION,
		],
		"MLE-06-C"
	)

	print("")
	print("Concurrent MOVE/LOOK/EXPRESSION tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_mle_01_three_independent_owners() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "MLE-01: runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem

	_expect_three_owners(fixture, ids, "MLE-01")
	_expect(
		_count_intents(InputIntent.Action.MOVE, InputIntent.Phase.BEGIN, ids[InputIntent.Action.MOVE]) == 1,
		"MLE-01: MOVE BEGIN is emitted through the Adapter"
	)
	_expect(
		_count_intents(InputIntent.Action.LOOK, InputIntent.Phase.BEGIN, ids[InputIntent.Action.LOOK]) == 1,
		"MLE-01: LOOK BEGIN is emitted through the Adapter"
	)
	_expect(
		_count_intents(InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, ids[InputIntent.Action.EXPRESSION]) == 1,
		"MLE-01: EXPRESSION BEGIN is emitted through the Adapter"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.BEGIN, ids[InputIntent.Action.EXPRESSION]) == 1,
		"MLE-01: EXPRESSION BEGIN reaches the real Router signal"
	)
	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH
		and expression._active_actor_id == "player",
		"MLE-01: EXPRESSION is active in ExpressionSystem with the Player identity"
	)
	_expect(
		adapter._pointers.size() == 3,
		"MLE-01: three independent pointer records coexist"
	)

	await _finish_fixture(fixture)


func _test_mle_02_parallel_updates_are_stable() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "MLE-02: runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var controls := fixture["controls"] as Control
	var move_zone := controls.get("_move_zone") as Control
	var look_zone := controls.get("_look_zone") as Control
	var move_center := _region_center(move_zone)
	var look_center := _region_center(look_zone)

	# Multiple updates are delivered before yielding, exercising one shared frame.
	_send_drag(adapter, ids[InputIntent.Action.MOVE], move_center + Vector2(48.0, 0.0), Vector2(18.0, 0.0))
	_send_drag(adapter, ids[InputIntent.Action.LOOK], look_center + Vector2(36.0, 12.0), Vector2(12.0, 4.0))
	_send_drag(adapter, ids[InputIntent.Action.MOVE], move_center + Vector2(62.0, 4.0), Vector2(14.0, 4.0))
	_send_drag(adapter, ids[InputIntent.Action.LOOK], look_center + Vector2(48.0, 16.0), Vector2(12.0, 4.0))

	await _settle()

	_expect_three_owners(fixture, ids, "MLE-02")
	_expect(
		_count_intents(InputIntent.Action.MOVE, InputIntent.Phase.UPDATE, ids[InputIntent.Action.MOVE]) >= 3,
		"MLE-02: MOVE retains its same-frame UPDATE events"
	)
	_expect(
		_count_intents(InputIntent.Action.LOOK, InputIntent.Phase.UPDATE, ids[InputIntent.Action.LOOK]) >= 3,
		"MLE-02: LOOK retains its same-frame UPDATE events"
	)
	_expect(
		_count_intents(InputIntent.Action.EXPRESSION, InputIntent.Phase.BEGIN, ids[InputIntent.Action.EXPRESSION]) == 1,
		"MLE-02: EXPRESSION lifecycle remains independent during MOVE/LOOK updates"
	)
	_expect(
		adapter._pointers.size() == 3,
		"MLE-02: parallel UPDATE events do not remove or replace pointer records"
	)
	_expect(
		(fixture["expression"] as ExpressionSystem)._active_expression_id == ExpressionIds.LAUGH,
		"MLE-02: ExpressionSystem remains active after parallel MOVE/LOOK updates"
	)

	await _finish_fixture(fixture)


func _test_mle_03_expression_ends_independently() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "MLE-03: runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem
	var controls := fixture["controls"] as Control
	var release_center := _region_center(controls.get("_skeptic_option_button") as Control)

	_send_touch(adapter, ids[InputIntent.Action.EXPRESSION], release_center, false)
	await _settle()

	_expect(
		not adapter._action_owners.has(InputIntent.Action.EXPRESSION)
		and _find_pointer_record(adapter, ids[InputIntent.Action.EXPRESSION]).is_empty(),
		"MLE-03: EXPRESSION owner and pointer end independently"
	)
	_expect(
		expression._active_input_sequence == 0,
		"MLE-03: EXPRESSION END closes the ExpressionSystem lifecycle"
	)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.MOVE, ids[InputIntent.Action.MOVE]),
		"MLE-03: MOVE owner remains after EXPRESSION ends"
	)
	_expect(
		_expect_owner_pointer(adapter, InputIntent.Action.LOOK, ids[InputIntent.Action.LOOK]),
		"MLE-03: LOOK owner remains after EXPRESSION ends"
	)
	_expect(
		_find_pointer_record(adapter, ids[InputIntent.Action.MOVE]).size() > 0
		and _find_pointer_record(adapter, ids[InputIntent.Action.LOOK]).size() > 0,
		"MLE-03: MOVE and LOOK pointer records remain intact"
	)
	_expect(
		_count_routed_expression(InputIntent.Phase.END, ids[InputIntent.Action.EXPRESSION]) == 1,
		"MLE-03: matching EXPRESSION END reaches Router"
	)

	_send_remaining_continuous_inputs(adapter, controls, ids)
	await _settle()
	_expect_no_residual(fixture, "MLE-03")

	await _finish_fixture(fixture)


func _test_mle_04_single_action_early_release(move_first: bool) -> void:
	var label := "MLE-04-A" if move_first else "MLE-04-B"
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, label + ": runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var controls := fixture["controls"] as Control
	var expression := fixture["expression"] as ExpressionSystem

	var early_action := InputIntent.Action.MOVE if move_first else InputIntent.Action.LOOK
	var early_pointer: int = ids[early_action]
	_send_action_end(adapter, controls, early_action, early_pointer)
	await _settle()

	_expect(
		not adapter._action_owners.has(early_action)
		and _find_pointer_record(adapter, early_pointer).is_empty(),
		label + ": selected early action releases its owner and pointer"
	)

	var other_action := InputIntent.Action.LOOK if move_first else InputIntent.Action.MOVE
	_expect(
		_expect_owner_pointer(adapter, other_action, ids[other_action]),
		label + ": the other continuous action retains its owner"
	)
	_expect(
		_expect_owner_pointer(
			adapter,
			InputIntent.Action.EXPRESSION,
			ids[InputIntent.Action.EXPRESSION]
		),
		label + ": EXPRESSION retains its owner"
	)
	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH
		and expression._active_input_sequence > 0,
		label + ": EXPRESSION remains active after one continuous action ends"
	)

	_send_action_end(adapter, controls, other_action, ids[other_action])
	await _settle()

	_expect(
		_expect_owner_pointer(
			adapter,
			InputIntent.Action.EXPRESSION,
			ids[InputIntent.Action.EXPRESSION]
		),
		label + ": EXPRESSION remains after both continuous actions have been released"
	)

	_send_action_end(
		adapter,
		controls,
		InputIntent.Action.EXPRESSION,
		ids[InputIntent.Action.EXPRESSION]
	)
	await _settle()
	_expect_no_residual(fixture, label)

	await _finish_fixture(fixture)


func _test_mle_05_expression_outlives_move_and_look() -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, "MLE-05: runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var controls := fixture["controls"] as Control
	var expression := fixture["expression"] as ExpressionSystem

	_send_action_end(adapter, controls, InputIntent.Action.MOVE, ids[InputIntent.Action.MOVE])
	_send_action_end(adapter, controls, InputIntent.Action.LOOK, ids[InputIntent.Action.LOOK])
	await _settle()

	_expect(
		not adapter._action_owners.has(InputIntent.Action.MOVE)
		and not adapter._action_owners.has(InputIntent.Action.LOOK),
		"MLE-05: MOVE and LOOK owners are both released"
	)
	_expect(
		_find_pointer_record(adapter, ids[InputIntent.Action.MOVE]).is_empty()
		and _find_pointer_record(adapter, ids[InputIntent.Action.LOOK]).is_empty(),
		"MLE-05: MOVE and LOOK pointer records are both cleared"
	)
	_expect(
		_expect_owner_pointer(
			adapter,
			InputIntent.Action.EXPRESSION,
			ids[InputIntent.Action.EXPRESSION]
		),
		"MLE-05: EXPRESSION owner remains after MOVE and LOOK end"
	)
	_expect(
		not _find_pointer_record(adapter, ids[InputIntent.Action.EXPRESSION]).is_empty(),
		"MLE-05: EXPRESSION pointer remains after MOVE and LOOK end"
	)
	_expect(
		expression._active_expression_id == ExpressionIds.LAUGH
		and expression._active_input_sequence > 0,
		"MLE-05: ExpressionSystem remains active after MOVE and LOOK end"
	)

	_send_action_end(
		adapter,
		controls,
		InputIntent.Action.EXPRESSION,
		ids[InputIntent.Action.EXPRESSION]
	)
	await _settle()
	_expect_no_residual(fixture, "MLE-05")

	await _finish_fixture(fixture)


func _test_mle_06_release_order(order: Array, label: String) -> void:
	var fixture := await _make_fixture()
	if fixture.is_empty():
		_expect(false, label + ": runtime fixture is available")
		return

	var ids := _default_pointer_ids()
	await _begin_three(fixture, ids)

	var adapter := fixture["adapter"] as InputAdapter
	var controls := fixture["controls"] as Control
	var expression := fixture["expression"] as ExpressionSystem
	var ended: Array[int] = []

	for action_value in order:
		var action := int(action_value)
		_send_action_end(adapter, controls, action, ids[action])
		await _settle()
		ended.append(action)

		_assert_release_stage(
			adapter,
			expression,
			ids,
			ended,
			label + " after action " + str(action)
		)

	_expect_no_residual(fixture, label)
	await _finish_fixture(fixture)


func _assert_release_stage(
	adapter: InputAdapter,
	expression: ExpressionSystem,
	ids: Dictionary,
	ended: Array[int],
	label: String
) -> void:
	for action in [
		InputIntent.Action.MOVE,
		InputIntent.Action.LOOK,
		InputIntent.Action.EXPRESSION,
	]:
		var pointer_id := int(ids[action])
		if ended.has(action):
			_expect(
				not adapter._action_owners.has(action),
				label + ": ended action has no owner (" + str(action) + ")"
			)
			_expect(
				_find_pointer_record(adapter, pointer_id).is_empty(),
				label + ": ended action has no pointer (" + str(action) + ")"
			)
		else:
			_expect(
				_expect_owner_pointer(adapter, action, pointer_id),
				label + ": remaining action retains its owner (" + str(action) + ")"
			)
			_expect(
				_expect_pointer_action(adapter, pointer_id, action),
				label + ": remaining action retains its pointer (" + str(action) + ")"
			)

	if ended.has(InputIntent.Action.EXPRESSION):
		_expect(
			expression._active_input_sequence == 0,
			label + ": ExpressionSystem is inactive after EXPRESSION ends"
		)
	else:
		_expect(
			expression._active_expression_id == ExpressionIds.LAUGH
			and expression._active_input_sequence > 0,
			label + ": ExpressionSystem remains active until EXPRESSION ends"
		)


func _make_fixture() -> Dictionary:
	_intents.clear()
	_routed_expression_intents.clear()

	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	if not is_instance_valid(packed):
		push_error("MLE fixture: player_runtime_lab.tscn failed to load.")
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
		push_error("MLE fixture: required runtime nodes are missing.")
		scene.queue_free()
		await _settle()
		return {}

	adapter.consume_captured_events = false
	expression.release_cooldown_seconds = 0.0
	expression.maximum_hold_seconds = 10.0

	adapter.intent_emitted.connect(_on_intent_emitted)
	router.expression_phase_received.connect(_on_expression_phase_received)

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


func _begin_three(fixture: Dictionary, ids: Dictionary) -> void:
	var adapter := fixture["adapter"] as InputAdapter
	var controls := fixture["controls"] as Control

	var move_zone := controls.get("_move_zone") as Control
	var look_zone := controls.get("_look_zone") as Control
	var release_zone := controls.get("_skeptic_option_button") as Control

	var move_center := _region_center(move_zone)
	var look_center := _region_center(look_zone)
	var release_center := _region_center(release_zone)

	_send_touch(adapter, ids[InputIntent.Action.MOVE], move_center, true)
	_send_touch(adapter, ids[InputIntent.Action.LOOK], look_center, true)
	_send_touch(adapter, ids[InputIntent.Action.EXPRESSION], release_center, true)

	_send_drag(
		adapter,
		ids[InputIntent.Action.MOVE],
		move_center + Vector2(32.0, 0.0),
		Vector2(32.0, 0.0)
	)
	_send_drag(
		adapter,
		ids[InputIntent.Action.LOOK],
		look_center + Vector2(24.0, 8.0),
		Vector2(24.0, 8.0)
	)

	await _settle()


func _send_remaining_continuous_inputs(
	adapter: InputAdapter,
	controls: Control,
	ids: Dictionary
) -> void:
	_send_action_end(adapter, controls, InputIntent.Action.MOVE, ids[InputIntent.Action.MOVE])
	_send_action_end(adapter, controls, InputIntent.Action.LOOK, ids[InputIntent.Action.LOOK])


func _send_action_end(
	adapter: InputAdapter,
	controls: Control,
	action: int,
	pointer_id: int
) -> void:
	var zone: Control
	match action:
		InputIntent.Action.MOVE:
			zone = controls.get("_move_zone") as Control
		InputIntent.Action.LOOK:
			zone = controls.get("_look_zone") as Control
		InputIntent.Action.EXPRESSION:
			zone = controls.get("_skeptic_option_button") as Control
		_:
			return

	_send_touch(adapter, pointer_id, _region_center(zone), false)


func _default_pointer_ids() -> Dictionary:
	return {
		InputIntent.Action.MOVE: 101,
		InputIntent.Action.LOOK: 102,
		InputIntent.Action.EXPRESSION: 103,
	}


func _region_center(region: Control) -> Vector2:
	return region.get_global_transform_with_canvas() * (region.size * 0.5)


func _send_touch(
	adapter: InputAdapter,
	pointer_id: int,
	position: Vector2,
	pressed: bool
) -> void:
	var event := InputEventScreenTouch.new()
	event.device = 0
	event.index = pointer_id
	event.position = position
	event.pressed = pressed
	adapter._input(event)


func _send_drag(
	adapter: InputAdapter,
	pointer_id: int,
	position: Vector2,
	relative: Vector2
) -> void:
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


func _expect_three_owners(fixture: Dictionary, ids: Dictionary, label: String) -> void:
	var adapter := fixture["adapter"] as InputAdapter
	for action in [
		InputIntent.Action.MOVE,
		InputIntent.Action.LOOK,
		InputIntent.Action.EXPRESSION,
	]:
		_expect(
			_expect_owner_pointer(adapter, action, ids[action]),
			label + ": correct owner is retained for action " + str(action)
		)
		_expect(
			_expect_pointer_action(adapter, ids[action], action),
			label + ": correct pointer record is retained for action " + str(action)
		)


func _expect_no_residual(fixture: Dictionary, label: String) -> void:
	var adapter := fixture["adapter"] as InputAdapter
	var expression := fixture["expression"] as ExpressionSystem

	_expect(
		adapter._action_owners.is_empty(),
		label + ": no Adapter action owners remain"
	)
	_expect(
		adapter._pointers.is_empty(),
		label + ": no Adapter pointer records remain"
	)
	_expect(
		expression._active_input_sequence == 0
		and expression._active_expression_id == &"",
		label + ": ExpressionSystem has no active lifecycle"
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


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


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