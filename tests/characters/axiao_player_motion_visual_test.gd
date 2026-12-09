extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(is_instance_valid(packed), "resonance playground loads with the player visual rig")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var visual := scene.get_node("Player/VisualRoot/MotionVisual") as AXiaoPlayerMotionVisual
	var model := scene.get_node("Player/VisualRoot/AxiaoModel") as Node3D
	var left_arm := model.get_node("LeftArm") as Node3D
	var right_arm := model.get_node("RightArm") as Node3D
	var step_02 := scene.get_node("World/AlternateRoute/Step02") as StaticBody3D
	var step_03 := scene.get_node("World/AlternateRoute/Step03") as StaticBody3D
	var step_02_shape := step_02.get_node("CollisionShape3D") as CollisionShape3D
	var step_03_shape := step_03.get_node("CollisionShape3D") as CollisionShape3D
	var step_02_box := step_02_shape.shape as BoxShape3D
	var step_03_box := step_03_shape.shape as BoxShape3D
	var overlap_x := maxf(0.0, minf(step_02.global_position.x + step_02_box.size.x * 0.5, step_03.global_position.x + step_03_box.size.x * 0.5) - maxf(step_02.global_position.x - step_02_box.size.x * 0.5, step_03.global_position.x - step_03_box.size.x * 0.5))
	var overlap_z := maxf(0.0, minf(step_02.global_position.z + step_02_box.size.z * 0.5, step_03.global_position.z + step_03_box.size.z * 0.5) - maxf(step_02.global_position.z - step_02_box.size.z * 0.5, step_03.global_position.z - step_03_box.size.z * 0.5))
	_expect(overlap_x * overlap_z >= 0.6,
		"the upper two ordinary steps have a broad landing overlap instead of corner-to-corner contact")
	_expect(is_instance_valid(visual), "A-Xiao motion presentation is attached to the existing playable character")
	if not is_instance_valid(visual):
		scene.queue_free()
		await process_frame
		_finish()
		return

	var original_velocity := player.velocity
	var original_position := player.global_position
	visual._on_snapshot_updated(MotorSnapshot.new(
		false, MotorSnapshot.VerticalPhase.RISING, false, false,
		Vector3(0.0, 7.0, 0.0), Vector3.UP, false, 1, 0
	))
	# Allow the presentation blend to settle before asserting the final jump pose.
	for _index in range(4):
		visual._process(0.12)
	_expect(left_arm.rotation.z < -1.8 and right_arm.rotation.z > 1.8
		and left_arm.to_global(left_arm.get_node("Hand").position).y > left_arm.global_position.y
		and right_arm.to_global(right_arm.get_node("Hand").position).y > right_arm.global_position.y,
		"both hands rise above their shoulder pivots and lift outward together during the jump")
	_expect(left_arm.rotation.x < 0.0 and right_arm.rotation.x < 0.0,
		"jump pose adds a small forward pitch without replacing the hand-lift motion")
	var jump_left_z := left_arm.rotation.z
	var jump_right_z := right_arm.rotation.z

	visual._on_snapshot_updated(MotorSnapshot.new(
		false, MotorSnapshot.VerticalPhase.FALLING, false, false,
		Vector3(0.0, -3.0, 0.0), Vector3.DOWN, false, 2, 0
	))
	for _index in range(4):
		visual._process(0.12)
	_expect(absf(left_arm.rotation.z) < absf(jump_left_z)
		and absf(right_arm.rotation.z) < absf(jump_right_z),
		"both arms recover from the raised jump pose during descent")

	visual._on_snapshot_updated(MotorSnapshot.new(
		true, MotorSnapshot.VerticalPhase.GROUNDED, false, false,
		Vector3.ZERO, Vector3.UP, false, 3, 0
	))
	for _index in range(12):
		visual._process(0.08)
	_expect(absf(left_arm.rotation.z - visual._base_left_arm_rotation.z) < 0.08
		and absf(right_arm.rotation.z - visual._base_right_arm_rotation.z) < 0.08,
		"both arms return close to their authored resting pose after landing")

	visual._on_snapshot_updated(MotorSnapshot.new(
		true, MotorSnapshot.VerticalPhase.GROUNDED, false, false,
		Vector3(3.5, 0.0, 0.0), Vector3.UP, false, 4, 0
	))
	for _index in range(8):
		visual._process(0.08)
	_expect(absf(left_arm.rotation.x - right_arm.rotation.x) > 0.04,
		"walking produces alternating arm swing instead of a static floating pose")

	var scale_before_landing := model.scale
	visual._on_snapshot_updated(MotorSnapshot.new(
		true, MotorSnapshot.VerticalPhase.GROUNDED, true, false,
		Vector3.ZERO, Vector3.UP, false, 3, 1
	))
	visual._process(0.02)
	_expect(model.scale.y < scale_before_landing.y,
		"landing produces a brief readable squash response")

	_expect(player.velocity.is_equal_approx(original_velocity),
		"visual animation never writes the CharacterBody3D velocity")
	_expect(player.global_position.is_equal_approx(original_position),
		"visual animation never moves the physical player root")
	scene.queue_free()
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
	print("A-Xiao player motion visual tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
