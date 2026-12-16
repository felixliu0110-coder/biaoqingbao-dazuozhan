extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)

	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_collider := CollisionShape3D.new()
	var player_shape := CapsuleShape3D.new()
	player_shape.radius = 0.28
	player_shape.height = 1.3
	player_collider.shape = player_shape
	player.add_child(player_collider)
	var motor := CharacterMotor.new()
	motor.name = "CharacterMotor"
	player.add_child(motor)
	world.add_child(player)
	# The timed pulse sequences rely on scripted anchor positions matching the
	# previous bare-body fixture; keep the Motor out of the physics loop there
	# so move_and_slide does not separate the body off the anchor surface.
	motor.set_physics_process(false)

	var flow := LevelFlow.new()
	flow.name = "LevelFlow"
	world.add_child(flow)
	var expressions := ExpressionSystem.new()
	expressions.name = "ExpressionSystem"
	world.add_child(expressions)

	var packed := load("res://scenes/encounters/chapter01_root_overlook_graybox.tscn") as PackedScene
	_expect(packed != null, "the optional root-overlook scene exists")
	if packed == null:
		_finish()
		return

	var overlook := packed.instantiate() as Chapter01RootOverlook
	overlook.level_flow_path = NodePath("../LevelFlow")
	overlook.player_path = NodePath("../Player")
	overlook.motor_path = NodePath("../Player/CharacterMotor")
	overlook.expression_system_path = NodePath("../ExpressionSystem")
	var seed := overlook.get_node("RootEchoSeed") as RootOverlookEchoSeed
	seed.player_path = NodePath("../../Player")
	seed.expression_system_path = NodePath("../../ExpressionSystem")
	seed.level_flow_path = NodePath("../../LevelFlow")
	world.add_child(overlook)
	await process_frame

	var branch := overlook.get_node("Branch")
	var platforms: Array[Node] = [
		branch.get_node("RootStep01"),
		branch.get_node("RootStep02"),
		branch.get_node("Lookout")
	]
	var canopy_step := branch.get_node("EchoCanopyStep01") as StaticBody3D
	var canopy_lookout := branch.get_node("EchoCanopyLookout") as StaticBody3D
	var bridge_step := branch.get_node("EchoCanopyStep02") as StaticBody3D
	var bridge_lookout := branch.get_node("CanopyEchoLookout") as StaticBody3D
	_expect(not overlook.is_unlocked(), "the overlook stays closed before both required chapter experiences")
	_expect((canopy_step.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the echo canopy starts physically absent")
	_expect(not (canopy_step.get_node("MeshInstance3D") as MeshInstance3D).visible, "the echo canopy starts visually absent")
	_expect((canopy_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the canopy lookout starts physically absent")
	_expect((bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the second echo bridge starts physically absent")
	_expect(not (bridge_lookout.get_node("MeshInstance3D") as MeshInstance3D).visible, "the far canopy lookout starts visually absent")
	for platform in platforms:
		_expect((platform.get_node("CollisionShape3D") as CollisionShape3D).disabled, "each branch platform starts without collision")

	flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
	await process_frame
	_expect(not overlook.is_unlocked(), "answering the heart alone does not unlock the optional overlook")
	flow.confirm_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	await process_frame
	_expect(overlook.is_unlocked(), "the branch requires both a heart answer and the learned interruption")
	for platform in platforms:
		_expect(not (platform.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the learned branch enables real platform collision")
		_expect((platform.get_node("MeshInstance3D") as MeshInstance3D).visible, "the learned branch reveals each platform mesh")

	var lookout := branch.get_node("Lookout") as StaticBody3D
	var physics_player := CharacterBody3D.new()
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.28
	capsule_shape.height = 1.3
	capsule.shape = capsule_shape
	physics_player.add_child(capsule)
	world.add_child(physics_player)
	physics_player.global_position = lookout.global_position + Vector3.UP * 2.0
	await physics_frame
	var landed_on_lookout := false
	for _tick in 90:
		physics_player.velocity = Vector3(0.0, -4.0, 0.0)
		physics_player.move_and_slide()
		if physics_player.is_on_floor():
			for collision_index in physics_player.get_slide_collision_count():
				if physics_player.get_slide_collision(collision_index).get_collider() == lookout:
					landed_on_lookout = true
					break
			break
		await physics_frame
	_expect(landed_on_lookout, "a real CharacterBody3D lands on the revealed lookout platform")

	player.global_position = lookout.global_position + Vector3.UP * 1.0
	motor.stop_horizontal_motion()
	expressions.pulse_released.emit(&"root_overlook_test", &"laugh", 1, "player")
	await process_frame
	await physics_frame
	_expect(seed.is_revealed(), "laughing from the physical lookout reveals the hidden root echo seed")
	_expect(not seed.is_collected(), "revealing the seed does not count as collecting it")

	player.global_position = seed.global_position
	motor.stop_horizontal_motion()
	await physics_frame
	await physics_frame
	_expect(seed.is_collected(), "entering the seed pickup Area3D with the real player body collects it")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED), "the root echo seed discovery is durable")

	_expect((canopy_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"finding the root seed alone does not reveal the remembered canopy")
	flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED)
	await process_frame
	_expect((canopy_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"one companion reflection is not enough to connect the two seed experiences")
	flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED)
	await process_frame
	_expect(not (canopy_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"reflecting on both shared seeds reveals the first canopy stepping stone")
	_expect(not (canopy_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the paired reflections reveal a real upper canopy lookout")
	_expect((canopy_lookout.get_node("MeshInstance3D") as MeshInstance3D).visible,
		"the upper canopy lookout is visible when its collision becomes available")

	physics_player.global_position = canopy_lookout.global_position + Vector3.UP * 2.0
	physics_player.velocity = Vector3.ZERO
	await physics_frame
	var landed_on_canopy := false
	for _tick in 90:
		physics_player.velocity = Vector3(0.0, -4.0, 0.0)
		physics_player.move_and_slide()
		if physics_player.is_on_floor():
			for collision_index in physics_player.get_slide_collision_count():
				if physics_player.get_slide_collision(collision_index).get_collider() == canopy_lookout:
					landed_on_canopy = true
					break
			break
		await physics_frame
	_expect(landed_on_canopy, "a real CharacterBody3D can land on the newly revealed canopy lookout")
	_expect((bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"reaching the first canopy lookout alone does not reveal the far bridge")

	player.global_position = lookout.global_position + Vector3.UP
	expressions.pulse_released.emit(&"canopy_wrong_place", &"laugh", 2, "player")
	await create_timer(1.0).timeout
	_expect((bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"laughing from the lower root lookout cannot trigger the canopy echo bridge")

	player.global_position = canopy_lookout.global_position + Vector3.UP
	expressions.pulse_released.emit(&"canopy_wrong_expression", &"affection", 3, "player")
	await create_timer(1.0).timeout
	_expect((bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the canopy bridge requires the already-unlocked laugh expression")

	expressions.pulse_released.emit(&"canopy_delayed_echo", &"laugh", 4, "player")
	await process_frame
	_expect((bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the canopy echo bridge does not appear immediately with the laugh")
	await create_timer(1.0).timeout
	await physics_frame
	_expect(not (bridge_step.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the delayed canopy echo reveals the next real stepping stone")
	_expect(not (bridge_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the delayed echo reveals the far canopy lookout collision")
	_expect((bridge_lookout.get_node("MeshInstance3D") as MeshInstance3D).visible,
		"the far canopy lookout appears visually with its collision")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_CANOPY_ECHO_BRIDGE),
		"the delayed echo bridge discovery is durably recorded")

	physics_player.global_position = bridge_lookout.global_position + Vector3.UP * 2.0
	physics_player.velocity = Vector3.ZERO
	await physics_frame
	var landed_on_far_canopy := false
	for _tick in 90:
		physics_player.velocity = Vector3(0.0, -4.0, 0.0)
		physics_player.move_and_slide()
		if physics_player.is_on_floor():
			for collision_index in physics_player.get_slide_collision_count():
				if physics_player.get_slide_collision(collision_index).get_collider() == bridge_lookout:
					landed_on_far_canopy = true
					break
			break
		await physics_frame
	_expect(landed_on_far_canopy, "a real CharacterBody3D can cross and land on the far echo lookout")

	motor.set_physics_process(true)
	player.global_position = canopy_lookout.global_position + Vector3.UP * 0.7
	motor.stop_horizontal_motion()
	await physics_frame
	overlook._canopy_signal_elapsed = 2.4
	overlook._process(0.9)
	_expect(not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"the first canopy lookout cannot grant the distant pause observation")
	player.global_position = bridge_lookout.global_position + Vector3.UP * 0.7
	motor.set_physics_process(true)
	motor.set_motion_locked(false)
	motor.set_move_direction(Vector3.RIGHT)
	await physics_frame
	await physics_frame
	overlook._canopy_signal_elapsed = 2.4
	overlook._process(0.9)
	_expect(not flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"moving across the far lookout cannot be mistaken for observing its still signal")
	motor.set_physics_process(false)
	motor.reset_motion(Transform3D(Basis.IDENTITY, bridge_lookout.global_position + Vector3.UP * 0.7))
	overlook._canopy_signal_elapsed = 2.4
	overlook._process(0.9)
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"standing still through the far leaves' matched pause records a durable canopy observation")
	var left_signal_leaf := overlook.get_node("Branch/CanopyEchoLookout/CanopyPauseSignal/LeftLeaf") as Node3D
	var right_signal_leaf := overlook.get_node("Branch/CanopyEchoLookout/CanopyPauseSignal/RightLeaf") as Node3D
	_expect(is_equal_approx(left_signal_leaf.rotation.z, 0.34) and is_equal_approx(right_signal_leaf.rotation.z, -0.34),
		"the two canopy leaves visibly settle into their matched inward pause")

	var saved := flow.get_progress_snapshot()
	flow.restore_from_snapshot(saved)
	await process_frame
	_expect(not seed.is_revealed() and seed.is_collected(), "restoring a collected seed does not reveal it again")
	_expect(not (canopy_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the companion's two reflections keep the canopy route open after save restoration")
	_expect(not (bridge_lookout.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"the delayed echo bridge remains open after save restoration")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL),
		"the far canopy pause observation survives save restoration")
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Root overlook tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
