extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/village_to_ancient_tree_path_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "the village-to-ancient-tree trail scene loads")
	if not is_instance_valid(packed):
		_finish()
		return
	var route := packed.instantiate() as Node3D
	root.add_child(route)
	await process_frame
	var ribbon := route.get_node_or_null("TrailRibbon") as Node3D
	_expect(is_instance_valid(ribbon), "the transition has a continuous visual trail")
	if is_instance_valid(ribbon):
		_expect(ribbon.get_child_count() == 4, "four broad ground-level segments form the short transition")
		for index in range(4):
			var segment := ribbon.get_node_or_null("Segment%02d" % (index + 1)) as MeshInstance3D
			_expect(is_instance_valid(segment) and segment.mesh is BoxMesh,
				"segment %02d uses simple graybox geometry" % (index + 1))
			if is_instance_valid(segment):
				var mesh := segment.mesh as BoxMesh
				_expect(mesh.size.x >= 1.5 and mesh.size.z >= 1.3,
					"segment %02d is broad enough to read as a walking trail rather than a narrow jump target" % (index + 1))
				_expect(segment.position.y < 0.02 and segment.get_child_count() == 0,
					"segment %02d is ground-level and visual-only" % (index + 1))
				_expect((index == 0 and absf(segment.position.z + 6.72) < 0.05) or (index > 0 and absf(segment.position.z + 6.15) < 0.4),
					"segment %02d follows the open corridor between the village edge and grove" % (index + 1))
	route.queue_free()
	await process_frame

	var fixture_scene := load("res://tests/fixtures/village_to_ancient_tree_path_fixture.tscn") as PackedScene
	_expect(is_instance_valid(fixture_scene), "the isolated village-to-ancient-tree fixture loads")
	if not is_instance_valid(fixture_scene):
		_finish()
		return
	if is_instance_valid(fixture_scene):
		var chapter := fixture_scene.instantiate() as Node3D
		var save_repository := chapter.get_node("SaveRepository") as SaveRepository
		save_repository.save_file_path = "user://village_to_ancient_tree_path_validation.json"
		save_repository.delete_snapshot()
		root.add_child(chapter)
		await process_frame
		await physics_frame
		var integrated := chapter.get_node_or_null("World/VillageToAncientTreePath") as Node3D
		var grove := chapter.get_node_or_null("World/Encounters/AncientTreeHeartMimicEncounter") as Node3D
		_expect(is_instance_valid(integrated), "the production trail scene is mounted in the isolated fixture")
		_expect(is_instance_valid(grove), "the production ancient grove scene is mounted in the isolated fixture")
		var resolved_path := integrated.get("player_path") as NodePath
		var resolved_player := integrated.get_node_or_null(resolved_path) as CharacterBody3D
		_expect(is_instance_valid(resolved_player), "the village root player_path resolves to a valid Player")
		_expect(resolved_player == chapter.get_node("Player"), "the resolved Player is the fixture-root Player")
		var resolved_expression_path := integrated.get("expression_system_path") as NodePath
		var resolved_expression_system := integrated.get_node_or_null(resolved_expression_path) as ExpressionSystem
		_expect(is_instance_valid(resolved_expression_system), "the village root expression_system_path resolves to a valid ExpressionSystem")
		_expect(resolved_expression_system == chapter.get_node("ExpressionSystem"), "the resolved ExpressionSystem is the fixture-root ExpressionSystem")
		var player_motor: CharacterMotor
		if is_instance_valid(integrated) and is_instance_valid(grove):
			var level_flow := chapter.get_node("LevelFlow") as LevelFlow
			var branch := integrated.get_node("RootOverlookBranch") as Node3D
			var first_step := branch.get_node("RootStep01") as StaticBody3D
			var first_step_shape := first_step.get_node("CollisionShape3D") as CollisionShape3D
			var first_step_visual := first_step.get_node("MeshInstance3D") as MeshInstance3D
			_expect(first_step_shape.disabled and not first_step_visual.visible,
				"the optional root overlook is physically and visually sealed before the heart is answered")
			_expect(integrated.get_script() != null, "the post-heart branch controller is attached to the trail")
			var root_exit := grove.get_node("RootHeartExitPath") as StaticBody3D
			var root_exit_shape := root_exit.get_node("CollisionShape3D") as CollisionShape3D
			level_flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
			await physics_frame
			_expect(not root_exit_shape.disabled,
				"ANSWERED_ROOT_HEART alone opens the grove exit through the OR rule")
			_expect(first_step_shape.disabled and not first_step_visual.visible,
				"ANSWERED_ROOT_HEART alone does not reveal the overlook before the learned interruption")
			level_flow.restore_from_snapshot(ProgressSnapshot.new())
			save_repository.delete_snapshot()
			await process_frame
			await physics_frame
			level_flow.confirm_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
			await physics_frame
			_expect(not root_exit_shape.disabled,
				"INTERRUPTED_MIMIC_COPY alone also opens the grove exit through the OR rule")
			_expect(first_step_shape.disabled and not first_step_visual.visible,
				"INTERRUPTED_MIMIC_COPY alone does not reveal the overlook before the learned interruption")
			level_flow.restore_from_snapshot(ProgressSnapshot.new())
			save_repository.delete_snapshot()
			await process_frame
			await physics_frame
			level_flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
			await physics_frame
			level_flow.confirm_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
			await physics_frame
			_expect(not first_step_shape.disabled and first_step_visual.visible,
				"answering the heart after learning to interrupt the stale copy reveals the first real root step")
			var lookout := branch.get_node("RootLookout") as StaticBody3D
			var lookout_shape := lookout.get_node("CollisionShape3D") as CollisionShape3D
			var lookout_visual := lookout.get_node("MeshInstance3D") as MeshInstance3D
			_expect(not lookout_shape.disabled and lookout_visual.visible,
				"the final overlook platform unlocks with the same confirmed milestone")
			var return_landing := branch.get_node("RootReturnLanding") as StaticBody3D
			var return_shape := return_landing.get_node("CollisionShape3D") as CollisionShape3D
			var return_visual := return_landing.get_node("MeshInstance3D") as MeshInstance3D
			_expect(return_shape.disabled and not return_visual.visible,
				"the lower return route remains sealed until the player physically discovers the root echo seed")
			var return_step_one := branch.get_node("RootReturnStep01") as StaticBody3D
			var return_step_two := branch.get_node("RootReturnStep02") as StaticBody3D
			_expect((return_step_one.get_node("CollisionShape3D") as CollisionShape3D).disabled,
				"the first return step stays physically sealed before the seed is collected")
			var echo_seed := integrated.get_node("RootOverlookEchoSeed") as RootOverlookEchoSeed
			var echo_seed_area := echo_seed.get_node("PickupArea") as Area3D
			var echo_seed_visual := echo_seed.get_node("SeedVisual") as MeshInstance3D
			_expect(not echo_seed.is_revealed() and not echo_seed_visual.is_visible_in_tree(),
				"the optional root echo seed stays hidden before the player discovers its response")
			var player := chapter.get_node("Player") as CharacterBody3D
			player_motor = player.get_node("CharacterMotor") as CharacterMotor
			var expression_system := chapter.get_node("ExpressionSystem") as ExpressionSystem
			player_motor.set_physics_process(false)
			var player_capsule := player.get_node("CollisionShape3D") as CollisionShape3D
			_expect(player_capsule.shape is CapsuleShape3D and player_motor.get_script() != null,
				"the fixture uses the real Player capsule and CharacterMotor, not a static position proxy")
			var fixture_ground := chapter.get_node("World/Ground") as StaticBody3D
			var fixture_ground_shape := fixture_ground.get_node("CollisionShape3D") as CollisionShape3D
			_expect(fixture_ground_shape.shape is BoxShape3D
				and (fixture_ground_shape.shape as BoxShape3D).size.is_equal_approx(Vector3(30.0, 1.0, 30.0)),
				"the isolated fixture retains the authored chapter Ground collision dimensions")
			_expect(
				not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED),
				"the isolated chapter starts without a previously collected root echo seed"
			)
			# The player's capsule has a 0.35 radius. Its center can be outside the
			# 0.72-radius seed sphere while the capsule still overlaps the pickup area.
			# Exclude the player from Area3D detection only during the reveal observation.
			var player_collision_layer := player.collision_layer
			player.collision_layer = 0
			var lookout_landed := await _drop_until_lands(player, lookout)
			_expect(lookout_landed,
				"a real Player CharacterBody3D lands on the unlocked RootLookout using move_and_slide")
			var lookout_edge := lookout.global_position + Vector3(1.25, 0.75, 0.0)
			var reached_lookout_edge := await _walk_body_to(player, lookout_edge, 90)
			_expect(reached_lookout_edge,
				"the real Player can walk across the RootLookout before releasing the reveal laugh")
			player.collision_layer = 0
			player.force_update_transform()
			await physics_frame
			expression_system.pulse_released.emit(&"test:overlook-laugh", &"laugh", 9001, "player")
			var pickup_activated := false
			for _frame in range(8):
				await process_frame
				await physics_frame
				if (
					echo_seed.is_revealed()
					and echo_seed_visual.is_visible_in_tree()
					and echo_seed_area.monitoring
					and echo_seed_area.monitorable
				):
					pickup_activated = true
					break
			_expect(echo_seed.is_revealed() and not echo_seed.is_collected(),
				"a laugh released from the high overlook reveals an uncollected root echo seed")
			_expect(pickup_activated,
				"the revealed root echo seed activates its visible pickup area within the frame budget")
			var overlapping_bodies := echo_seed_area.get_overlapping_bodies()
			var player_overlaps_pickup := overlapping_bodies.has(player)
			_expect(not player_overlaps_pickup,
				"the revealed pickup area has no overlapping player body; non-player overlaps are ignored")
			player.collision_layer = player_collision_layer
			player.force_update_transform()
			await physics_frame
			_expect(echo_seed.is_revealed() and not echo_seed.is_collected(),
				"restoring player collision away from the seed does not collect it")
			var seed_walk_start := player.global_position
			var walked_to_seed := await _walk_body_to(player, echo_seed.global_position, 120)
			await physics_frame
			_expect(walked_to_seed and _is_grounded_on(player, lookout)
				and echo_seed.is_collected() and not echo_seed_visual.is_visible_in_tree()
				and player.global_position.distance_to(seed_walk_start) > 0.5,
				"the Player walks with move_and_slide into the revealed seed pickup and confirms discovery")
			_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED),
				"the root echo seed discovery is stored as a confirmed milestone")
			await physics_frame
			_expect(not return_shape.disabled and return_visual.visible,
				"collecting the root echo seed reveals the alternate descent route")
			var echo_return := integrated.get_node("RootReturnEchoDiscovery") as RootReturnEchoShelf
			var echo_bridge := branch.get_node("RootReturnEchoBridge") as StaticBody3D
			var echo_shelf := branch.get_node("RootReturnEchoShelf") as StaticBody3D
			var bridge_shape := echo_bridge.get_node("CollisionShape3D") as CollisionShape3D
			var shelf_shape := echo_shelf.get_node("CollisionShape3D") as CollisionShape3D
			_expect(not echo_return.is_revealed() and bridge_shape.disabled and shelf_shape.disabled,
				"the optional return-side root shelf remains hidden after the main descent unlocks")
			player.global_position = lookout.global_position + Vector3(0.0, 0.75, 0.0)
			player.velocity = Vector3.ZERO
			await physics_frame
			expression_system.pulse_released.emit(&"test:wrong-place-return-laugh", &"laugh", 9002, "player")
			await process_frame
			_expect(not echo_return.is_revealed(),
				"a laugh from the overlook cannot activate a return-side shelf on another root")
			var anchor := branch.get_node("RootReturnStep01") as StaticBody3D
			# CharacterMotor owns the live move_and_slide call; pause that child while
			# this test manually drives the CharacterBody3D through real physics.
			player.global_position = anchor.global_position + Vector3.UP * 1.6
			player.velocity = Vector3.ZERO
			await physics_frame
			var grounded_on_anchor := false
			for _tick in 90:
				player.velocity = Vector3(0.0, -4.0, 0.0)
				player.move_and_slide()
				if player.is_on_floor():
					for collision_index in player.get_slide_collision_count():
						if player.get_slide_collision(collision_index).get_collider() == anchor:
							grounded_on_anchor = true
							break
				if grounded_on_anchor:
					break
				await physics_frame
			_expect(grounded_on_anchor, "the player must physically land on the first return root before using its echo")
			expression_system.pulse_released.emit(&"test:grounded-return-laugh", &"laugh", 9003, "player")
			await process_frame
			await physics_frame
			_expect(echo_return.is_revealed() and not bridge_shape.disabled and not shelf_shape.disabled,
				"a grounded laugh on the correct return root grows a real two-platform side path")
			var shelf_walk_start := player.global_position
			var walked_to_shelf := await _walk_body_to(
				player, echo_return.global_position + Vector3(-2.35, 0.38, -0.9), 180
			)
			await physics_frame
			_expect(walked_to_shelf and _is_grounded_on(player, echo_shelf) and echo_return.is_found()
				and player.global_position.distance_to(shelf_walk_start) > 1.0
				and level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_RETURN_ECHO),
				"the Player walks across the real bridge onto the side shelf and confirms its distinct persistent discovery")
			var echo_revision := level_flow.get_progress_snapshot().revision
			level_flow.restore_from_snapshot(level_flow.get_progress_snapshot())
			await process_frame
			await physics_frame
			_expect(echo_return.is_found() and echo_bridge.visible and echo_shelf.visible,
				"restoring progress preserves the discovered side route without replaying its reveal")
			_expect(level_flow.get_progress_snapshot().revision == echo_revision,
				"restoring the return discovery does not create a duplicate milestone or revision")
			_expect(
				not (return_step_one.get_node("CollisionShape3D") as CollisionShape3D).disabled
				and not (return_step_two.get_node("CollisionShape3D") as CollisionShape3D).disabled,
				"both return steps gain real collision only after the seed is collected"
			)
			level_flow.restore_from_snapshot(level_flow.get_progress_snapshot())
			await process_frame
			await physics_frame
			_expect(echo_seed.is_collected() and not echo_seed.is_revealed(),
				"restoring progress keeps the collected root echo seed from reappearing")
			player.global_position = Vector3(100.0, 100.0, 100.0)
			var return_tester := CharacterBody3D.new()
			var return_capsule := CollisionShape3D.new()
			var return_capsule_shape := CapsuleShape3D.new()
			return_capsule_shape.radius = 0.3
			return_capsule_shape.height = 1.5
			return_capsule.shape = return_capsule_shape
			return_tester.add_child(return_capsule)
			chapter.add_child(return_tester)
			return_tester.global_position = return_landing.global_position + Vector3.UP * 1.6
			await physics_frame
			var landed_on_return := false
			for _tick in 90:
				return_tester.velocity = Vector3(0.0, -4.0, 0.0)
				return_tester.move_and_slide()
				if return_tester.is_on_floor():
					for collision_index in return_tester.get_slide_collision_count():
						if return_tester.get_slide_collision(collision_index).get_collider() == return_landing:
							landed_on_return = true
							break
					if landed_on_return:
						break
				await physics_frame
			_expect(landed_on_return, "a real CharacterBody3D can land on the lower return platform")
			return_tester.queue_free()
			var branch_tester := CharacterBody3D.new()
			var branch_capsule := CollisionShape3D.new()
			var capsule_shape := CapsuleShape3D.new()
			capsule_shape.radius = 0.3
			capsule_shape.height = 1.5
			branch_capsule.shape = capsule_shape
			branch_tester.add_child(branch_capsule)
			chapter.add_child(branch_tester)
			branch_tester.global_position = first_step.global_position + Vector3.UP * 1.6
			await physics_frame
			var landed_on_root := false
			for _tick in 90:
				branch_tester.velocity = Vector3(0.0, -4.0, 0.0)
				branch_tester.move_and_slide()
				if branch_tester.is_on_floor():
					for collision_index in branch_tester.get_slide_collision_count():
						if branch_tester.get_slide_collision(collision_index).get_collider() == first_step:
							landed_on_root = true
							break
					if landed_on_root:
						break
				await physics_frame
			_expect(landed_on_root, "a real CharacterBody3D can land on the unlocked root step")
			branch_tester.queue_free()
			_expect(not root_exit_shape.disabled, "the combined milestone state keeps the grove outgoing step open")
			var first_segment := integrated.get_node("TrailRibbon/Segment01") as MeshInstance3D
			var trail_mesh := first_segment.mesh as BoxMesh
			var exit_shape := root_exit_shape.shape as BoxShape3D
			var exit_center := root_exit.global_position
			var trail_center := first_segment.global_position
			var overlap_x := (exit_shape.size.x + trail_mesh.size.x) * 0.5 - absf(exit_center.x - trail_center.x)
			var overlap_z := (exit_shape.size.z + trail_mesh.size.z) * 0.5 - absf(exit_center.z - trail_center.z)
			_expect(overlap_x > 0.0 and overlap_z > 0.0,
				"the first trail segment visibly meets the exit platform without a diagonal gap")
			var last_segment := integrated.get_node("TrailRibbon/Segment04") as MeshInstance3D
			var last_trail_mesh := last_segment.mesh as BoxMesh
			var first_root_step := branch.get_node("RootStep01") as StaticBody3D
			var root_step_shape := (first_root_step.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
			var trail_to_root_dx := absf(last_segment.global_position.x - first_root_step.global_position.x)
			var trail_to_root_dz := absf(last_segment.global_position.z - first_root_step.global_position.z)
			_expect(
				trail_to_root_dx < (last_trail_mesh.size.x + root_step_shape.size.x) * 0.5
				and trail_to_root_dz < (last_trail_mesh.size.z + root_step_shape.size.z) * 0.5,
				"the final trail segment reaches the first root step without a diagonal visual gap"
			)
			var route_tester := CharacterBody3D.new()
			var route_capsule := CollisionShape3D.new()
			var route_capsule_shape := CapsuleShape3D.new()
			route_capsule_shape.radius = 0.3
			route_capsule_shape.height = 1.5
			route_capsule.shape = route_capsule_shape
			route_tester.add_child(route_capsule)
			chapter.add_child(route_tester)
			route_tester.global_position = root_exit.global_position + Vector3.UP * 1.5
			await physics_frame
			var landed_on_exit := false
			for _tick in 90:
				route_tester.velocity = Vector3(0.0, -4.0, 0.0)
				route_tester.move_and_slide()
				if route_tester.is_on_floor():
					for collision_index in route_tester.get_slide_collision_count():
						if route_tester.get_slide_collision(collision_index).get_collider() == root_exit:
							landed_on_exit = true
							break
					if landed_on_exit:
						break
				await physics_frame
			_expect(landed_on_exit, "a real character lands on the opened exit before walking onto the trail")
			var reached_ground := false
			for _tick in 150:
				route_tester.velocity.x = 2.0
				route_tester.velocity.z = 0.0
				route_tester.velocity.y -= 9.8 * (1.0 / 60.0)
				route_tester.move_and_slide()
				if route_tester.is_on_floor():
					for collision_index in route_tester.get_slide_collision_count():
						if route_tester.get_slide_collision(collision_index).get_collider() == chapter.get_node("World/Ground"):
							reached_ground = true
							break
				if reached_ground:
					break
				await physics_frame
			_expect(reached_ground and route_tester.global_position.x > exit_center.x + 1.0, "the player can walk off the exit onto the continuous chapter ground beyond the first trail segment")
			route_tester.queue_free()
			player_motor.set_physics_process(true)
			_expect(player_motor.is_physics_processing(),
				"the real CharacterMotor is restored after the test-controlled move_and_slide segment")
		save_repository.delete_snapshot()
		chapter.queue_free()
		await process_frame
	_finish()



func _drop_until_lands(body: CharacterBody3D, target: StaticBody3D, max_ticks: int = 90) -> bool:
	body.global_position = target.global_position + Vector3.UP * 1.6
	body.velocity = Vector3.ZERO
	body.force_update_transform()
	await physics_frame
	for _tick in range(max_ticks):
		body.velocity = Vector3(0.0, -4.0, 0.0)
		body.move_and_slide()
		if body.is_on_floor():
			for collision_index in range(body.get_slide_collision_count()):
				if body.get_slide_collision(collision_index).get_collider() == target:
					return true
		await physics_frame
	return false


func _walk_body_to(body: CharacterBody3D, target: Vector3, max_ticks: int = 120) -> bool:
	for _tick in range(max_ticks):
		var offset := target - body.global_position
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		if horizontal.length() <= 0.22 and body.is_on_floor():
			body.velocity = Vector3.ZERO
			body.move_and_slide()
			await physics_frame
			return true
		var direction := horizontal.normalized()
		body.velocity.x = direction.x * 2.2
		body.velocity.z = direction.z * 2.2
		if body.is_on_floor():
			body.velocity.y = 0.0
		else:
			body.velocity.y -= 9.8 / 60.0
		body.move_and_slide()
		await physics_frame
	return false


func _is_grounded_on(body: CharacterBody3D, target: StaticBody3D) -> bool:
	if not body.is_on_floor():
		return false
	var ray_from := body.global_position + Vector3.DOWN * 0.4
	var ray_to := body.global_position + Vector3.DOWN * 1.0
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	query.exclude = [body.get_rid()]
	query.collision_mask = body.collision_mask
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == target

func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Village-to-ancient-tree path tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
