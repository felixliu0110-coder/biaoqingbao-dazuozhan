extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)

	var floor := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	floor.add_child(floor_shape)
	floor.position.y = -0.5
	world.add_child(floor)

	var player := CharacterBody3D.new()
	player.position = Vector3(-1.2, 0.6, 0.0)
	var player_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.2
	player_shape.shape = capsule
	player.add_child(player_shape)
	world.add_child(player)

	var motor := CharacterMotor.new()
	motor.name = "CharacterMotor"
	player.add_child(motor)
	var push_controller := SeedPodPushController.new()
	player.add_child(push_controller)
	var push_events: Array[Dictionary] = []
	push_controller.pod_pushed.connect(
		func(pushed_pod: RigidBody3D, impulse: Vector3) -> void:
			push_events.append({"pod": pushed_pod, "impulse": impulse})
	)

	var pod := RigidBody3D.new()
	pod.name = "SeedPod"
	pod.mass = 0.8
	pod.linear_damp = 1.5
	pod.angular_damp = 2.0
	pod.position = Vector3(0.0, 0.24, 0.0)
	var pod_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.24
	pod_shape.shape = sphere
	pod.add_child(pod_shape)
	world.add_child(pod)

	await _frames(5)
	var start := pod.global_position
	motor.set_move_direction(Vector3.RIGHT)
	await _frames(90)
	motor.stop_horizontal_motion()
	await _frames(20)

	_expect(pod.global_position.x > start.x + 0.25,
		"contact push controller physically displaces a RigidBody3D seed pod")
	_expect(push_events.size() > 0,
		"actual CharacterBody3D contact emits authoritative pod-pushed evidence")
	if push_events.size() > 0:
		_expect(push_events[0]["pod"] == pod,
			"push evidence identifies the exact contacted seed pod")
		_expect((push_events[0]["impulse"] as Vector3).length() > 0.0,
			"push evidence carries the applied non-zero impulse")
	_expect(pod.linear_velocity.length() < 3.0,
		"seed pod remains within a controllable velocity range after contact impulses")
	_expect(is_finite(pod.global_position.x) and is_finite(pod.linear_velocity.x),
		"seed pod transform and velocity remain finite")

	print("Character push seed pod test: %d passed, %d failed" % [_passed, _failed])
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
