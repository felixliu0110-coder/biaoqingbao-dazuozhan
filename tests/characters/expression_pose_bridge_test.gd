extends SceneTree

var _passed := 0
var _failed := 0
var _last_actor_id: String = ""
var _pulse_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "T01 first encounter scene loads with expression bridge")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await physics_frame

	var expression := scene.get_node("ExpressionSystem") as ExpressionSystem
	var bridge := scene.get_node("ExpressionPoseBridge")
	var visual := scene.get_node("Player/VisualRoot/MotionVisual") as AXiaoPlayerMotionVisual
	var axiao := scene.get_node("AXiao")
	_expect(
		bridge.get("_expression_system") == expression and bridge.get("_motion_visual") == visual,
		"T01 bridge resolves the explicit ExpressionSystem and Player MotionVisual references"
	)
	_expect(bridge.get("_motion_visual") != axiao.get_node_or_null("VisualRoot/MotionVisual"),
		"T08 bridge target is the Player rig, not the story companion")

	expression.release_cooldown_seconds = 0.0
	expression.pulse_released.connect(_on_pulse_released)
	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 1), "player")
	_expect(
		visual._preparing_expression_id == ExpressionIds.LAUGH and visual._preparing_weight == 0.0,
		"T02 production BEGIN enters the matching persistent preparation state"
	)
	for _index in range(12):
		visual._process(0.10)
	_expect(
		visual._preparing_expression_id == ExpressionIds.LAUGH and visual._preparing_weight > 0.95,
		"T03 preparation remains present after repeated visual samples"
	)

	expression.handle_expression_intent(_intent(InputIntent.Phase.END, 2), "player")
	_expect(
		visual._preparing_expression_id.is_empty() and visual._active_gesture == ExpressionIds.LAUGH,
		"T04 matching production END clears preparation before starting the emission pose"
	)
	visual._process(0.08)
	_expect(
		visual._active_gesture == ExpressionIds.LAUGH,
		"T05 emission remains active after END and is not cleared by the bridge"
	)

	expression.handle_expression_intent(_intent(InputIntent.Phase.BEGIN, 3), "player")
	_expect(visual._preparing_expression_id == ExpressionIds.LAUGH, "T06 second production BEGIN re-enters preparation")
	expression.handle_expression_intent(_intent(
		InputIntent.Phase.CANCEL, 4, InputIntent.CancelReason.TOUCH_CANCELLED
	), "player")
	_expect(
		visual._preparing_expression_id.is_empty() and _pulse_count == 1,
		"T06 matching production CANCEL clears preparation and emits no additional pulse"
	)

	# Inject malformed/stale event arguments at the bridge handler boundary only.
	bridge.call("_handle_expression_started", ExpressionIds.SKEPTIC, 5)
	var gesture_before_stale := visual._active_gesture
	bridge.call("_handle_pulse_released", ExpressionIds.SKEPTIC, 6)
	_expect(
		visual._preparing_expression_id == ExpressionIds.SKEPTIC
		and bridge.get("_preparing_input_sequence") == 5
		and visual._active_gesture == gesture_before_stale,
		"T07 nonmatching END neither transfers preparation nor alters an active emission"
	)
	bridge.call("_handle_expression_cancelled", ExpressionIds.SKEPTIC, 6)
	_expect(
		visual._preparing_expression_id == ExpressionIds.SKEPTIC
		and bridge.get("_preparing_input_sequence") == 5,
		"T07 nonmatching CANCEL leaves the current preparation untouched"
	)
	bridge.call("_handle_expression_cancelled", ExpressionIds.SKEPTIC, 5)
	_expect(visual._preparing_expression_id.is_empty(), "T07 matching cancellation handler clears its own preparation")

	_expect(
		_count_connections_to(expression, "expression_started", bridge.get_instance_id()) == 1
		and _count_connections_to(expression, "pulse_released", bridge.get_instance_id()) == 1
		and _count_connections_to(expression, "expression_cancelled", bridge.get_instance_id()) == 1,
		"T08 bridge subscribes to all three lifecycle signals and no AXiao node")
	var player := scene.get_node("Player") as CharacterBody3D
	var original_position := player.global_position
	var original_velocity := player.velocity
	visual.play_pose(ExpressionIds.SKEPTIC)
	visual._process(0.05)
	_expect(
		player.global_position.is_equal_approx(original_position)
		and player.velocity.is_equal_approx(original_velocity),
		"T10 expression presentation does not modify Player physical position or velocity"
	)

	var bridge_instance_id := bridge.get_instance_id()
	bridge.queue_free()
	await physics_frame
	_expect(
		_count_connections_to(expression, "expression_started", bridge_instance_id) == 0
		and _count_connections_to(expression, "pulse_released", bridge_instance_id) == 0
		and _count_connections_to(expression, "expression_cancelled", bridge_instance_id) == 0,
		"T09 removing the bridge disconnects all three lifecycle signals"
	)
	scene.queue_free()
	await physics_frame
	_finish()


func _intent(phase: int, sequence: int, cancel_reason: int = InputIntent.CancelReason.NONE) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.KEYBOARD,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec(),
		cancel_reason
	)


func _count_connections_to(source: Object, signal_name: String, target_instance_id: int) -> int:
	var count := 0
	for connection in source.get_signal_connection_list(signal_name):
		var callback: Callable = connection["callable"]
		if callback.get_object_id() == target_instance_id:
			count += 1
	return count


func _on_pulse_released(
	_pulse_token: StringName,
	_expression_id: StringName,
	_input_sequence: int,
	actor_id: String
) -> void:
	_pulse_count += 1
	_last_actor_id = actor_id


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Expression pose bridge tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
