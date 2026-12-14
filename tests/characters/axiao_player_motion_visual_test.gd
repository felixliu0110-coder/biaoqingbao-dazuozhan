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
	var original_model_position := model.position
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

	_expect(visual.play_pose(&"laugh"), "laugh pose can be played by the presentation layer")
	for _index in range(3):
		visual._process(0.06)
	var laugh_left_z := left_arm.rotation.z
	var laugh_right_z := right_arm.rotation.z
	_expect(laugh_left_z < -0.45 and laugh_right_z > 0.45,
		"laugh uses the established symmetric outward arm accents")
	_expect(visual.play_pose(&"curiosity"), "curiosity pose can be played independently")
	for _index in range(5):
		visual._process(0.10)
	var curiosity_left_hand := model.get_node("LeftArm/Hand") as Node3D
	var curiosity_right_hand := model.get_node("RightArm/Hand") as Node3D
	_expect(curiosity_left_hand.rotation.x < -0.35 and curiosity_right_hand.rotation.x > 0.10,
		"curiosity gives the left hand a distinct head-side gesture while the right hand gathers inward")
	_expect(absf(left_arm.rotation.z - right_arm.rotation.z) > 0.45,
		"curiosity is not a mirrored two-arm pose")
	var curiosity_body_tilt := model.rotation.z
	_expect(curiosity_body_tilt > 0.12, "curiosity includes a slow forward body inclination")
	_expect(visual.play_pose(&"startle"), "startle pose can be played independently")
	visual._process(0.12)
	_expect(left_arm.rotation.z > 0.30 and right_arm.rotation.z < -0.30,
		"startle uses a fast outward arm burst distinct from laugh")
	_expect(model.position.z > original_model_position.z - 0.01,
		"startle recoils the visual body without moving the physical player root")
	_expect(visual.play_pose(&"sharing"), "sharing pose can be played independently")
	for _index in range(4):
		visual._process(0.10)
	var sharing_left_hand := model.get_node("LeftArm/Hand") as Node3D
	var sharing_right_hand := model.get_node("RightArm/Hand") as Node3D
	_expect(sharing_right_hand.rotation.x > 0.70 and sharing_left_hand.rotation.x < -0.20,
		"sharing assigns the right palm to the forward offering and keeps the left hand at the chest")
	_expect(model.position.z < original_model_position.z,
		"sharing leans the visual body toward the player with a different weight shift")
	# Preparation is event-driven and remains active beyond any emission animation duration.
	_expect(visual.set_preparing_pose(ExpressionIds.SKEPTIC), "skeptic preparation pose can be entered independently")
	for _index in range(12):
		visual._process(0.10)
	_expect(
		visual._preparing_expression_id == ExpressionIds.SKEPTIC and visual._preparing_weight > 0.95,
		"preparation remains active across repeated visual samples without an animation timeout"
	)
	visual.clear_preparing_pose()
	visual._process(0.05)
	_expect(visual._preparing_expression_id.is_empty(), "clear_preparing_pose exits only the preparation state")

	# Compare sampled rig output, not expression IDs, to prove laugh and skeptic are visually distinct.
	_expect(visual.play_pose(ExpressionIds.LAUGH), "laugh emission pose remains playable")
	for _index in range(3):
		visual._process(0.08)
	var laugh_sample := Vector3(left_arm.rotation.z, right_arm.rotation.z, (model.get_node("RightArm/Hand") as Node3D).rotation.x)
	_expect(visual.play_pose(ExpressionIds.SKEPTIC), "skeptic emission pose is playable")
	for _index in range(3):
		visual._process(0.08)
	var skeptic_sample := Vector3(left_arm.rotation.z, right_arm.rotation.z, (model.get_node("RightArm/Hand") as Node3D).rotation.x)
	_expect(
		laugh_sample.distance_to(skeptic_sample) > 0.30,
		"laugh and skeptic produce measurably different arm/hand rig samples"
	)

	# Clearing preparation must not clear an already-running emission.
	_expect(visual.play_pose(ExpressionIds.LAUGH), "emission can start before a preparation clear")
	visual._process(0.06)
	_expect(visual.set_preparing_pose(ExpressionIds.SKEPTIC), "a preparation can coexist while emission is running")
	var active_emission_before_clear := visual._active_gesture
	visual.clear_preparing_pose()
	_expect(
		visual._active_gesture == active_emission_before_clear and visual._active_gesture == ExpressionIds.LAUGH,
		"clear_preparing_pose does not cancel or replace the active emission"
	)
	_expect(not visual.play_pose(&"unknown_pose"), "unsupported pose IDs are rejected without creating a new action")
	for _index in range(20):
		visual._process(0.10)
	_expect(curiosity_left_hand.rotation.is_equal_approx(visual._base_left_hand_rotation)
		and sharing_right_hand.rotation.is_equal_approx(visual._base_right_hand_rotation),
		"gesture hands return to their authored neutral orientation after the end keyframe")
	_expect(
		visual._active_gesture.is_empty()
		and (model.get_node("RightArm/Hand") as Node3D).rotation.is_equal_approx(visual._base_right_hand_rotation),
		"the laugh/skeptic emission lifecycle completes and returns the rig to its neutral hand pose"
	)
	_expect(player.velocity.is_equal_approx(original_velocity)
		and player.global_position.is_equal_approx(original_position),
		"all four gesture animations leave physical movement and player position unchanged")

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
