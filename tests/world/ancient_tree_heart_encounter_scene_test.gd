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
	var player_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.5
	player_shape.shape = capsule
	player.add_child(player_shape)
	world.add_child(player)
	var level_flow := LevelFlow.new()
	level_flow.name = "LevelFlow"
	world.add_child(level_flow)
	var target_resolver := TargetResolver.new()
	target_resolver.name = "TargetResolver"
	world.add_child(target_resolver)
	var packed := load("res://scenes/encounters/ancient_tree_heart_mimic_encounter.tscn") as PackedScene
	_expect(packed != null, "the ancient tree heart encounter scene is available")
	if packed == null:
		_finish()
		return
	var encounter := packed.instantiate() as AncientTreeHeartMimic
	encounter.player_path = NodePath("../Player")
	encounter.level_flow_path = NodePath("../LevelFlow")
	(encounter.get_node("ExpressionTargetRegistration") as ExpressionTargetRegistration).resolver_path = NodePath("../../TargetResolver")
	world.add_child(encounter)
	await process_frame
	var body := encounter.get_node("MimicBody") as Node3D
	var pad := encounter.get_node("RootLandingPad") as AnimatableBody3D
	var marker := encounter.get_node("TargetMarker") as Node3D
	var heart_core := pad.get_node("RootHeartCore") as MeshInstance3D
	var counter_bridge := encounter.get_node("CounterRouteBridge") as AnimatableBody3D
	var counter_bridge_shape := counter_bridge.get_node("CollisionShape3D") as CollisionShape3D
	var counter_bridge_visual := counter_bridge.get_node("MeshInstance3D") as MeshInstance3D
	var root_exit := encounter.get_node("RootHeartExitPath") as StaticBody3D
	var root_exit_shape := root_exit.get_node("CollisionShape3D") as CollisionShape3D
	var root_exit_visual := root_exit.get_node("MeshInstance3D") as MeshInstance3D
	var grove_ground := encounter.get_node("GroveGround") as Node3D
	var grove_mesh_instance := grove_ground.get_node("MeshInstance3D") as MeshInstance3D
	var grove_mesh := grove_mesh_instance.mesh as BoxMesh
	_expect(body != null and pad != null and marker != null, "the scene contains a readable mimic, physical root pad and target telegraph")
	_expect(encounter._player == player, "the encounter resolves the real player before its observation loop starts")
	_expect(target_resolver._registered.has(&"ancient_tree_root_heart"), "the hidden root heart is registered as a stable expression target")
	_expect(pad.get_node("CollisionShape3D").shape != null, "the shifting root pad retains a physical collision shape")
	_expect(grove_ground != null and grove_mesh_instance != null and grove_mesh != null, "the ancient tree grove owns a visible ground footprint")
	_expect(grove_mesh.size.is_equal_approx(Vector3(8.0, 0.25, 8.0)), "the grove clearing has an eight by eight metre visible footprint")
	_expect(is_equal_approx(grove_mesh_instance.position.y + grove_mesh.size.y * 0.5, 0.0), "the grove visual floor is flush with the continuous chapter ground")
	_expect(grove_ground.find_children("*", "CollisionShape3D", true, false).is_empty(), "the grove visual does not add a duplicate coplanar collider over the continuous world floor")
	_expect(pad is AnimatableBody3D and pad.sync_to_physics, "the moving root pad is physics-synced so CharacterBody3D can inherit its platform motion")
	_expect(heart_core != null and not heart_core.visible, "the root heart remains hidden until the player confirms the real landing condition")
	_expect(counter_bridge_shape != null and counter_bridge_shape.disabled and not counter_bridge_visual.visible, "the learned counter-route begins physically closed and visually absent")
	_expect(root_exit_shape.disabled and not root_exit_visual.visible, "the root-heart exit route starts physically closed and visually absent")
	for arm_name in ["LeftArm", "RightArm"]:
		var arm := body.get_node(arm_name) as Node3D
		var hand := arm.get_node("Hand") as Node3D
		var fingers := hand.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D and child.name != "Palm")
		_expect(fingers.size() == 5, arm_name + " has four fingers and an opposing thumb attached to its arm")
		for finger in fingers:
			var finger_capsule := (finger as MeshInstance3D).mesh as CapsuleMesh
			_expect(finger_capsule != null and finger_capsule.radius <= 0.03,
				arm_name + " keeps each digit narrow enough to remain visually distinct")
	_expect(encounter.shift_condition_on_first_observation, "the authored encounter shifts its real landing condition during the copy telegraph")
	_expect(encounter.observation_distance >= 0.9, "the mimic ignores small incidental player drift instead of reacting to every nudge")
	var initial_pad_position := pad.global_position
	player.global_position = Vector3(0.25, 0.0, 0.0)
	await process_frame
	_expect(encounter.state == AncientTreeHeartMimic.State.OBSERVING, "small incidental movement does not trigger the mimic encounter")
	player.global_position = Vector3(1.2, 0.9, 0.8)
	await process_frame
	_expect(encounter.state == AncientTreeHeartMimic.State.PREPARING, "player movement starts the mimic's preparation")
	_expect(marker.visible, "the mimic marks the exact position it intends to copy")
	_expect(marker.global_position.distance_to(Vector3(1.2, 0.055, 0.8)) < 0.01, "the target marker is grounded at the observed destination")
	player.global_position = Vector3(0.3, 0.9, 2.1)
	await create_timer(0.25).timeout
	_expect(pad.global_position.distance_to(initial_pad_position) > 0.2, "the real collision platform visibly slides while the mimic is preparing")
	_expect(body.scale.x > 1.0, "the mimic's body visibly pulses during its preparation telegraph")
	await create_timer(0.85).timeout
	var left_arm := body.get_node("LeftArm") as Node3D
	var right_arm := body.get_node("RightArm") as Node3D
	_expect(absf(left_arm.rotation.x) > 0.1, "the mimic swings its left arm and attached hand while copying the observed movement")
	_expect(absf(right_arm.rotation.x) > 0.1, "the mimic swings its right arm and attached hand while copying the observed movement")
	await create_timer(0.95).timeout
	_expect(encounter.get_condition_mismatch_count() == 1, "the mimic records that its copied landing condition has moved")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY), "the witnessed stale copy is saved as a chapter milestone")
	_expect(counter_bridge_shape.disabled and not counter_bridge_visual.visible, "ordinary stale-copy observation alone does not unlock the counter-route")
	pad.global_position = initial_pad_position
	encounter._restore_mimic_progress()
	_expect(pad.global_position.distance_to(initial_pad_position + encounter.condition_shift_offset) < 0.01, "the moved root condition is reconstructed from the durable chapter milestone")
	player.global_position = pad.global_position + Vector3(0.0, 2.2, 0.0)
	var landing_ticks := 0
	while not player.is_on_floor() and landing_ticks < 90:
		player.velocity = Vector3(0.0, -4.0, 0.0)
		player.move_and_slide()
		await physics_frame
		landing_ticks += 1
	_expect(player.is_on_floor(), "the player can physically land on the shifted root pad")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING), "standing on the actual shifted collision surface resolves the mimic encounter")
	_expect(heart_core.visible, "the true root heart appears only after the real landing condition is confirmed")
	_expect(encounter.can_receive_expression(&"laugh"), "the root heart accepts a laugh only after the player physically lands on the real root")
	var root_heart_origin := player.global_position + Vector3.UP * 1.35
	var root_heart_direction := encounter.get_expression_point() - root_heart_origin
	var root_heart_resolution := target_resolver.resolve_request(&"root_heart_ray_test", &"laugh", root_heart_origin, root_heart_direction, 6.0, 35.0, player)
	_expect(root_heart_resolution.outcome == TargetResolveResult.Outcome.RESOLVED, "the revealed heart is selected through the real expression ray and line-of-sight resolver")
	_expect(encounter.receive_expression(&"root_heart_answer_test", &"laugh"), "a valid laugh answers the revealed root heart")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART), "answering the heart records a separate durable milestone")
	_expect(not root_exit_shape.disabled and root_exit_visual.visible, "answering the heart opens a visible route with real collision")
	var exit_tester := CharacterBody3D.new()
	var exit_capsule := CollisionShape3D.new()
	var exit_capsule_shape := CapsuleShape3D.new()
	exit_capsule_shape.radius = 0.3
	exit_capsule_shape.height = 1.5
	exit_capsule.shape = exit_capsule_shape
	exit_tester.add_child(exit_capsule)
	world.add_child(exit_tester)
	exit_tester.global_position = root_exit.global_position + Vector3.UP * 1.5
	await physics_frame
	var exit_landed := false
	var exit_landed_on_route := false
	for _tick in 90:
		exit_tester.velocity = Vector3(0.0, -4.0, 0.0)
		exit_tester.move_and_slide()
		if exit_tester.is_on_floor():
			exit_landed = true
			for collision_index in exit_tester.get_slide_collision_count():
				if exit_tester.get_slide_collision(collision_index).get_collider() == root_exit:
					exit_landed_on_route = true
					break
			break
		await physics_frame
	_expect(exit_landed and exit_landed_on_route, "the answered heart's exit route carries a real CharacterBody3D landing")
	_expect(not encounter.receive_expression(&"duplicate_root_heart_test", &"laugh"), "the root heart cannot be farmed for repeated activations")
	var saved_root_progress := level_flow.get_progress_snapshot()
	root_exit_shape.disabled = true
	root_exit_visual.visible = false
	level_flow.restore_from_snapshot(saved_root_progress)
	_expect(not root_exit_shape.disabled and root_exit_visual.visible, "a saved answered heart reconstructs the visible physical exit route after restore")
	_expect(body.global_position.distance_to(player.global_position) > 0.4, "the mimic finishes at the stale position instead of following the player")

	# The first encounter has its own live CharacterBody3D and moving platforms.
	# Remove that entire physics world before creating the independent counterplay
	# run, otherwise its player capsule can become an unintended floor collider.
	world.queue_free()
	await process_frame
	await physics_frame
	_expect(not is_instance_valid(world), "the first encounter physics world is removed before the isolated counter-route run")

	# A separate run proves the learned counterplay opens a real collision route
	# and that the route is reconstructed from the durable interruption milestone.
	var counter_world := Node3D.new()
	root.add_child(counter_world)
	var counter_player := Node3D.new()
	counter_player.name = "Player"
	counter_world.add_child(counter_player)
	var counter_flow := LevelFlow.new()
	counter_flow.name = "LevelFlow"
	counter_world.add_child(counter_flow)
	var counter_expression := ExpressionSystem.new()
	counter_expression.name = "ExpressionSystem"
	counter_world.add_child(counter_expression)
	var counter_encounter := packed.instantiate() as AncientTreeHeartMimic
	counter_encounter.player_path = NodePath("../Player")
	counter_encounter.level_flow_path = NodePath("../LevelFlow")
	counter_encounter.expression_system_path = NodePath("../ExpressionSystem")
	counter_world.add_child(counter_encounter)
	await process_frame
	counter_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	counter_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
	counter_player.global_position = Vector3(1.2, 0.0, 0.8)
	await process_frame
	await create_timer(0.32).timeout
	var counter_route_body := counter_encounter.get_node("CounterRouteBridge") as AnimatableBody3D
	var counter_shape := counter_route_body.get_node("CollisionShape3D") as CollisionShape3D
	var counter_visual := counter_route_body.get_node("MeshInstance3D") as MeshInstance3D
	var counter_exit := counter_encounter.get_node("RootHeartExitPath") as Node3D
	var counter_exit_shape := counter_exit.get_node("CollisionShape3D") as CollisionShape3D
	var counter_exit_visual := counter_exit.get_node("MeshInstance3D") as MeshInstance3D
	counter_expression.pulse_released.emit(&"route_unlock_test", &"laugh", 1, "player")
	await process_frame
	await physics_frame
	# The root pad is still completing its authored slide tween. Wait for the
	# endpoint to settle before measuring the bridge span or testing traversal.
	await create_timer(counter_encounter.condition_shift_duration + 0.1).timeout
	await physics_frame
	_expect(counter_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY), "learned laughter records the successful interruption separately from ordinary observation")
	_expect(not counter_shape.disabled and counter_visual.visible, "the learned interruption opens both the bridge model and its real collision shape")
	_expect(not counter_exit_shape.disabled and counter_exit_visual.visible,
		"the learned counter-route also activates its exit landing platform as an alternate solution")
	var counter_pad := counter_encounter.get_node("RootLandingPad") as Node3D
	var pad_box_shape := (counter_pad.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var pad_shape := pad_box_shape
	var exit_box_shape := (counter_exit.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var bridge_box_shape := counter_shape.shape as BoxShape3D
	var pad_top := counter_pad.global_transform * Vector3(0.0, pad_box_shape.size.y * 0.5, 0.0)
	var exit_top := counter_exit.global_transform * Vector3(0.0, exit_box_shape.size.y * 0.5, 0.0)
	var horizontal_direction := Vector3(exit_top.x - pad_top.x, 0.0, exit_top.z - pad_top.z).normalized()
	var pad_extent := (
		absf(horizontal_direction.dot(counter_pad.global_transform.basis.x.normalized())) * pad_box_shape.size.x * 0.5
		+ absf(horizontal_direction.dot(counter_pad.global_transform.basis.z.normalized())) * pad_box_shape.size.z * 0.5
	)
	var exit_extent := (
		absf(horizontal_direction.dot(counter_exit.global_transform.basis.x.normalized())) * exit_box_shape.size.x * 0.5
		+ absf(horizontal_direction.dot(counter_exit.global_transform.basis.z.normalized())) * exit_box_shape.size.z * 0.5
	)
	var bridge_start := pad_top + horizontal_direction * pad_extent
	var bridge_end := exit_top - horizontal_direction * exit_extent
	var expected_route_midpoint := bridge_start.lerp(bridge_end, 0.5) - counter_route_body.global_transform.basis.y.normalized() * bridge_box_shape.size.y * 0.5
	_expect(counter_route_body.global_position.distance_to(expected_route_midpoint) < 0.01,
		"the counter-route bridge begins and ends at the exposed walking edges of both endpoint platforms")
	_expect(absf(bridge_box_shape.size.z - (bridge_start.distance_to(bridge_end) + 0.24)) < 0.01,
		"the counter-route bridge spans the actual edge-to-edge gap with a small safe overlap")
	var route_axis := (counter_exit.global_position - counter_pad.global_position).normalized()
	var bridge_axis := counter_route_body.global_transform.basis.z.normalized()
	_expect(absf(route_axis.dot(bridge_axis)) > 0.98,
		"the counter-route bridge rotates to follow the actual direction between both physical endpoints")
	var route_tester := CharacterBody3D.new()
	var route_capsule := CollisionShape3D.new()
	var route_capsule_shape := CapsuleShape3D.new()
	route_capsule_shape.radius = 0.3
	route_capsule_shape.height = 1.5
	route_capsule.shape = route_capsule_shape
	route_tester.add_child(route_capsule)
	counter_world.add_child(route_tester)
	var counter_route_target := counter_pad.global_position.lerp(counter_exit.global_position, 0.6)
	route_tester.global_position = counter_route_target + Vector3.UP * 1.5
	await physics_frame
	var route_landed := false
	var route_landed_on_bridge := false
	for _tick in 90:
		route_tester.velocity = Vector3(0.0, -4.0, 0.0)
		route_tester.move_and_slide()
		if route_tester.is_on_floor():
			route_landed = true
			for collision_index in route_tester.get_slide_collision_count():
				if route_tester.get_slide_collision(collision_index).get_collider() == counter_route_body:
					route_landed_on_bridge = true
					break
			break
		await physics_frame
	var landing_contacts: Array[String] = []
	for collision_index in route_tester.get_slide_collision_count():
		var contact := route_tester.get_slide_collision(collision_index)
		var collider := contact.get_collider()
		landing_contacts.append("%s normal=%s" % [collider.name if collider is Node else str(collider), contact.get_normal()])
	print("COUNTER_ROUTE_LANDING_DIAGNOSTIC grounded=", route_tester.is_on_floor(),
		" landed=", route_landed, " on_bridge=", route_landed_on_bridge,
		" tester_position=", route_tester.global_position, " bridge_position=", counter_route_body.global_position,
		" bridge_basis=", counter_route_body.global_transform.basis,
		" contacts=", landing_contacts)
	_expect(route_landed and route_landed_on_bridge, "the unlocked sloped bridge carries a real CharacterBody3D landing in the clear span between both endpoint platforms")
	# The vertical-drop probe has served its purpose. Remove it before the
	# continuous traversal test so its capsule cannot physically block the route.
	route_tester.queue_free()
	await physics_frame

	# Walk the whole counter-route with the game's real CharacterMotor. This
	# catches platform overlap and gaps that a vertical drop at bridge center
	# cannot reveal.
	var route_walker := CharacterBody3D.new()
	var walker_capsule := CollisionShape3D.new()
	var walker_shape := CapsuleShape3D.new()
	walker_shape.radius = 0.3
	walker_shape.height = 1.5
	walker_capsule.shape = walker_shape
	route_walker.add_child(walker_capsule)
	var route_motor := CharacterMotor.new()
	route_motor.body_path = NodePath("..")
	route_motor.move_speed = 3.5
	route_motor.gravity = 20.0
	route_walker.add_child(route_motor)
	counter_world.add_child(route_walker)
	# Spawn just above the pad surface. A high drop can overlap another test
	# body's capsule and create a false floor contact before reaching the pad.
	route_walker.global_position = counter_pad.global_position + Vector3.UP * (
		pad_shape.size.y * 0.5 + walker_shape.height * 0.5 + 0.15
	)
	# Do not begin horizontal motion until the real Motor snapshot confirms the
	# pad itself is the support collider.
	var walker_started_on_pad := false
	for _settle_tick in 120:
		await physics_frame
		var settle_snapshot := route_motor.get_snapshot()
		if settle_snapshot.grounded and settle_snapshot.floor_collider_id == counter_pad.get_instance_id():
			walker_started_on_pad = true
			break
	var initial_walker_snapshot := route_motor.get_snapshot()
	var collision_inventory: Array[String] = []
	for collider in root.find_children("*", "CollisionObject3D", true, false):
		collision_inventory.append("%s id=%s position=%s" % [
			collider.get_path(), collider.get_instance_id(), collider.global_position
		])
	print("COUNTER_ROUTE_WALKER_START_DIAGNOSTIC grounded=", initial_walker_snapshot.grounded,
		" floor_id=", initial_walker_snapshot.floor_collider_id,
		" velocity=", initial_walker_snapshot.velocity_snapshot,
		" walker_position=", route_walker.global_position,
		" pad_position=", counter_pad.global_position,
		" pad_top=", counter_pad.global_position.y + pad_shape.size.y * 0.5,
		" walker_id=", route_walker.get_instance_id(),
		" pad_id=", counter_pad.get_instance_id(),
		" expected_spawn_y=", counter_pad.global_position.y + pad_shape.size.y * 0.5 + walker_shape.height * 0.5 + 0.15,
		" collision_inventory=", collision_inventory,
		" bridge_position=", counter_route_body.global_position,
		" exit_position=", counter_exit.global_position)
	var walked_bridge := false
	var walked_exit := false
	var route_direction := (counter_exit.global_position - counter_pad.global_position)
	route_direction.y = 0.0
	if walker_started_on_pad:
		route_motor.set_move_direction(route_direction.normalized())
		for _tick in 180:
			await physics_frame
			var walker_snapshot := route_motor.get_snapshot()
			if _tick % 12 == 0:
				print("COUNTER_ROUTE_WALKER_TRACE tick=", _tick, " position=", route_walker.global_position,
					" grounded=", walker_snapshot.grounded, " floor_id=", walker_snapshot.floor_collider_id,
					" velocity=", walker_snapshot.velocity_snapshot)
			if walker_snapshot.grounded and walker_snapshot.floor_collider_id == counter_route_body.get_instance_id():
				walked_bridge = true
			if walker_snapshot.grounded and walker_snapshot.floor_collider_id == counter_exit.get_instance_id():
				walked_exit = true
				break
	route_motor.stop_horizontal_motion()
	var final_walker_snapshot := route_motor.get_snapshot()
	print("COUNTER_ROUTE_WALKER_END_DIAGNOSTIC grounded=", final_walker_snapshot.grounded,
		" floor_id=", final_walker_snapshot.floor_collider_id,
		" velocity=", final_walker_snapshot.velocity_snapshot,
		" walker_position=", route_walker.global_position,
		" pad_id=", counter_pad.get_instance_id(),
		" bridge_id=", counter_route_body.get_instance_id(),
		" exit_id=", counter_exit.get_instance_id())
	_expect(walker_started_on_pad, "the real CharacterMotor begins the counter-route on the shifted root landing pad")
	_expect(walked_bridge, "the real CharacterMotor walks onto the exposed counter-route bridge collider")
	_expect(walked_exit, "the real CharacterMotor continuously walks from the root pad across the bridge onto the exit platform")
	route_walker.queue_free()
	await process_frame
	var saved_counter_progress := counter_flow.get_progress_snapshot()
	counter_shape.disabled = true
	counter_visual.visible = false
	counter_route_body.global_position += Vector3(3.0, 0.0, 2.0)
	counter_flow.restore_from_snapshot(saved_counter_progress)
	await physics_frame
	_expect(not counter_shape.disabled and counter_visual.visible, "restoring progress reconstructs the physical counter-route without replaying the interruption")
	_expect(not counter_exit_shape.disabled and counter_exit_visual.visible,
		"restoring the interruption also reconstructs the usable exit landing platform")
	var restored_pad_top := counter_pad.global_transform * Vector3(0.0, pad_box_shape.size.y * 0.5, 0.0)
	var restored_exit_top := counter_exit.global_transform * Vector3(0.0, exit_box_shape.size.y * 0.5, 0.0)
	var restored_direction := Vector3(restored_exit_top.x - restored_pad_top.x, 0.0, restored_exit_top.z - restored_pad_top.z).normalized()
	var restored_pad_extent := (
		absf(restored_direction.dot(counter_pad.global_transform.basis.x.normalized())) * pad_box_shape.size.x * 0.5
		+ absf(restored_direction.dot(counter_pad.global_transform.basis.z.normalized())) * pad_box_shape.size.z * 0.5
	)
	var restored_exit_extent := (
		absf(restored_direction.dot(counter_exit.global_transform.basis.x.normalized())) * exit_box_shape.size.x * 0.5
		+ absf(restored_direction.dot(counter_exit.global_transform.basis.z.normalized())) * exit_box_shape.size.z * 0.5
	)
	var restored_bridge_start := restored_pad_top + restored_direction * restored_pad_extent
	var restored_bridge_end := restored_exit_top - restored_direction * restored_exit_extent
	var restored_bridge_target := restored_bridge_start.lerp(restored_bridge_end, 0.5) - counter_route_body.global_transform.basis.y.normalized() * bridge_box_shape.size.y * 0.5
	_expect(counter_route_body.global_position.distance_to(restored_bridge_target) < 0.01,
		"restoring progress realigns the route's exposed walking edges to the persisted shifted root and exit positions")
	var restored_bridge_box := counter_shape.shape as BoxShape3D
	print("COUNTER_ROUTE_RESTORED_DECK_DIAGNOSTIC width=", restored_bridge_box.size.x,
		" length=", restored_bridge_box.size.z, " collision_shape=", counter_shape.shape)
	_expect(restored_bridge_box.size.x >= 1.4,
		"the restored bridge keeps enough lateral clearance for the player's full capsule")
	counter_world.queue_free()
	await process_frame

	var main_scene := (load("res://scenes/first_encounter_graybox.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	await process_frame
	var integrated := main_scene.get_node_or_null("World/Encounters/AncientTreeHeartMimicEncounter")
	_expect(integrated != null, "the mimic encounter is part of the first chapter main scene")
	if integrated != null:
		_expect(integrated.position.is_equal_approx(Vector3(-9.0, 0.0, -7.0)), "the encounter occupies the reserved north-west open-ground footprint")
	var scare_camp := main_scene.get_node("World/Encounters/ScareCamp") as Node3D
	_expect(scare_camp.position.is_equal_approx(Vector3(-11.0, 0.0, 6.0)), "the existing scare camp keeps its authored position after the new encounter is inserted")
	_finish()

func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)

func _finish() -> void:
	print("Ancient tree heart encounter scene tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
