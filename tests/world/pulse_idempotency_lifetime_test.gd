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
	var first_token := StringName("pulse_000")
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
		_expect(result.is_resolved(), "unique pulse %d resolves" % index)
		var settled := interaction.settle_resolution_result(token, &"laugh", result)
		_expect(
			int(settled.get("status", -1)) == WorldInteraction.Status.ACCEPTED,
			"unique pulse %d settles once" % index
		)

	_expect(target.receive_count == TOKEN_COUNT, "all unique pulse tokens reach the target exactly once")

	# Move the target out of range. Replaying the oldest token must return the
	# original resolution and settlement, not perform a fresh world query.
	target.position = Vector3(100.0, 0.0, 0.0)
	var replayed_resolution := resolver.resolve_request(
		first_token,
		&"laugh",
		Vector3(0.0, 1.0, 0.0),
		Vector3.FORWARD,
		5.0,
		42.0,
		actor
	)
	_expect(
		replayed_resolution.is_resolved(),
		"oldest pulse resolution remains stable beyond the former 256-entry cache limit"
	)
	var replayed_settlement := interaction.settle_resolution_result(
		first_token,
		&"laugh",
		replayed_resolution
	)
	_expect(
		int(replayed_settlement.get("status", -1)) == WorldInteraction.Status.ACCEPTED,
		"oldest pulse settlement remains accepted after more than 256 later pulses"
	)
	_expect(
		target.receive_count == TOKEN_COUNT,
		"replaying an old pulse never invokes the target a second time"
	)

	print("PULSE IDEMPOTENCY LIFETIME: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + description)
