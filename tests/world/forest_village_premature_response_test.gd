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

	var world := Node3D.new()
	root.add_child(world)
	var player := CharacterBody3D.new()
	player.name = "Player"
	var player_shape := CollisionShape3D.new()
	var player_capsule := CapsuleShape3D.new()
	player_capsule.radius = 0.35
	player_capsule.height = 1.2
	player_shape.shape = player_capsule
	player.add_child(player_shape)
	var player_motor := CharacterMotor.new()
	player_motor.name = "CharacterMotor"
	player.add_child(player_motor)
	var camera_rig := Node3D.new()
	camera_rig.name = "CameraRig"
	var camera_controller := CameraController.new()
	camera_controller.name = "CameraController"
	camera_controller.follow_target_path = NodePath("../..")
	camera_rig.add_child(camera_controller)
	player.add_child(camera_rig)
	player.position = Vector3(-10.5, 0.6, 4.5)
	world.add_child(player)


	var level_flow := LevelFlow.new()
	level_flow.name = "LevelFlow"
	world.add_child(level_flow)
	var encounter := packed.instantiate() as ForestVillagePrematureResponse
	encounter.level_flow_path = NodePath("../LevelFlow")
	var village_ground_shape := encounter.get_node("Ground/CollisionShape3D").shape as BoxShape3D
	var village_ground_mesh := (encounter.get_node("Ground/MeshInstance3D") as MeshInstance3D).mesh as BoxMesh
	var edge_root := encounter.get_node_or_null("VillageNaturalEdge") as Node3D
	_expect(is_instance_valid(edge_root), "village has a distinct natural perimeter landmark group")
	if is_instance_valid(edge_root):
		for rock_index in range(1, 13):
			var rock_name := "BoundaryRock%02d" % rock_index
			var rock := edge_root.get_node_or_null(rock_name) as MeshInstance3D
			_expect(is_instance_valid(rock) and rock.mesh != null,
				"village natural perimeter includes visible low-poly marker " + rock_name)
			if is_instance_valid(rock):
				var outside_ground: bool = absf(rock.position.x) > 9.0 or absf(rock.position.z) > 6.0
				_expect(outside_ground, rock_name + " sits beyond the walkable ground edge")
				_expect(rock.get_child_count() == 0,
					rock_name + " is visual-only and adds no collision or gameplay node")
	var exit_rock_left := edge_root.get_node_or_null("BoundaryRock11") as MeshInstance3D if is_instance_valid(edge_root) else null
	var exit_rock_right := edge_root.get_node_or_null("BoundaryRock12") as MeshInstance3D if is_instance_valid(edge_root) else null
	_expect(is_instance_valid(exit_rock_left) and is_instance_valid(exit_rock_right),
		"east perimeter uses separated markers to leave the village exit corridor open")
	_expect(is_instance_valid(village_ground_shape) and is_instance_valid(village_ground_mesh),
		"village ground has both physical bounds and visible ground geometry")
	if is_instance_valid(village_ground_shape) and is_instance_valid(village_ground_mesh):
		_expect(village_ground_mesh.size.is_equal_approx(village_ground_shape.size),
			"village visual ground exactly matches its walkable collision footprint")
		_expect(village_ground_mesh.size.is_equal_approx(Vector3(18.0, 0.5, 12.0)),
			"village floor visibly spans the full authored 18 by 12 meter settlement area")
	encounter.player_path = NodePath("../Player")
	world.add_child(encounter)
	var receiver := encounter.get_node("ResidentReceiver") as Node3D
	var sorting_worker := encounter.get_node("ResidentWorker") as Node3D
	var axiao_observer := encounter.get_node("AxiaoObserver") as Node3D
	var catch_point := encounter.get_node("CatchPoint") as Node3D
	var receiver_to_catch: Vector3 = catch_point.global_position - receiver.global_position
	receiver_to_catch.y = 0.0
	receiver_to_catch = receiver_to_catch.normalized()
	var receiver_forward := -receiver.global_basis.z.normalized()
	_expect(
		receiver_forward.dot(receiver_to_catch) > 0.9,
		"the receiving resident visibly faces the real seed catch point"
	)
	var sorting_table := encounter.get_node("SortingTable") as Node3D
	var sorting_worker_to_table: Vector3 = (sorting_table.global_position - sorting_worker.global_position).normalized()
	var sorting_worker_forward: Vector3 = -sorting_worker.global_basis.z.normalized()
	_expect(
		sorting_worker_forward.dot(sorting_worker_to_table) > 0.9,
		"the second resident faces the shared sorting work area"
	)
	var slope := encounter.get_node("Slope") as Node3D
	_expect(axiao_observer.global_position.distance_to(slope.global_position) > 2.0,
		"A-Xiao stands clear of the sloped seed ramp instead of intersecting its board")
	_expect(is_instance_valid(encounter.get_node_or_null("AxiaoObserver/LeftArm/Hand"))
		and is_instance_valid(encounter.get_node_or_null("AxiaoObserver/RightArm/Hand")),
		"A-Xiao has two visible hand meshes in the graybox model")
	_expect(is_instance_valid(encounter.get_node_or_null("ResidentReceiver/VisualRoot/LeftArm/Hand"))
		and is_instance_valid(encounter.get_node_or_null("ResidentReceiver/VisualRoot/RightArm/Hand"))
		and is_instance_valid(encounter.get_node_or_null("ResidentWorker/VisualRoot/LeftArm/Hand"))
		and is_instance_valid(encounter.get_node_or_null("ResidentWorker/VisualRoot/RightArm/Hand")),
		"both residents have separate visible hand meshes, not just arm capsules")
	for hand_path in [
		"ResidentReceiver/VisualRoot/LeftArm/Hand", "ResidentReceiver/VisualRoot/RightArm/Hand",
		"ResidentWorker/VisualRoot/LeftArm/Hand", "ResidentWorker/VisualRoot/RightArm/Hand",
		"AxiaoObserver/LeftArm/Hand", "AxiaoObserver/RightArm/Hand"
	]:
		var hand_node := encounter.get_node(hand_path) as MeshInstance3D
		var finger_meshes := hand_node.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
		_expect(finger_meshes.size() == 5, hand_path + " renders four fingers and an opposing thumb")
		for finger in finger_meshes:
			var finger_capsule := (finger as MeshInstance3D).mesh as CapsuleMesh
			_expect(finger_capsule != null and finger_capsule.radius <= 0.031,
				hand_path + " keeps finger capsules narrow enough to read as separate digits")
	_expect(axiao_observer.position.is_equal_approx(Vector3(-1.7, 0.0, -1.9)),
		"A-Xiao stands beside the receiving resident in the open player-facing area")
	var axiao_to_receiver := (receiver.global_position - axiao_observer.global_position).normalized()
	var axiao_forward := -axiao_observer.global_basis.z.normalized()
	_expect(
		axiao_forward.dot(axiao_to_receiver) > 0.9,
		"A-Xiao's initial gaze is directed toward the premature response"
	)
	_expect(
		is_instance_valid(encounter.get_node_or_null("SeedRouteRails/LeftRail"))
		and is_instance_valid(encounter.get_node_or_null("SeedRouteRails/RightRail")),
		"seed path has paired low-profile visual rails that make its physical route legible"
	)
	_expect(
		is_instance_valid(encounter.get_node_or_null("CatchPointVisual"))
		and is_instance_valid(encounter.get_node_or_null("SortingTable/WovenTop")),
		"sorting table and catch location have a distinct visual focal point"
	)
	_expect(
		is_instance_valid(encounter.get_node_or_null("VillageExit/LeftPost"))
		and is_instance_valid(encounter.get_node_or_null("VillageExit/RightPost"))
		and is_instance_valid(encounter.get_node_or_null("VillageExit/TopBeam"))
		and is_instance_valid(encounter.get_node_or_null("VillageExit/Marker")),
		"the stepping-stone route ends at a clear primitive exit arch")
	_expect(
		is_instance_valid(encounter.get_node_or_null("VillagePathStone01"))
		and is_instance_valid(encounter.get_node_or_null("VillagePathStone02"))
		and is_instance_valid(encounter.get_node_or_null("VillagePathStone03"))
		and is_instance_valid(encounter.get_node_or_null("VillagePathStone04")),
		"four spaced stepping stones lead the eye from the sorting table toward the bell tree"
	)
	await _frames(5)

	var pod := encounter.get_node("SeedPod") as RigidBody3D
	var resident := encounter.get_node("ResidentReceiver") as PrematureResponseResident
	var worker := encounter.get_node("ResidentWorker") as PrematureResponseResident
	var coordinator := encounter as ForestVillagePrematureResponse
	pod.freeze = true
	var pod_start := pod.global_transform
	var axiao_start_position := axiao_observer.position

	await _frames(30)
	var receiver_left_hand := resident.get_node("VisualRoot/LeftArm/Hand") as MeshInstance3D
	var receiver_right_hand := resident.get_node("VisualRoot/RightArm/Hand") as MeshInstance3D
	var worker_left_hand := worker.get_node("VisualRoot/LeftArm/Hand") as MeshInstance3D
	var worker_right_hand := worker.get_node("VisualRoot/RightArm/Hand") as MeshInstance3D
	var receiver_left_finger := receiver_left_hand.get_node("Finger01") as MeshInstance3D
	var worker_left_finger := worker_left_hand.get_node("Finger01") as MeshInstance3D
	var receiver_left_finger_start := receiver_left_finger.global_position
	var worker_left_finger_start := worker_left_finger.global_position
	var receiver_left_hand_start := receiver_left_hand.global_position
	var receiver_right_hand_start := receiver_right_hand.global_position
	var worker_left_hand_start := worker_left_hand.global_position
	var worker_right_hand_start := worker_right_hand.global_position
	_expect(
		resident.state == PrematureResponseResident.State.WORKING
		and worker.state == PrematureResponseResident.State.WORKING,
		"residents do not spend their premature response before the player approaches"
	)
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"encounter remains dormant while the player is outside its approach radius")
	# Simulate loading a saved player position already inside the approach radius:
	# the villagers must remain still until the player leaves and deliberately returns.
	coordinator._approach_armed = false
	player.global_position = resident.global_position + Vector3(0, 0, 5.0)
	coordinator._last_player_position = player.global_position
	await _frames(8)
	_expect(
		not coordinator._response_started
		and resident.state == PrematureResponseResident.State.WORKING
		and worker.state == PrematureResponseResident.State.WORKING,
		"loading inside the village radius does not autoplay the three-character reach gesture"
	)
	player.global_position = resident.global_position + Vector3(0, 0, 9.0)
	coordinator._last_player_position = player.global_position
	await _frames(3)
	_expect(coordinator._approach_armed,
		"walking outside the approach radius arms the village response")
	player.global_position = resident.global_position + Vector3(0, 0, 5.0)
	coordinator._last_player_position = player.global_position
	await _frames(105)
	_expect(axiao_observer.position.distance_to(axiao_start_position) > 0.1,
		"A-Xiao visibly takes a short whole-body step while imitating")
	_expect((encounter.get_node("AxiaoObserver/LeftArm") as Node3D).rotation.x < -0.35
		and (encounter.get_node("AxiaoObserver/RightArm") as Node3D).rotation.x < -0.35,
		"A-Xiao visibly raises both arms during the resident reach")
	_expect(
		receiver_left_hand.global_position.distance_to(receiver_left_hand_start) > 0.15
		and receiver_right_hand.global_position.distance_to(receiver_right_hand_start) > 0.15,
		"the receiving resident's actual hand meshes travel forward with the reaching arm pose"
	)
	_expect(receiver_left_finger.global_position.distance_to(receiver_left_finger_start) > 0.15,
		"the receiving resident's individual finger geometry follows the moving arm rather than remaining detached")
	await _frames(105)

	_expect(resident.state == PrematureResponseResident.State.OBSERVING,
		"resident completes fixed premature reach and empty-handed inspection")
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.RESPONSE_PLAYED,
		"an empty-handed response alone does not claim the player changed the real event")
	_expect(abs(axiao_observer.rotation.z) < 0.05,
		"A-Xiao returns upright after the resident empty-handed inspection")
	_expect(abs((encounter.get_node("AxiaoObserver/LeftArm") as Node3D).rotation.x) < 0.1
		and abs((encounter.get_node("AxiaoObserver/RightArm") as Node3D).rotation.x) < 0.1,
		"A-Xiao lowers both visible arms after the resident empty-handed inspection")
	_expect(pod.global_transform.is_equal_approx(pod_start),
		"resident response never moves or captures the physical seed pod")
	_expect(worker.state != resident.state,
		"second resident keeps an independent response beat")
	_expect(
		worker_left_hand.global_position.distance_to(worker_left_hand_start) > 0.15
		and worker_right_hand.global_position.distance_to(worker_right_hand_start) > 0.15,
		"the second resident's actual hand meshes also move through its delayed response"
	)
	_expect(worker_left_finger.global_position.distance_to(worker_left_finger_start) > 0.15,
		"the second resident's individual fingers also follow the delayed arm response")

	var worker_yaw_before_mismatch := worker.rotation.y
	var worker_position_before_mismatch := worker.global_position
	var worker_right_hand_before_mismatch := worker_right_hand.global_position
	var receiver_yaw_before_colleague := resident.rotation.y
	var receiver_right_hand_before_colleague := receiver_right_hand.global_position
	pod.global_position += Vector3(0.0, 0.0, 2.5)
	coordinator._push_controller.pod_pushed.emit(pod, Vector3.RIGHT)
	await _frames(2)

	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.MISMATCH_CONFIRMED,
		"mismatch is confirmed only after player-caused pod movement leaves the catch area")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION),
		"the player's route change and both residents' mutual correction become a durable chapter fact")
	_expect(worker.has_noticed_actual_pod(),
		"the second resident notices the seed at its real diverted position instead of continuing the old scripted beat")
	_expect(absf(wrapf(worker.rotation.y - worker_yaw_before_mismatch, -PI, PI)) > 0.15,
		"the second resident visibly turns toward the pod's actual location")
	_expect(absf(wrapf(resident.rotation.y - receiver_yaw_before_colleague, -PI, PI)) > 0.15,
		"the original receiver turns toward the colleague who found the diverted pod")
	await _frames(45)
	var worker_inspection_displacement := worker.global_position.distance_to(worker_position_before_mismatch)
	_expect(worker_inspection_displacement > 0.3 and worker_inspection_displacement <= 1.3,
		"the second resident takes a short inspection step toward the real diverted pod without chasing it across the village")
	_expect(worker_right_hand.global_position.distance_to(worker_right_hand_before_mismatch) > 0.12,
		"the second resident raises one hand while checking the pod's actual position")
	await _frames(24)
	_expect(receiver_right_hand.global_position.distance_to(receiver_right_hand_before_colleague) > 0.1,
		"the original receiver answers with a distinct one-handed 'there it is' gesture instead of repeating the failed reach")
	_expect(pod.global_position.distance_to(worker.global_position) > 1.0,
		"the resident's inspection keeps clear of the physical seed pod")
	coordinator._restore_persistent_village_memory()
	_expect(resident.state == PrematureResponseResident.State.OBSERVING
		and worker.state == PrematureResponseResident.State.OBSERVING,
		"once the correction is remembered, both residents revisit the village in their learned observing state")
	_expect(worker.has_noticed_actual_pod() and not worker._noticed_colleague
		and resident._noticed_colleague and not resident.has_noticed_actual_pod(),
		"the revisited workers divide attention between the real seed and each other instead of repeating the stale reach")
	_expect(not worker._inspection_active,
		"restoring learned behavior does not make residents walk or shove the seed on scene load")

	coordinator.reset_seed_pod()
	_expect(worker.global_position.is_equal_approx(worker_position_before_mismatch),
		"reset restores the second resident to the exact original work position")
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"seed recovery returns the encounter to a repeatable state")
	_expect(pod.linear_velocity.is_zero_approx() and pod.angular_velocity.is_zero_approx(),
		"seed recovery clears stale linear and angular velocity")
	_expect(resident.state == PrematureResponseResident.State.WORKING,
		"resident response resets without stacking animation state")
	_expect(worker.state == PrematureResponseResident.State.WORKING,
		"second resident also resets its independent response clock")
	_expect(abs((worker.get_node("VisualRoot/LeftArm") as Node3D).rotation.x) < 0.1
		and abs((worker.get_node("VisualRoot/RightArm") as Node3D).rotation.x) < 0.1,
		"second resident's hands return to neutral after reset")
	# A player checkpoint respawn must reset the encounter independently of seed-pod recovery.
	coordinator._response_started = true
	coordinator.phase = ForestVillagePrematureResponse.Phase.RESPONSE_PLAYED
	coordinator._approach_armed = false
	coordinator._recover_after_player_respawn()
	_expect(not coordinator._response_started and coordinator._approach_armed,
		"player respawn resets the resident beat and rearms a fresh approach")
	player.global_position = resident.global_position + Vector3(0, 0, 5.0)
	coordinator._last_player_position = player.global_position
	await _frames(165)
	_expect(coordinator._response_started,
		"the resident response can play again when the respawned player approaches")
	_expect((resident.get_node("VisualRoot/LeftArm") as Node3D).rotation.x < -0.35
		and (worker.get_node("VisualRoot/LeftArm") as Node3D).rotation.x < -0.35,
		"both residents visibly raise their hands again after player respawn")
	# Once the canopy pause lesson is learned, the same village no longer
	# runs its stale timed reach. A real player push plus a sustained physical
	# stop is required before the residents inspect the actual landing.
	level_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	coordinator.reset_seed_pod()
	coordinator._begin_responses()
	pod.freeze = true
	pod.global_position = catch_point.global_position + Vector3(0.0, 0.0, 2.0)
	coordinator._on_seed_pod_pushed(pod, Vector3.RIGHT)
	coordinator._update_pause_aware_response(0.3)
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"canopy-aware villagers do not react before the pod has stayed still long enough")
	coordinator._update_pause_aware_response(0.3)
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.MISMATCH_CONFIRMED,
		"canopy-aware villagers wait for the real pod pause before inspecting its landing")
	_expect(worker.has_noticed_actual_pod() and resident._noticed_colleague,
		"the pause-aware response divides attention between the real pod and the colleague who checked it")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION),
		"the pause-aware response records the same durable shared-correction fact")
	coordinator.reset_seed_pod()
	pod.freeze = true
	coordinator.continue_to_bell_tree()
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.COMPLETE,
		"player can leave the encounter without completing a second observation")
	_expect(camera_controller.get_composition_target() == null,
		"leaving the village clears the temporary camera composition target")

	encounter.queue_free()
	world.queue_free()
	await process_frame

	var main_packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(main_packed), "chapter main scene loads with the village encounter integrated")
	if is_instance_valid(main_packed):
		var main_scene := main_packed.instantiate() as Node3D
		var repository := main_scene.get_node("SaveRepository") as SaveRepository
		repository.save_file_path = "user://forest_village_integration_validation.json"
		repository.delete_snapshot()
		root.add_child(main_scene)
		await _frames(3)
		var main_player := main_scene.get_node("Player") as CharacterBody3D
		var main_axiao := main_scene.get_node("AXiao") as AXiaoCompanion
		var main_axiao_left_hand := main_scene.get_node("AXiao/VisualRoot/AxiaoModel/LeftArm/Hand") as MeshInstance3D
		var main_axiao_right_hand := main_scene.get_node("AXiao/VisualRoot/AxiaoModel/RightArm/Hand") as MeshInstance3D
		_expect(is_instance_valid(main_axiao_left_hand) and is_instance_valid(main_axiao_right_hand)
			and main_axiao_left_hand.mesh != null and main_axiao_right_hand.mesh != null
			and main_axiao_left_hand.visible and main_axiao_right_hand.visible,
			"the actual chapter companion model has two rendered hand meshes, not only the encounter observer")
		if is_instance_valid(main_axiao_left_hand) and is_instance_valid(main_axiao_right_hand):
			var main_left_fingers := main_axiao_left_hand.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
			var main_right_fingers := main_axiao_right_hand.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)
			_expect(main_left_fingers.size() == 5 and main_right_fingers.size() == 5,
				"the actual chapter A-Xiao model renders five distinct hand digits on both sides")
		else:
			_expect(false, "the actual chapter A-Xiao model exposes both hand digit groups before inspecting fingers")
		main_axiao._on_player_expression(&"test_laugh_hand_gesture", &"laugh", 1, "player")
		await _frames(8)
		var main_left_arm := main_scene.get_node("AXiao/VisualRoot/AxiaoModel/LeftArm") as Node3D
		var main_right_arm := main_scene.get_node("AXiao/VisualRoot/AxiaoModel/RightArm") as Node3D
		_expect(main_left_arm.rotation.z < -0.12 and main_right_arm.rotation.z > 0.12,
			"the actual chapter companion visibly opens both arms during a laugh reaction")
		var integrated_encounter := main_scene.get_node("World/Encounters/ForestVillagePrematureResponse") as ForestVillagePrematureResponse
		var main_camera := main_player.get_node("CameraRig/CameraController") as CameraController
		var village_entry := integrated_encounter.to_global(Vector3(-6.0, 0.0, 5.0))
		var approach_direction := village_entry - main_player.global_position
		approach_direction.y = 0.0
		_expect(
			main_camera.get_flat_forward().dot(approach_direction.normalized()) > 0.9,
			"village entrance is aligned with the player's default forward camera direction"
		)
		var pod_direction := (integrated_encounter.get_node("SeedPod") as Node3D).global_position - main_player.global_position
		pod_direction.y = 0.0
		_expect(
			main_camera.get_flat_forward().dot(pod_direction.normalized()) > 0.7,
			"the seed-pod slope begins inside the forward-facing approach sector"
		)
		_expect(is_instance_valid(integrated_encounter), "chapter world contains the forest village encounter")
		_expect(
			is_instance_valid(main_player.get_node_or_null("SeedPodPushController")),
			"integrated encounter attaches the bounded seed-pod push controller to the authoritative player"
		)
		_expect(
			integrated_encounter._player == main_player,
			"integrated encounter resolves the shared chapter player rather than creating a second player"
		)
		repository.delete_snapshot()
		main_scene.queue_free()
		await process_frame

	print("Forest village premature response tests: %d passed, %d failed" % [_passed, _failed])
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
