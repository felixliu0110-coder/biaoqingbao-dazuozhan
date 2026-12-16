extends SceneTree

## G2-1: Adapter 热替换（old -> new）Router/Bridge 两条连接链与离树生命周期回归。
## 宿主复用 player_runtime_lab.tscn；本测试不修改生产实现，也不新增公开替换 API。
## 链路 A: Router <-> Adapter intent_emitted
## 链路 B: Bridge <-> Adapter expression_selection_requested
## 两条链路分别验收，不能以最终选择成功作为唯一证据。

var _passed: int = 0
var _failed: int = 0

var _input_system: Node
var _old_adapter: InputAdapter
var _new_adapter: InputAdapter
var _router: InputRouter
var _bridge: PlayerInputBridge
var _system: ExpressionSystem
var _instance: Node


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/player_runtime_lab.tscn") as PackedScene
	_expect(is_instance_valid(packed), "player runtime lab scene resource loads")
	if not is_instance_valid(packed):
		_finish()
		return

	_instance = packed.instantiate()
	root.add_child(_instance)
	await _wait_physics_frames(3)

	_input_system = _instance.get_node("InputSystem")
	_old_adapter = _instance.get_node("InputSystem/InputAdapter") as InputAdapter
	_router = _instance.get_node("InputSystem/InputRouter") as InputRouter
	_bridge = _instance.get_node("PlayerInputBridge") as PlayerInputBridge
	_system = _instance.get_node("ExpressionSystem") as ExpressionSystem
	if is_instance_valid(_system):
		_system.release_cooldown_seconds = 0.0

	_expect(is_instance_valid(_old_adapter), "host provides the original adapter")
	_expect(is_instance_valid(_router), "host provides the input router")
	_expect(is_instance_valid(_bridge), "host provides the player input bridge")
	_expect(is_instance_valid(_system), "host provides the expression system")
	if not (is_instance_valid(_old_adapter) and is_instance_valid(_router) \
			and is_instance_valid(_bridge) and is_instance_valid(_system)):
		_cleanup()
		_finish()
		return

	# 首绑（场景装配）：Router/Bridge 均绑定 old。
	_expect(_router.get_adapter() == _old_adapter, "router initially binds the original adapter")
	_expect(_count_intent(_old_adapter) == 1, "old adapter intent_emitted connects the router callback once")
	_expect(_count_selection(_old_adapter) == 1, "old adapter selection connects the bridge callback once")

	# 新建第二个 Adapter（测试内构造），挂入 InputSystem。
	_new_adapter = InputAdapter.new()
	_new_adapter.name = "adapter_new"
	_new_adapter.consume_captured_events = false
	_input_system.add_child(_new_adapter)
	await process_frame

	# 替换：Router 先改路径重绑，Bridge 经 Router getter 取 new 后重绑。
	_router.adapter_path = NodePath("../adapter_new")
	_router._bind_adapter()
	_bridge._bind_adapter()

	# 链路 A：Router <-> Adapter intent_emitted。
	_expect(_router.get_adapter() == _new_adapter, "router rebinds to the new adapter")
	_expect(_count_intent(_old_adapter) == 0, "old adapter intent_emitted disconnects the router callback")
	_expect(_count_intent(_new_adapter) == 1, "new adapter intent_emitted connects the router callback once")
	# 副作用：old 的 intent 不再被 Router 接收；new 的 intent 被路由。
	var seq_before := _router._last_received_sequence
	_old_adapter.intent_emitted.emit(_make_move_intent(seq_before + 1))
	_expect(_router._last_received_sequence == seq_before, "detached old adapter intent does not reach the router")
	_new_adapter.intent_emitted.emit(_make_move_intent(_router._last_received_sequence + 1))
	_expect(_router._last_received_sequence > seq_before, "new adapter intent reaches the router")

	# 链路 B：Bridge <-> Adapter expression_selection_requested。
	_expect(_count_selection(_old_adapter) == 0, "old adapter selection disconnects the bridge callback")
	_expect(_count_selection(_new_adapter) == 1, "new adapter selection connects the bridge callback once")
	var equipped_before := _system.equipped_expression_id
	var alternate := ExpressionIds.SKEPTIC if equipped_before == ExpressionIds.LAUGH else ExpressionIds.LAUGH
	# 副作用：old 的选择不改变装备；new 的选择经 Bridge 抵达 ExpressionSystem。
	_old_adapter.request_expression_selection(alternate)
	_expect(_system.equipped_expression_id == equipped_before, "detached old adapter selection does not change equipment")
	_new_adapter.request_expression_selection(alternate)
	_expect(_system.equipped_expression_id == alternate, "new adapter selection reaches the expression system through the bridge")

	# 重复 rebind 幂等：连接计数仍为 1。
	_router._bind_adapter()
	_bridge._bind_adapter()
	_expect(_count_intent(_new_adapter) == 1, "router rebind does not duplicate the new adapter intent connection")
	_expect(_count_selection(_new_adapter) == 1, "bridge rebind does not duplicate the new adapter selection connection")

	# Bridge 离树：old/new 均不再持有 Bridge 选择回调。
	_instance.remove_child(_bridge)
	_expect(_count_selection(_old_adapter) == 0, "bridge leave: old adapter holds no bridge selection callback")
	_expect(_count_selection(_new_adapter) == 0, "bridge leave: new adapter holds no bridge selection callback")
	var equipped_after_bridge_detach := _system.equipped_expression_id
	var detach_pick := ExpressionIds.SKEPTIC if equipped_after_bridge_detach != ExpressionIds.SKEPTIC else ExpressionIds.LAUGH
	_old_adapter.request_expression_selection(detach_pick)
	_new_adapter.request_expression_selection(detach_pick)
	_expect(_system.equipped_expression_id == equipped_after_bridge_detach, "bridge leave: neither adapter selection reaches the expression system")
	# T4 修正：Router 仍在树中，new 的 intent_emitted -> Router 保持连接是正确状态，不是残留。
	_expect(_count_intent(_new_adapter) == 1, "router still in tree: new adapter keeps its router intent connection")

	# Bridge 重新进入：仅 new 重绑，old 不恢复，new 不重复。
	_instance.add_child(_bridge)
	await process_frame
	await process_frame
	_expect(_count_selection(_old_adapter) == 0, "bridge re-enter: old adapter does not recover a bridge callback")
	_expect(_count_selection(_new_adapter) == 1, "bridge re-enter: only the new adapter rebinds the bridge callback once")
	var equipped_after_reenter := _system.equipped_expression_id
	var next_pick := ExpressionIds.SKEPTIC if equipped_after_reenter == ExpressionIds.LAUGH else ExpressionIds.LAUGH
	_new_adapter.request_expression_selection(next_pick)
	_expect(_system.equipped_expression_id == next_pick, "bridge re-enter: new adapter selection reaches the expression system")

	# Router 离树：new 不再持有 Router intent 回调。
	_input_system.remove_child(_router)
	_expect(_count_intent(_old_adapter) == 0, "router leave: old adapter holds no router intent callback")
	_expect(_count_intent(_new_adapter) == 0, "router leave: new adapter holds no router intent callback")
	var router_seq_before_leave := _router._last_received_sequence
	_new_adapter.intent_emitted.emit(_make_move_intent(router_seq_before_leave + 1))
	_expect(_router._last_received_sequence == router_seq_before_leave, "router leave: new adapter intent does not reach the detached router")

	_cleanup()
	_finish()


func _count_intent(adapter: InputAdapter) -> int:
	return _count_callable(adapter.intent_emitted, _router._on_intent_emitted)


func _count_selection(adapter: InputAdapter) -> int:
	return _count_callable(adapter.expression_selection_requested, _bridge._on_expression_selection_requested)


func _count_callable(signal_source, target_callable: Callable) -> int:
	var n := 0
	for connection in signal_source.get_connections():
		if connection.get("callable") == target_callable:
			n += 1
	return n


func _make_move_intent(sequence: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.MOVE,
		InputIntent.Phase.UPDATE,
		Vector2(1.0, 0.0),
		sequence,
		InputIntent.Source.SYSTEM,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec(),
		InputIntent.CancelReason.NONE
	)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _cleanup() -> void:
	# 离树测试后，确保游离节点归树，随宿主实例一并释放，避免退出时泄漏。
	if is_instance_valid(_router) and not _router.is_inside_tree():
		_input_system.add_child(_router)
	if is_instance_valid(_bridge) and not _bridge.is_inside_tree():
		_instance.add_child(_bridge)
	if is_instance_valid(_instance):
		_instance.queue_free()
	await process_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("")
	print("Adapter hot swap tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
