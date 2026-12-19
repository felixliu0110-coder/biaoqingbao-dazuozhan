extends SceneTree
var _passed: int = 0
var _failed: int = 0
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first chapter scene loads for expression context test")
	if not is_instance_valid(packed):
		_finish()
		return
	var world := packed.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	var ability := world.get_node("ExpressionAbilityController") as ExpressionAbilityController
	var interaction := world.get_node("WorldInteraction") as WorldInteraction
	var companion := world.get_node("World/Encounters/LittleTimidRootGorge/Characters/LittleTimid") as LittleTimidCompanion
	_expect(is_instance_valid(ability) and is_instance_valid(interaction), "expression ability and world interaction are wired")
	interaction._finalize(&"laugh_target_accepted", WorldInteraction.Status.ACCEPTED, &"accepted", companion)
	ability._dispatch_self_ability(&"laugh_target_accepted", ExpressionIds.LAUGH)
	_expect(is_zero_approx(ability._reveal_time_left), "accepted contextual expression does not invoke self-only reveal state")
	interaction._finalize(&"skeptic_target_accepted", WorldInteraction.Status.ACCEPTED, &"accepted", companion)
	ability._dispatch_self_ability(&"skeptic_target_accepted", ExpressionIds.SKEPTIC)
	_expect(is_zero_approx(ability._reveal_time_left), "accepted contextual SKEPTIC does not trigger self-only reveal")
	ability._dispatch_self_ability(&"skeptic_without_target", ExpressionIds.SKEPTIC)
	_expect(ability._reveal_time_left > 0.0, "SKEPTIC retains self-reveal behavior when no target result exists")
	world.queue_free()
	await process_frame
	_finish()
func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
func _finish() -> void:
	print("Expression ability context tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
