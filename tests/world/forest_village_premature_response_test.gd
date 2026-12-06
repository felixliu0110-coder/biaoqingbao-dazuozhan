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

	var encounter := packed.instantiate() as ForestVillagePrematureResponse
	encounter.player_path = NodePath("../Player")
	encounter.camera_controller_path = NodePath("../Player/CameraRig/CameraController")
	world.add_child(encounter)
	_expect(encounter._camera_controller == camera_controller,
		"test encounter resolves the player camera controller from its sibling player node")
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
	var axiao_arm_left := encounter.get_node("AxiaoObserver/LeftArm/Mesh") as MeshInstance3D
	var axiao_arm_right := encounter.get_node("AxiaoObserver/RightArm/Mesh") as MeshInstance3D
	_expect(is_instance_valid(axiao_arm_left) and is_instance_valid(axiao_arm_right),
		"A-Xiao has two visible primitive arm meshes for the copied reach gesture")
	_expect(is_instance_valid(encounter.get_node_or_null("AxiaoObserver/LeftArm/Hand"))
		and is_instance_valid(encounter.get_node_or_null("AxiaoObserver/RightArm/Hand")),
		"A-Xiao has visible primitive hand shapes at both arm ends")
	var axiao_right_hand := encounter.get_node("AxiaoObserver/RightArm/Hand") as MeshInstance3D
	_expect(axiao_right_hand.material_override != null,
		"A-Xiao hands use a distinct visible material rather than blending into the forearms")
	var left_hand := encounter.get_node("AxiaoObserver/LeftArm/Hand") as MeshInstance3D
	var right_hand := encounter.get_node("AxiaoObserver/RightArm/Hand") as MeshInstance3D
	_expect(
		left_hand.position.y < -0.75 and right_hand.position.y < -0.75
		and left_hand.scale.x > 1.0 and right_hand.scale.x > 1.0,
		"A-Xiao's hands visibly protrude beyond enlarged forearms instead of disappearing into the arm mesh")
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
	var axiao_left_arm := encounter.get_node("AxiaoObserver/LeftArm") as Node3D
	var axiao_start_position := axiao_observer.position

	await _frames(30)
	_expect(
		resident.state == PrematureResponseResident.State.WORKING
		and worker.state == PrematureResponseResident.State.WORKING,
		"residents do not spend their premature response before the player approaches"
	)
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"encounter remains dormant while the player is outside its approach radius")
	_expect(camera_controller.get_composition_target() == null,
		"camera remains player-centered before the player approaches the village")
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
	# Deliberately start the camera away from the encounter. The previous test
	# began almost perfectly aligned with the target, so before/after both read 1.0
	# and the test never proved that composition assist can actually turn.
	camera_controller._yaw = wrapf(
		camera_controller._yaw + deg_to_rad(35.0),
		-PI,
		PI
	)
	camera_controller._apply_camera_rotation()
	var composition_direction_before: Vector3 = (
		encounter.get_node("CameraCompositionTarget").global_position
		- camera_controller.global_position
	)
	composition_direction_before.y = 0.0
	composition_direction_before = composition_direction_before.normalized()
	var camera_forward_before := camera_controller.get_flat_forward()
	var alignment_before := camera_forward_before.dot(composition_direction_before)
	await _frames(105)
	_expect(
		camera_controller.get_composition_target() == encounter.get_node("CameraCompositionTarget"),
		"camera receives the village composition anchor only inside its approach radius"
	)
	_expect(
		is_equal_approx(camera_controller.get_composition_weight(), 0.32),
		"village framing uses a restrained positional bias rather than a hard camera lock"
	)
	var composition_direction_after: Vector3 = (
		encounter.get_node("CameraCompositionTarget").global_position
		- camera_controller.global_position
	)
	composition_direction_after.y = 0.0
	composition_direction_after = composition_direction_after.normalized()
	var alignment_after := camera_controller.get_flat_forward().dot(composition_direction_after)
	_expect(
		alignment_after > alignment_before + 0.08,
		"camera assist actively turns toward the village composition from a deliberately offset heading (before=%.3f after=%.3f)" % [alignment_before, alignment_after]
	)
	_expect(axiao_left_arm.rotation.x > 0.2,
		"A-Xiao reaches toward the resident while imitating the premature gesture")
	_expect(axiao_observer.position.distance_to(axiao_start_position) > 0.35,
		"A-Xiao visibly steps toward the resident instead of only rotating detached arms")
	await _frames(105)

	_expect(resident.state == PrematureResponseResident.State.OBSERVING,
		"resident completes fixed premature reach and empty-handed inspection")
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.RESPONSE_PLAYED,
		"an empty-handed response alone does not claim the player changed the real event")
	_expect(axiao_left_arm.rotation.x < 0.2,
		"A-Xiao lowers the copied gesture after the resident's empty-handed inspection")
	_expect(pod.global_transform.is_equal_approx(pod_start),
		"resident response never moves or captures the physical seed pod")
	_expect(worker.state != resident.state,
		"second resident keeps an independent response beat")

	coordinator._push_controller.pod_pushed.emit(pod, Vector3.RIGHT)
	await _frames(2)
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.MISMATCH_CONFIRMED,
		"mismatch is confirmed only after player-caused pod movement leaves the catch area")

	coordinator.reset_seed_pod()
	_expect(coordinator.phase == ForestVillagePrematureResponse.Phase.WAITING,
		"seed recovery returns the encounter to a repeatable state")
	_expect(pod.linear_velocity.is_zero_approx() and pod.angular_velocity.is_zero_approx(),
		"seed recovery clears stale linear and angular velocity")
	_expect(resident.state == PrematureResponseResident.State.WORKING,
		"resident response resets without stacking animation state")
	_expect(worker.state == PrematureResponseResident.State.WORKING,
		"second resident also resets its independent response clock")
	# A player checkpoint respawn must reset the encounter independently of seed-pod recovery.
	coordinator._response_started = true
	coordinator.phase = ForestVillagePrematureResponse.Phase.RESPONSE_PLAYED
	coordinator._approach_armed = false
	coordinator._recover_after_player_respawn()
	_expect(not coordinator._response_started and coordinator._approach_armed,
		"player respawn resets the resident beat and rearms a fresh approach")
	player.global_position = resident.global_position + Vector3(0, 0, 5.0)
	coordinator._last_player_position = player.global_position
	await _frames(3)
	_expect(coordinator._response_started,
		"the resident response can play again when the respawned player approaches")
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
		var framing_target := integrated_encounter.get_node("CameraCompositionTarget") as Node3D
		var framing_origin := main_player.global_position.lerp(framing_target.global_position, 0.22)
		var framing_points: Array[Node3D] = [
			integrated_encounter.get_node("SeedPod") as Node3D,
			integrated_encounter.get_node("ResidentReceiver") as Node3D,
			integrated_encounter.get_node("ResidentWorker") as Node3D,
			integrated_encounter.get_node("AxiaoObserver") as Node3D
		]
		for framing_point in framing_points:
			var to_point: Vector3 = framing_point.global_position - framing_origin
			to_point.y = 0.0
			var horizontal_angle := rad_to_deg(acos(clampf(
				main_camera.get_flat_forward().dot(to_point.normalized()), -1.0, 1.0
			)))
			print("VILLAGE_FRAME: %s angle=%.2f pos=%s" % [framing_point.name, horizontal_angle, framing_point.global_position])
			_expect(
				horizontal_angle <= 35.0,
				"seed and three characters stay within a compact default-view framing sector"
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
		_expect(
			integrated_encounter._camera_controller == main_player.get_node("CameraRig/CameraController"),
			"integrated village encounter resolves the authoritative player camera controller"
		)
		_expect(
			is_instance_valid(integrated_encounter.get_node_or_null("CameraCompositionTarget")),
			"integrated village encounter has a dedicated, non-physical composition anchor"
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
