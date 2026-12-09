extends SceneTree

class FakeExpressionTarget extends Node3D:
	var receive_count: int = 0

	func supports_expression(expression_id: StringName) -> bool:
		return expression_id == &"laugh"

	func is_expression_target_busy() -> bool:
		return false

	func get_expression_point() -> Vector3:
		return global_position + Vector3.UP

	func can_receive_expression(expression_id: StringName) -> bool:
		return supports_expression(expression_id)

	func receive_expression(_pulse_token: StringName, expression_id: StringName) -> bool:
		if not supports_expression(expression_id):
			return false
		receive_count += 1
		return true


var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var world := Node3D.new()
	world.name = "PulseIdempotencyTestWorld"
	root.add_child(world)

	var actor := Node3D.new()
	actor.name = "Actor"
	world.add_child(actor)

	var target := FakeExpressionTarget.new()
	target.name = "Target"
	target.position = Vector3(0.0, 0.0, -2.0)
	world.add_child(target)

	var resolver := TargetResolver.new()
	resolver.name = "TargetResolver"
	world.add_child(resolver)

	var interaction := WorldInteraction.new()
	interaction.bind_runtime(resolver, null, actor, null)

	await physics_frame
	_expect(
		resolver.register_expression_target(target, &"stable_target") > 0,
		"target registers with a stable identity"
	)

	const TOKEN_COUNT: int = 270
	const FIRST_TOKEN: StringName = &"pulse_000"
	var all_unique_tokens_succeeded := true
	for index in TOKEN_COUNT:
		var token := StringName("pulse_%03d" % index)
		var result := resolver.resolve_request(
			token,
			&"laugh",
			Vector3(0.0, 1.0, 0.0),
			Vector3.FORWARD,
			5.0,
			42.0,
			actor
		)
		if not result.is_resolved():
			all_unique_tokens_succeeded = false
			break
		var settled := interaction.settle_resolution_result(token, &"laugh", result)
		if int(settled.get("status", -1)) != WorldInteraction.Status.ACCEPTED:
			all_unique_tokens_succeeded = false
			break

	_expect(
		all_unique_tokens_succeeded,
		"270 unique pulse tokens resolve and settle beyond the former 256-entry limits"
	)
	_expect(
		target.receive_count == TOKEN_COUNT,
		"all unique pulse tokens reach the target exactly once"
	)

	# Move the target out of range. Replaying the oldest token must return the
	# original resolution and settlement, not perform a fresh world query.
	target.position = Vector3(100.0, 0.0, 0.0)
	var replayed_resolution := resolver.resolve_request(
		FIRST_TOKEN,
		&"laugh",
		Vector3(0.0, 1.0, 0.0),
		Vector3.FORWARD,
		5.0,
		42.0,
		actor
	)
	_expect(
		replayed_resolution.is_resolved(),
		"oldest pulse resolution remains stable after 270 later pulses"
	)
	var replayed_settlement := interaction.settle_resolution_result(
		FIRST_TOKEN,
		&"laugh",
		replayed_resolution
	)
	_expect(
		int(replayed_settlement.get("status", -1)) == WorldInteraction.Status.ACCEPTED,
		"oldest pulse settlement remains accepted after 270 later pulses"
	)
	_expect(
		target.receive_count == TOKEN_COUNT,
		"replaying an old pulse never invokes the target a second time"
	)

	var previous_session_handle := replayed_resolution.target_handle
	interaction.clear_session_ledger()
	_expect(
		not resolver.validate_handle(previous_session_handle),
		"starting a new interaction session invalidates every prior-session target handle"
	)
	_expect(
		resolver._registered.has(&"stable_target"),
		"starting a new interaction session preserves live target registrations"
	)
	interaction.free()
	root.remove_child(world)
	world.free()
	await process_frame

	print("PULSE IDEMPOTENCY LIFETIME: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + description)
