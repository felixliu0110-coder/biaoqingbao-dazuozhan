extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_bridge_missing_actor_node()
	_test_bridge_missing_actor_metadata()
	_test_bridge_rejects_non_string_metadata()
	_test_bridge_rejects_empty_metadata()
	_test_system_rejects_empty_identity()
	_test_begin_captures_identity_and_end_reuses_it()
	_test_cancel_clears_identity_without_pulse()
	_test_axiao_filters_non_player_and_accepts_player()

	print("")
	print("Actor identity contract tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_bridge_missing_actor_node() -> void:
	_expect_bridge_rejection(
		null,
		NodePath("../MissingPlayer"),
		&"actor_identity_missing",
		101,
		"Bridge reports actor_identity_missing when the identity node is missing"
	)


func _test_bridge_missing_actor_metadata() -> void:
	_expect_bridge_rejection(
		Node3D.new(),
		NodePath("../Player"),
		&"actor_identity_missing",
		102,
		"Bridge reports actor_identity_missing when the actor root has no actor_id metadata"
	)


func _test_bridge_rejects_non_string_metadata() -> void:
	var actor := Node3D.new()
	actor.set_meta("actor_id", 42)
	_expect_bridge_rejection(
		actor,
		NodePath("../Player"),
		&"actor_identity_invalid",
		103,
		"Bridge reports actor_identity_invalid when actor_id metadata is not a String"
	)


func _test_bridge_rejects_empty_metadata() -> void:
	var actor := Node3D.new()
	actor.set_meta("actor_id", "")
	_expect_bridge_rejection(
		actor,
		NodePath("../Player"),
		&"actor_identity_invalid",
		104,
		"Bridge reports actor_identity_invalid for an empty String actor_id"
	)


func _expect_bridge_rejection(
	actor: Node,
	identity_path: NodePath,
	expected_code: StringName,
	sequence: int,
	description: String
) -> void:
	var expression := _new_expression()
	var fixture := Node3D.new()
	fixture.name = "ActorIdentityBridgeFixture"
	root.add_child(fixture)

	var router := InputRouter.new()
	router.name = "InputRouter"
	fixture.add_child(router)

	if is_instance_valid(actor):
		actor.name = "Player"
		fixture.add_child(actor)

	var bridge := PlayerInputBridge.new()
	bridge.actor_identity_path = identity_path
	fixture.add_child(bridge)
	bridge._router = router
	bridge._expression_system = expression
	bridge._connect_router_signals()

	var diagnostics: Array[StringName] = []
	bridge.bridge_diagnostic.connect(
		func(code: StringName, _details: Dictionary) -> void:
			diagnostics.append(code)
	)
	router.expression_phase_received.emit(_intent(InputIntent.Phase.BEGIN, sequence, 71))

	_expect(
		diagnostics.size() == 1 and diagnostics[0] == expected_code,
		description
	)
	_expect(
		expression._active_input_sequence == 0 and expression._active_actor_id.is_empty(),
		"rejected Bridge identity leaves no active expression or actor identity"
	)

	fixture.free()
	expression.free()


func _test_system_rejects_empty_identity() -> void:
	var expression := _new_expression()
	var rejections: Array[StringName] = []
	expression.expression_rejected.connect(
		func(code: StringName, _sequence: int) -> void:
			rejections.append(code)
	)

	expression.handle_expression_intent(
		_intent(InputIntent.Phase.BEGIN, 105, 72),
		""
	)

	_expect(
		rejections.size() == 1 and rejections[0] == &"actor_identity_missing",
		"ExpressionSystem direct-call fallback reports actor_identity_missing for an empty actor_id"
	)
	_expect(
		expression._active_input_sequence == 0 and expression._active_actor_id.is_empty(),
		"empty direct-call identity is rejected without retaining active identity"
	)
	expression.free()


func _test_begin_captures_identity_and_end_reuses_it() -> void:
	var expression := _new_expression()
	var fixture := Node3D.new()
	fixture.name = "ActorIdentityCaptureFixture"
	root.add_child(fixture)

	var router := InputRouter.new()
	router.name = "InputRouter"
	fixture.add_child(router)

	var player := Node3D.new()
	player.name = "Player"
	player.set_meta("actor_id", "player")
	fixture.add_child(player)

	var bridge := PlayerInputBridge.new()
	bridge.actor_identity_path = NodePath("../Player")
	fixture.add_child(bridge)
	bridge._router = router
	bridge._expression_system = expression
	bridge._connect_router_signals()

	var pulse_actor_ids: Array[String] = []
	expression.pulse_released.connect(
		func(
			_token: StringName,
			_expression_id: StringName,
			_sequence: int,
			actor_id: String
		) -> void:
			pulse_actor_ids.append(actor_id)
	)

	router.expression_phase_received.emit(_intent(InputIntent.Phase.BEGIN, 106, 73))
	_expect(
		expression._active_actor_id == "player",
		"Bridge BEGIN captures actor_id from the actor root metadata"
	)

	player.set_meta("actor_id", "npc")
	router.expression_phase_received.emit(_intent(InputIntent.Phase.END, 107, 73))
	_expect(
		pulse_actor_ids == ["player"],
		"END emits the actor_id captured at BEGIN even after actor metadata changes"
	)
	_expect(
		expression._active_actor_id.is_empty() and expression._active_input_sequence == 0,
		"successful END clears the active actor identity"
	)

	fixture.free()
	expression.free()


func _test_cancel_clears_identity_without_pulse() -> void:
	var expression := _new_expression()
	var fixture := Node3D.new()
	fixture.name = "ActorIdentityCancelFixture"
	root.add_child(fixture)

	var router := InputRouter.new()
	router.name = "InputRouter"
	fixture.add_child(router)

	var player := Node3D.new()
	player.name = "Player"
	player.set_meta("actor_id", "player")
	fixture.add_child(player)

	var bridge := PlayerInputBridge.new()
	bridge.actor_identity_path = NodePath("../Player")
	fixture.add_child(bridge)
	bridge._router = router
	bridge._expression_system = expression
	bridge._connect_router_signals()

	var pulse_count: Array[int] = []
	var cancellation_count: Array[int] = []
	expression.pulse_released.connect(
		func(
			_token: StringName,
			_expression_id: StringName,
			_sequence: int,
			_actor_id: String
		) -> void:
			pulse_count.append(1)
	)
	expression.expression_cancelled.connect(
		func(_expression_id: StringName, _sequence: int, _reason: int) -> void:
			cancellation_count.append(1)
	)

	router.expression_phase_received.emit(_intent(InputIntent.Phase.BEGIN, 108, 74))
	_expect(
		expression._active_actor_id == "player",
		"CANCEL setup begins with a captured player identity"
	)
	router.expression_phase_received.emit(
		_intent(
			InputIntent.Phase.CANCEL,
			109,
			74,
			InputIntent.CancelReason.TOUCH_CANCELLED
		)
	)

	_expect(pulse_count.is_empty(), "CANCEL does not emit pulse_released")
	_expect(cancellation_count.size() == 1, "CANCEL emits exactly one cancellation event")
	_expect(
		expression._active_actor_id.is_empty() and expression._active_input_sequence == 0,
		"CANCEL clears the active actor identity and expression"
	)

	fixture.free()
	expression.free()


func _test_axiao_filters_non_player_and_accepts_player() -> void:
	var player := Node3D.new()
	var companion := AXiaoCompanion.new()
	var interaction_system := InteractionSystem.new()
	interaction_system.name = "InteractionSystem"
	root.add_child(interaction_system)
	root.add_child(player)
	companion.interaction_system_path = NodePath("../InteractionSystem")
	root.add_child(companion)
	companion._player = player
	companion.reaction_range = 5.0

	var reactions: Array[StringName] = []
	companion.reacted_to_expression.connect(
		func(expression_id: StringName) -> void:
			reactions.append(expression_id)
	)

	companion._on_player_expression(&"npc-pulse", &"laugh", 1, "axiao")
	_expect(
		reactions.is_empty() and not companion._seen_laugh_pulse_tokens.has(&"npc-pulse"),
		"AXiao ignores a non-player actor identity"
	)

	companion._on_player_expression(&"player-pulse", &"laugh", 2, "player")
	_expect(
		reactions == [&"laugh"] and companion._seen_laugh_pulse_tokens.has(&"player-pulse"),
		"AXiao preserves the player expression reaction path"
	)

	companion.free()
	player.free()
	interaction_system.free()


func _new_expression() -> ExpressionSystem:
	var expression := ExpressionSystem.new()
	expression.release_cooldown_seconds = 0.0
	root.add_child(expression)
	return expression


func _intent(
	phase: int,
	sequence: int,
	pointer_id: int,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.TOUCH,
		0,
		pointer_id,
		Time.get_ticks_usec(),
		cancel_reason
	)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
