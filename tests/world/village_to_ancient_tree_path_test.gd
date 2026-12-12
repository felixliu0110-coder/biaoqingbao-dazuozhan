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

	var main_scene := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_scene), "the first chapter main scene loads")
	if is_instance_valid(main_scene):
		var chapter := main_scene.instantiate() as Node3D
		var save_repository := chapter.get_node("SaveRepository") as SaveRepository
		save_repository.save_file_path = "user://village_to_ancient_tree_path_validation.json"
		save_repository.delete_snapshot()
		root.add_child(chapter)
		await process_frame
		var integrated := chapter.get_node_or_null("World/VillageToAncientTreePath") as Node3D
		var grove := chapter.get_node_or_null("World/Encounters/AncientTreeHeartMimicEncounter") as Node3D
		_expect(is_instance_valid(integrated), "the trail is integrated into the playable chapter")
		_expect(is_instance_valid(grove), "the destination ancient grove remains in the chapter")
		if is_instance_valid(integrated) and is_instance_valid(grove):
			_expect(integrated.global_position.is_zero_approx(), "the trail uses shared chapter-ground coordinates")
			_expect(grove.position.is_equal_approx(Vector3(-9.0, 0.0, -7.0)), "the trail leads toward the authored ancient grove footprint")
			var level_flow := chapter.get_node("LevelFlow") as LevelFlow
			var branch := integrated.get_node("RootOverlookBranch") as Node3D
			var first_step := branch.get_node("RootStep01") as StaticBody3D
			var first_step_shape := first_step.get_node("CollisionShape3D") as CollisionShape3D
			var first_step_visual := first_step.get_node("MeshInstance3D") as MeshInstance3D
			_expect(first_step_shape.disabled and not first_step_visual.visible,
				"the optional root overlook is physically and visually sealed before the heart is answered")
			_expect(integrated.get_script() != null, "the post-heart branch controller is attached to the trail")
			level_flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
			await physics_frame
			_expect(first_step_shape.disabled and not first_step_visual.visible,
				"answering the heart alone does not reveal the overlook before the learned interruption")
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
			var expression_system := chapter.get_node("ExpressionSystem") as ExpressionSystem
			player.set_physics_process(false)
			_expect(
				not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED),
				"the isolated chapter starts without a previously collected root echo seed"
			)
			# The player's capsule has a 0.35 radius. Its center can be outside the
			# 0.72-radius seed sphere while the capsule still overlaps the pickup area.
			# Exclude the player from Area3D detection only during the reveal observation.
			var player_collision_layer := player.collision_layer
			player.collision_layer = 0
			player.global_position = lookout.global_position + Vector3(0.0, 1.1, 0.0)
			player.force_update_transform()
			await physics_frame
			expression_system.pulse_released.emit(&"test:overlook-laugh", &"laugh", 9001)
			player.global_position = lookout.global_position + Vector3(20.0, 0.0, 20.0)
			player.force_update_transform()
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
			player.global_position = echo_seed.global_position
			await physics_frame
			await physics_frame
			_expect(echo_seed.is_collected() and not echo_seed_visual.is_visible_in_tree(),
				"walking into the revealed seed pickup confirms the discovery")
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
			player.global_position = lookout.global_position + Vector3.UP
			await physics_frame
			expression_system.pulse_released.emit(&"test:wrong-place-return-laugh", &"laugh", 9002)
			await process_frame
			_expect(not echo_return.is_revealed(),
				"a laugh from the overlook cannot activate a return-side shelf on another root")
			var anchor := branch.get_node("RootReturnStep01") as StaticBody3D
			# CharacterMotor owns the live move_and_slide call; pause that child while
			# this test manually drives the CharacterBody3D through real physics.
			var player_motor := player.get_node("CharacterMotor") as CharacterMotor
			player_motor.set_physics_process(false)
			player.global_position = anchor.global_position + Vector3.UP * 1.1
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
			expression_system.pulse_released.emit(&"test:grounded-return-laugh", &"laugh", 9003)
			player_motor.set_physics_process(true)
			await process_frame
			await physics_frame
			_expect(echo_return.is_revealed() and not bridge_shape.disabled and not shelf_shape.disabled,
				"a grounded laugh on the correct return root grows a real two-platform side path")
			player.global_position = echo_return.global_position + Vector3(-2.35, 0.38, -0.9)
			player.velocity = Vector3.ZERO
			await physics_frame
			await physics_frame
			_expect(echo_return.is_found() and level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_RETURN_ECHO),
				"walking onto the revealed side shelf confirms a distinct persistent return discovery")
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
			player.set_physics_process(true)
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
			var root_exit := grove.get_node("RootHeartExitPath") as StaticBody3D
			var root_exit_shape := root_exit.get_node("CollisionShape3D") as CollisionShape3D
			_expect(not root_exit_shape.disabled, "answering the heart physically opens the grove's outgoing step")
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
		save_repository.delete_snapshot()
		chapter.queue_free()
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
	print("Village-to-ancient-tree path tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
