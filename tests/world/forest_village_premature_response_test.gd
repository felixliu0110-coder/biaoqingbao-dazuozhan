extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/forest_village_premature_response.tscn") as PackedScene
	_expect(is_instance_valid(packed), "forest village encounter scene resource loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var encounter := packed.instantiate() as Node3D
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(encounter)
	await _frames(2)

	var pod := encounter.get_node("SeedPod") as RigidBody3D
	var resident := encounter.get_node("ResidentReceiver") as PrematureResponseResident
	var worker := encounter.get_node("ResidentWorker") as PrematureResponseResident
	var coordinator := encounter as ForestVillagePrematureResponse
	pod.freeze = true
	var pod_start := pod.global_transform

	await _frames(210)

	_expect(resident.state == PrematureResponseResident.State.OBSERVING,
		"resident completes fixed premature reach and empty-handed inspection")
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.MISMATCH_CONFIRMED,
		"encounter confirms mismatch from the actual pod position")
	_expect(pod.global_transform.is_equal_approx(pod_start),
		"resident response never moves or captures the physical seed pod")
	_expect(worker.state != resident.state,
		"second resident keeps an independent response beat")

	coordinator.reset_seed_pod()
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"seed recovery returns the encounter to a repeatable state")
	_expect(pod.linear_velocity.is_zero_approx() and pod.angular_velocity.is_zero_approx(),
		"seed recovery clears stale linear and angular velocity")
	_expect(resident.state == PrematureResponseResident.State.WORKING,
		"resident response resets without stacking animation state")

	print("Forest village premature response tests: %d passed, %d failed" % [_passed, _failed])
	encounter.queue_free()
	world.queue_free()
	quit(0 if _failed == 0 else 1)


func _frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Forest village premature response tests: %d passed, %d failed" % [_passed, _failed])
	quit(1)
