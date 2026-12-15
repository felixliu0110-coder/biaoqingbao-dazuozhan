extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world_results: Array[Dictionary] = []
var _save_failures: Array[StringName] = []
var _save_success_revisions: Array[int] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(915, 412)
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter graybox scene resource loads")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://first_encounter_scene_validation.json"
	save_repository.delete_snapshot()
	save_repository.save_failed.connect(func(reason: StringName): _save_failures.append(reason))
	save_repository.save_succeeded.connect(func(revision: int): _save_success_revisions.append(revision))
	root.add_child(scene)
	for _index in range(3):
		await physics_frame

	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var camera := scene.get_node("Player/CameraRig/CameraController") as CameraController
	var controls := scene.get_node("HUD/TouchControls") as TouchControls
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var support_body := scene.get_node("World/ResonanceSeed/SupportBody") as StaticBody3D
	var bounce_surface := scene.get_node("World/BounceSurface") as BounceSurface
	var resolver := scene.get_node("TargetResolver") as TargetResolver
	var expression := scene.get_node("ExpressionSystem") as ExpressionSystem
	var world_interaction := scene.get_node("WorldInteraction") as WorldInteraction
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	var checkpoint := scene.get_node("Checkpoint") as Checkpoint
	var completion_zone := scene.get_node("World/CompletionZone") as CompletionZone
	var seed_landing_zone := scene.get_node("World/SeedLandingZone") as SeedLandingZone
	var mushroom_cap := scene.get_node("World/MushroomCap") as PhysicsBody3D
	var high_platform := scene.get_node("World/HighPlatform") as PhysicsBody3D
	var completion_label := scene.get_node("HUD/Instructions") as Label
	var instruction_label := scene.get_node("HUD/Instructions") as SafeAreaHudLabel
	var discovery_toast := scene.get_node("HUD/DiscoveryToast") as Label
	_expect(is_instance_valid(instruction_label), "first encounter instructions use the Android safe-area-aware HUD label")
	_expect(is_instance_valid(instruction_label) and instruction_label.safe_margin >= 16.0, "first encounter status text keeps a readable inset from display cutouts")
	_expect(is_instance_valid(discovery_toast)
		and discovery_toast.anchor_left >= 0.15
		and discovery_toast.anchor_right <= 0.85
		and discovery_toast.anchor_top >= 0.05
		and discovery_toast.anchor_bottom <= 0.22,
		"discovery feedback stays within the central upper HUD region away from edge cutouts and touch controls")
	var a_xiao := scene.get_node("AXiao") as AXiaoCompanion
	var elastic_plant := scene.get_node("World/ElasticPlant") as ElasticPlant
	var interaction_system := scene.get_node("InteractionSystem") as InteractionSystem
	_expect(
		level_flow.milestone_confirmed.is_connected(a_xiao._on_level_flow_milestone_confirmed),
		"A-Xiao subscribes to LevelFlow confirmed milestones"
	)
	var state_before_non_high_milestone := a_xiao.current_state
	level_flow.milestone_confirmed.emit(
		LevelFlow.MILESTONE_MET_A_XIAO,
		level_flow.get_progress_snapshot()
	)
	_expect(
		a_xiao.current_state == state_before_non_high_milestone,
		"MET_A_XIAO conversation records do not drive the companion FSM"
	)
	var echo_forest := scene.get_node_or_null("World/Encounters/EchoForest") as EchoForestEncounter
	var main_ground := scene.get_node("World/Ground") as StaticBody3D
	var village_ground := scene.get_node("World/Encounters/ForestVillagePrematureResponse/Ground") as StaticBody3D
	var echo_ground := scene.get_node("World/Encounters/EchoForest/GroundMarker") as StaticBody3D
	var camp_ground := scene.get_node("World/Encounters/ScareCamp/Ground") as StaticBody3D
	_expect(_ground_surfaces_overlap(main_ground, village_ground),
		"the spawn field and village have overlapping coplanar physical ground")
	_expect(_ground_surfaces_overlap(main_ground, echo_ground),
		"the spawn field and echo forest have overlapping coplanar physical ground")
	_expect(_ground_surfaces_overlap(village_ground, echo_ground),
		"the village exit and echo forest entrance overlap with no walkable floor gap")
	_expect(_ground_surfaces_overlap(main_ground, camp_ground),
		"the scare camp ground remains physically connected to the main field")
	var scare_camp := scene.get_node_or_null("World/Encounters/ScareCamp") as ScareCampEncounter
	_expect(is_instance_valid(scare_camp), "chapter main scene integrates the scare camp encounter")
	var scare_camp_approach := scene.get_node_or_null("World/ScareCampApproach") as Node3D
	_expect(is_instance_valid(scare_camp_approach), "chapter main scene integrates a separate scare camp approach route")
	var scare_camp_path_positions: Array[Vector3] = []
	var previous_scare_camp_path_position := player.global_position
	for stone_name in [&"Stone01", &"Stone02", &"Stone03", &"Stone04"]:
		var path_stone := scare_camp_approach.get_node_or_null(NodePath(String(stone_name))) as StaticBody3D
		_expect(is_instance_valid(path_stone), "scare camp approach %s exists as a physical body" % String(stone_name))
		if is_instance_valid(path_stone):
			var path_collision := path_stone.get_node_or_null("CollisionShape3D") as CollisionShape3D
			var path_mesh := path_stone.get_node_or_null("MeshInstance3D") as MeshInstance3D
			_expect(is_instance_valid(path_collision) and is_instance_valid(path_mesh),
				"scare camp approach %s has matching collision and visible geometry" % String(stone_name))
			if is_instance_valid(path_collision) and path_collision.shape is BoxShape3D and is_instance_valid(path_mesh) and path_mesh.mesh is BoxMesh:
				_expect((path_collision.shape as BoxShape3D).size.y <= 0.08
					and (path_mesh.mesh as BoxMesh).size.y <= 0.08
					and is_equal_approx(path_stone.position.y, 0.04),
					"scare camp approach %s stays flush with the main field" % String(stone_name))
			_expect(previous_scare_camp_path_position.distance_to(path_stone.global_position) <= 2.6,
				"scare camp approach %s continues the walkable route" % String(stone_name))
			previous_scare_camp_path_position = path_stone.global_position
			scare_camp_path_positions.append(path_stone.global_position)
	if scare_camp_path_positions.size() == 4:
		var camp_entrance_stone := scare_camp.get_node("EntranceStone03") as MeshInstance3D
		_expect(scare_camp_path_positions[0].distance_to(player.global_position) < 3.0,
			"the complete scare camp route starts beside the player spawn")
		_expect(scare_camp_path_positions[3].distance_to(camp_entrance_stone.global_position) <= 1.5,
			"the complete scare camp route reaches the camp entrance")
	_expect(is_instance_valid(echo_forest), "chapter main scene integrates the echo forest experiment")
	_expect(echo_forest.player_path == NodePath("../../../Player")
		and echo_forest.expression_system_path == NodePath("../../../ExpressionSystem"),
		"echo forest binds to the shared chapter player and expression runtime")

	var root_overlook := scene.get_node_or_null("World/Chapter01RootOverlook") as Chapter01RootOverlook
	_expect(is_instance_valid(root_overlook), "chapter main scene integrates the post-heart root overlook")
	if is_instance_valid(root_overlook):
		_expect(root_overlook.level_flow_path == NodePath("../../LevelFlow")
			and root_overlook.player_path == NodePath("../../Player")
			and root_overlook.expression_system_path == NodePath("../../ExpressionSystem"),
			"root overlook binds to the shared chapter progression, player, and expression runtime")
		var canopy_bridge := root_overlook.get_node_or_null("Branch/CanopyEchoLookout") as StaticBody3D
		var canopy_bridge_collision: CollisionShape3D = null
		if is_instance_valid(canopy_bridge):
			canopy_bridge_collision = canopy_bridge.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_expect(is_instance_valid(canopy_bridge_collision) and canopy_bridge_collision.disabled,
			"the integrated canopy bridge exists in the real chapter scene but stays locked before its experiences")

	_expect(is_instance_valid(player) and is_instance_valid(motor), "graybox contains the authoritative player motor")
	var player_model := player.get_node_or_null("VisualRoot/AxiaoModel") as Node3D
	var player_motion := player.get_node_or_null("VisualRoot/MotionVisual") as AXiaoPlayerMotionVisual
	_expect(is_instance_valid(player_model), "the actual first-encounter player renders the shared A-Xiao character model")
	var player_visual_root := player.get_node("VisualRoot") as Node3D
	_expect(player_visual_root.position.is_equal_approx(Vector3(0.0, -0.6, 0.0)),
		"the playable A-Xiao visual origin is grounded against the centered player collision capsule")
	_expect(is_instance_valid(player_motion), "the actual first-encounter player has the motor-driven A-Xiao motion presentation")
	var player_collision := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_expect(is_instance_valid(player_collision) and player_collision.shape is CapsuleShape3D,
		"the playable A-Xiao visual swap preserves the authoritative player collision capsule")
	_expect(is_instance_valid(player_motion)
		and player_motion.motor_path == NodePath("../../CharacterMotor")
		and player_motion.model_path == NodePath("../AxiaoModel"),
		"the A-Xiao presentation reads the player motor and animates only its own model")
	if is_instance_valid(player_model):
		var player_left_hand := player_model.get_node_or_null("LeftArm/Hand") as MeshInstance3D
		var player_right_hand := player_model.get_node_or_null("RightArm/Hand") as MeshInstance3D
		_expect(is_instance_valid(player_left_hand) and is_instance_valid(player_right_hand),
			"the playable A-Xiao model keeps two separately rendered hands")
		if is_instance_valid(player_left_hand) and is_instance_valid(player_right_hand):
			var player_body_mesh := (player_model.get_node("Body") as MeshInstance3D).mesh as CapsuleMesh
			var player_left_arm := player_model.get_node("LeftArm") as Node3D
			var player_right_arm := player_model.get_node("RightArm") as Node3D
			var left_hand_local := player_model.to_local(player_left_hand.global_position)
			var right_hand_local := player_model.to_local(player_right_hand.global_position)
			_expect(absf(left_hand_local.x) >= player_body_mesh.radius + 0.06
				and absf(right_hand_local.x) >= player_body_mesh.radius + 0.06,
				"both playable hands sit beyond the torso side silhouette for the initial rear camera view")
			_expect(is_equal_approx(player_left_arm.position.x, -player_right_arm.position.x)
				and absf(player_left_arm.position.x) <= player_body_mesh.radius + 0.13
				and absf(player_right_arm.position.x) <= player_body_mesh.radius + 0.13,
				"widened hand anchors remain mirrored and their arms still overlap the torso")
		var player_left_palm := player_left_hand.mesh as SphereMesh if is_instance_valid(player_left_hand) else null
		var player_right_palm := player_right_hand.mesh as SphereMesh if is_instance_valid(player_right_hand) else null
		_expect(is_instance_valid(player_left_palm) and is_instance_valid(player_right_palm)
			and player_left_palm.radius >= 0.23 and player_right_palm.radius >= 0.23
			and player_left_palm.height >= 0.46 and player_right_palm.height >= 0.46,
			"the actual playable A-Xiao palms have enough volume to remain visible at third-person distance")
		var player_finger_count := 0
		var player_exposed_digit_count := 0
		for hand_path in [NodePath("LeftArm/Hand"), NodePath("RightArm/Hand")]:
			var hand_root := player_model.get_node_or_null(hand_path) as MeshInstance3D
			if is_instance_valid(hand_root):
				var palm_mesh := hand_root.mesh as SphereMesh
				for finger_name in [&"Finger01", &"Finger02", &"Finger03", &"Finger04", &"Thumb"]:
					var finger := hand_root.get_node_or_null(NodePath(String(finger_name))) as MeshInstance3D
					if is_instance_valid(finger) and finger.mesh is CapsuleMesh:
						var finger_mesh := finger.mesh as CapsuleMesh
						if finger_mesh.radius >= 0.03 and finger_mesh.height >= 0.15:
							player_finger_count += 1
							if is_instance_valid(palm_mesh) and finger.position.length() + finger_mesh.radius > palm_mesh.radius + 0.005:
								player_exposed_digit_count += 1
		_expect(player_finger_count == 10,
			"the actual playable A-Xiao has five clearly sized digits on each hand")
		_expect(player_exposed_digit_count == 10,
			"all ten playable A-Xiao digits extend beyond the palm silhouette instead of being buried inside it")
		if is_instance_valid(player_left_hand) and is_instance_valid(player_right_hand):
			var left_thumb := player_left_hand.get_node_or_null("Thumb") as MeshInstance3D
			var right_thumb := player_right_hand.get_node_or_null("Thumb") as MeshInstance3D
			_expect(is_instance_valid(left_thumb) and is_instance_valid(right_thumb)
				and is_equal_approx(left_thumb.position.x, -right_thumb.position.x)
				and is_equal_approx(left_thumb.rotation.z, -right_thumb.rotation.z),
				"the playable A-Xiao thumbs are mirrored rather than duplicated with the same handedness")
	_expect(not is_instance_valid(player.get_node_or_null("VisualRoot/MeshInstance3D")),
		"the old capsule placeholder is no longer visible on the playable character")
	# The companion below remains a separate story actor; only Player owns this motion rig.
	_expect(is_instance_valid(camera), "graybox contains the independent third-person camera")
	_expect(camera.follow_target_path == NodePath("../.."), "third-person camera follows the playable player root")
	_expect(camera.global_position.distance_to(player.global_position + camera.follow_offset) < 0.2, "third-person camera starts near the player framing position without a world-origin glide")
	var camera_spring := scene.get_node("Player/CameraRig/CameraController/SpringArm3D") as SpringArm3D
	var encounter_camera := scene.get_node("Player/CameraRig/CameraController/SpringArm3D/Camera3D") as Camera3D
	_expect(is_instance_valid(camera_spring) and is_equal_approx(camera_spring.spring_length, 4.2), "third-person camera keeps its authored 4.2-metre follow distance")
	_expect(is_instance_valid(encounter_camera) and encounter_camera.current, "the first encounter activates its own third-person camera")

	# Keep the initial camera framing assertions above the asynchronous plant
	# observation probe: the two checks have different scheduling requirements.
	var plant_initial_position := elastic_plant.global_position
	elastic_plant.reset_encounter()
	a_xiao.reset_companion_fsm()
	elastic_plant.global_position = a_xiao.global_position + Vector3(8.0, 0.0, 0.0)
	for _index in range(2):
		await physics_frame
	var unobserved_snapshot := elastic_plant.get_attempt_snapshot()
	_expect(
		not unobserved_snapshot.observed
		and unobserved_snapshot.attempt_count == 0
		and a_xiao.current_state == AXiaoCompanion.CompanionState.Observing,
		"plant outside observation range remains unobserved and does not trigger an attempt"
	)

	# Restore the plant to its authored location, then wait for the actual
	# event/state precondition instead of assuming a fixed number of frames.
	elastic_plant.global_position = plant_initial_position
	var plant_chain_completed := false
	for _frame_index in range(12):
		var current_plant_snapshot := elastic_plant.get_attempt_snapshot()
		if (
			current_plant_snapshot.observed
			and a_xiao.previous_state == AXiaoCompanion.CompanionState.TryingToHelp
			and a_xiao.current_state == AXiaoCompanion.CompanionState.Curious
		):
			plant_chain_completed = true
			break
		await physics_frame
	var plant_snapshot := elastic_plant.get_attempt_snapshot()
	_expect(
		plant_chain_completed
		and plant_snapshot.observed
		and a_xiao.previous_state == AXiaoCompanion.CompanionState.TryingToHelp
		and a_xiao.current_state == AXiaoCompanion.CompanionState.Curious,
		"plant observed event drives TryingToHelp, then failed autonomous pull drives Curious"
	)
	_expect(
		plant_snapshot.attempt_count == 1
		and plant_snapshot.attempt_actions.has(ElasticPlant.ACTION_PULL)
		and plant_snapshot.all_attempts_failed
		and a_xiao.last_elastic_plant_result == ElasticPlant.RESULT_FAILED_STILL_COMPRESSED,
		"A-Xiao performs one pull and records failed-still-compressed"
	)
	var duplicate_same_attempt := elastic_plant.attempt(
		ElasticPlant.ACTION_PULL,
		AXiaoCompanion.AXIAO_INITIAL_PULL_ATTEMPT_ID
	)
	var duplicate_same_action := elastic_plant.attempt(
		ElasticPlant.ACTION_PULL,
		&"axiao_duplicate_pull"
	)
	var duplicate_snapshot := elastic_plant.get_attempt_snapshot()
	_expect(
		not duplicate_same_attempt.accepted
		and not duplicate_same_action.accepted
		and duplicate_snapshot.attempt_count == 1
		and duplicate_snapshot.attempt_actions.size() == 1
		and a_xiao.current_state == AXiaoCompanion.CompanionState.Curious
		and a_xiao.last_elastic_plant_attempt_id == AXiaoCompanion.AXIAO_INITIAL_PULL_ATTEMPT_ID,
		"duplicate attempt id and same action with a new id are rejected without a second FSM transition"
	)
	_expect(is_instance_valid(controls), "graybox contains the unified touch HUD")
	_expect(completion_label is SafeAreaHudLabel, "top-left HUD status label applies display safe-area positioning")
	_expect(completion_label.position.x >= 0.0 and completion_label.position.y >= 0.0, "HUD status label remains inside non-negative viewport coordinates")
	_expect(completion_label.position.x + completion_label.size.x <= scene.get_viewport().size.x + 0.1, "HUD status label width stays within the viewport")
	_expect(is_instance_valid(seed), "graybox contains the resonance seed")
	_expect(is_instance_valid(support_body), "resonance seed owns a SupportBody collider")
	_expect(bounce_surface.is_valid_floor_collider(support_body), "bounce surface accepts the seed-owned support body as its floor collider")
	_expect(not bounce_surface.is_valid_floor_collider(mushroom_cap), "bounce surface rejects the mushroom cap as its support collider")
	_expect(not bounce_surface.is_valid_floor_collider(high_platform), "bounce surface rejects a different horizontal platform collider")
	_expect(seed_landing_zone.is_valid_floor_collider(mushroom_cap), "seed landing zone accepts only the mushroom cap support collider")
	_expect(not seed_landing_zone.is_valid_floor_collider(high_platform), "seed landing zone rejects the high platform support collider")
	_expect(completion_zone.is_valid_floor_collider(high_platform), "completion zone accepts only the high platform as its support collider")
	_expect(not completion_zone.is_valid_floor_collider(mushroom_cap), "completion zone rejects the mushroom cap as its support collider")
	_expect(is_instance_valid(resolver) and resolver._registered.has(&"resonance_seed_01"), "seed self-registers with a stable expression target ID")
	_expect(is_instance_valid(world_interaction), "graybox connects expression release to world settlement")
	_expect(is_instance_valid(level_flow), "graybox contains fact-driven LevelFlow")
	_expect(is_instance_valid(checkpoint) and checkpoint.global_position.is_equal_approx(Vector3(-2, 0.95, 4)), "initial checkpoint matches the authored player spawn")

	var unknown_checkpoint_snapshot := level_flow.get_progress_snapshot()
	unknown_checkpoint_snapshot.checkpoint_id = &"unknown_checkpoint"
	unknown_checkpoint_snapshot.checkpoint_transform = Transform3D(
		Basis.IDENTITY,
		Vector3(500.0, 500.0, 500.0)
	)
	level_flow.restore_from_snapshot(unknown_checkpoint_snapshot)
	_expect(
		player.global_position.is_equal_approx(checkpoint.global_position),
		"unknown checkpoint IDs cannot move the player to an unregistered save transform"
	)
	_expect(
		level_flow.get_progress_snapshot().checkpoint_id == checkpoint.checkpoint_id,
		"unknown checkpoint IDs are sanitized to the authored checkpoint"
	)

	var forged_checkpoint_transform := level_flow.get_progress_snapshot()
	forged_checkpoint_transform.checkpoint_transform = Transform3D(
		Basis.IDENTITY,
		Vector3(500.0, 500.0, 500.0)
	)
	level_flow.restore_from_snapshot(forged_checkpoint_transform)
	_expect(
		player.global_position.is_equal_approx(checkpoint.global_position),
		"modified transforms cannot override the registered checkpoint even when the ID matches"
	)
	_expect(is_instance_valid(a_xiao), "first encounter contains the A-Xiao companion")
	var companion_visual := a_xiao.get_node_or_null("VisualRoot") as Node3D
	var companion_model := a_xiao.get_node_or_null("VisualRoot/AxiaoModel") as Node3D
	_expect(is_instance_valid(companion_visual)
		and is_instance_valid(companion_model)
		and is_instance_valid(player_model)
		and companion_visual != player_model
		and companion_model.scene_file_path == player_model.scene_file_path
		and companion_model.scene_file_path == "res://scenes/characters/a_xiao_visual.tscn"
		and not player_model.is_ancestor_of(a_xiao)
		and not a_xiao.is_ancestor_of(player_model),
		"the story companion and player are independent actors using the exact same authored A-Xiao model scene")
	var a_xiao_left_arm := a_xiao.get_node_or_null("VisualRoot/AxiaoModel/LeftArm") as Node3D
	var a_xiao_right_arm := a_xiao.get_node_or_null("VisualRoot/AxiaoModel/RightArm") as Node3D
	var a_xiao_left_hand := a_xiao.get_node_or_null("VisualRoot/AxiaoModel/LeftArm/Hand") as MeshInstance3D
	var a_xiao_right_hand := a_xiao.get_node_or_null("VisualRoot/AxiaoModel/RightArm/Hand") as MeshInstance3D
	_expect(is_instance_valid(a_xiao_left_hand) and is_instance_valid(a_xiao_right_hand), "A-Xiao has two rendered hand meshes")
	_expect(is_instance_valid(a_xiao_left_arm) and is_instance_valid(a_xiao_right_arm) and a_xiao_left_arm.position.z <= -0.2 and a_xiao_right_arm.position.z <= -0.2, "A-Xiao arms are positioned in front of the torso silhouette")
	_expect(is_instance_valid(a_xiao_left_hand) and is_instance_valid(a_xiao_right_hand) and companion_visual.to_local(a_xiao_left_hand.global_position).z <= -0.30 and companion_visual.to_local(a_xiao_right_hand.global_position).z <= -0.30, "A-Xiao hands extend beyond the torso front plane instead of hiding behind the body")
	var left_hand_mesh: SphereMesh = null
	var right_hand_mesh: SphereMesh = null
	if is_instance_valid(a_xiao_left_hand):
		left_hand_mesh = a_xiao_left_hand.mesh as SphereMesh
	if is_instance_valid(a_xiao_right_hand):
		right_hand_mesh = a_xiao_right_hand.mesh as SphereMesh
	_expect(is_instance_valid(left_hand_mesh) and is_instance_valid(right_hand_mesh) and left_hand_mesh.radius >= 0.23 and right_hand_mesh.radius >= 0.23, "A-Xiao palms have enough visual mass to read clearly at third-person distance")
	var a_xiao_finger_count := 0
	var a_xiao_exposed_digit_count := 0
	for hand_path in [
		NodePath("VisualRoot/AxiaoModel/LeftArm/Hand"),
		NodePath("VisualRoot/AxiaoModel/RightArm/Hand")
	]:
		var hand_root := a_xiao.get_node_or_null(hand_path) as MeshInstance3D
		if is_instance_valid(hand_root):
			var palm_mesh := hand_root.mesh as SphereMesh
			for finger_name in [&"Finger01", &"Finger02", &"Finger03", &"Finger04", &"Thumb"]:
				var finger := hand_root.get_node_or_null(NodePath(String(finger_name))) as MeshInstance3D
				if is_instance_valid(finger) and finger.mesh is CapsuleMesh:
					a_xiao_finger_count += 1
					var finger_mesh := finger.mesh as CapsuleMesh
					if is_instance_valid(palm_mesh) and finger.position.length() + finger_mesh.radius > palm_mesh.radius + 0.005:
						a_xiao_exposed_digit_count += 1
	_expect(
		a_xiao_finger_count == 10,
		"A-Xiao has four distinct fingers and an opposing thumb on each palm, not just round hand blobs"
	)
	_expect(
		a_xiao_exposed_digit_count == 10,
		"all ten story-companion digits extend beyond the palm silhouette instead of being buried inside it"
	)
	var companion_body_mesh := (companion_model.get_node("Body") as MeshInstance3D).mesh as CapsuleMesh
	var companion_left_local := companion_model.to_local(a_xiao_left_hand.global_position)
	var companion_right_local := companion_model.to_local(a_xiao_right_hand.global_position)
	_expect(
		absf(companion_left_local.x) >= companion_body_mesh.radius + 0.06
		and absf(companion_right_local.x) >= companion_body_mesh.radius + 0.06,
		"both story-companion hands remain outside the torso side silhouette"
	)
	var companion_left_thumb := a_xiao_left_hand.get_node_or_null("Thumb") as MeshInstance3D
	var companion_right_thumb := a_xiao_right_hand.get_node_or_null("Thumb") as MeshInstance3D
	_expect(
		is_instance_valid(companion_left_thumb) and is_instance_valid(companion_right_thumb)
		and is_equal_approx(companion_left_thumb.position.x, -companion_right_thumb.position.x)
		and is_equal_approx(companion_left_thumb.rotation.z, -companion_right_thumb.rotation.z),
		"the story-companion thumbs retain mirrored left/right handedness"
	)
	# Exercise the actual companion pose updater, not just the untouched model
	# resource. Each gesture rotates the arm anchors and therefore moves the
	# hands through a different silhouette relative to the torso.
	if is_instance_valid(companion_model) and is_instance_valid(a_xiao_left_arm) and is_instance_valid(a_xiao_right_arm):
		var companion_body_radius := companion_body_mesh.radius
		a_xiao._reaction_time_left = 1.0
		a_xiao._process(0.1)
		_expect_companion_hands_visible(companion_model, a_xiao_left_hand, a_xiao_right_hand, companion_body_radius, "laugh")
		a_xiao._reaction_time_left = 0.0
		a_xiao._curiosity_reaction_time_left = 0.7
		a_xiao._process(0.1)
		_expect_companion_hands_visible(companion_model, a_xiao_left_hand, a_xiao_right_hand, companion_body_radius, "curiosity")
		a_xiao._curiosity_reaction_time_left = 0.0
		a_xiao._startle_reaction_time_left = 0.55
		a_xiao._process(0.1)
		_expect_companion_hands_visible(companion_model, a_xiao_left_hand, a_xiao_right_hand, companion_body_radius, "startle")
		a_xiao._startle_reaction_time_left = 0.0
		a_xiao._sharing_reaction_time_left = 0.9
		a_xiao._process(0.1)
		_expect_companion_hands_visible(companion_model, a_xiao_left_hand, a_xiao_right_hand, companion_body_radius, "sharing")
	_expect(is_instance_valid(a_xiao_left_hand) and is_instance_valid(a_xiao_right_hand) and a_xiao_left_hand.position.y <= -0.35 and a_xiao_right_hand.position.y <= -0.35, "A-Xiao palms sit below the arm ends instead of being swallowed by the forearms")
	_expect(is_instance_valid(a_xiao) and a_xiao in interaction_system._registered.values().map(func(entry): return entry.get("target")), "A-Xiao registers as a normal interaction target")
	# Let the physics-driven interaction focus refresh after the checkpoint teleports.
	for _index in range(3):
		await physics_frame
	interaction_system._update_focus()
	for _index in range(30):
		if motor.get_snapshot().grounded:
			break
		await physics_frame
	var ground_body := scene.get_node("World/Ground") as StaticBody3D
	var ground_collision := ground_body.get_node("CollisionShape3D") as CollisionShape3D
	var ground_box := ground_collision.shape as BoxShape3D
	var ground_top := ground_collision.global_position.y + ground_box.size.y * 0.5
	_expect(
		motor.get_snapshot().grounded
		and absf(player_visual_root.global_position.y - ground_top) <= 0.08,
		"the A-Xiao model feet align with the real ground after the player capsule settles"
	)
	_expect(controls._interact_available, "contextual interaction button appears for A-Xiao")
	_expect(controls._interact_label == "交谈", "A-Xiao supplies the contextual talk label")

	var interaction_presenter := scene.get_node("InteractionHudPresenter") as InteractionHudPresenter
	scene.remove_child(interaction_presenter)
	_expect(
		not interaction_system.focus_changed.is_connected(interaction_presenter._on_focus_changed),
		"interaction HUD presenter disconnects focus events while detached"
	)
	_expect(
		not controls._interact_available,
		"interaction HUD presenter clears the contextual button while detached"
	)
	interaction_system._set_focus(a_xiao, &"交谈")
	_expect(
		not controls._interact_available,
		"detached HUD presenter cannot receive focus changes from the live interaction system"
	)
	scene.add_child(interaction_presenter)
	await process_frame
	_expect(
		interaction_system.focus_changed.is_connected(interaction_presenter._on_focus_changed),
		"interaction HUD presenter reconnects focus events after re-entry"
	)
	_expect(
		controls._interact_available and controls._interact_label == "交谈",
		"interaction HUD presenter restores the current focus instead of showing stale prompt state"
	)

	var completion_presenter := scene.get_node("LevelCompletionPresenter") as LevelCompletionPresenter
	scene.remove_child(completion_presenter)
	_expect(
		not level_flow.level_completed.is_connected(completion_presenter._on_level_completed)
		and not level_flow.level_completion_saved.is_connected(completion_presenter._on_level_completion_saved)
		and not level_flow.progress_save_failed.is_connected(completion_presenter._on_progress_save_failed)
		and not level_flow.progress_restored.is_connected(completion_presenter._on_progress_restored),
		"level completion presenter disconnects all LevelFlow events while detached"
	)
	scene.add_child(completion_presenter)
	await process_frame
	_expect(
		level_flow.level_completed.is_connected(completion_presenter._on_level_completed)
		and level_flow.level_completion_saved.is_connected(completion_presenter._on_level_completion_saved)
		and level_flow.progress_save_failed.is_connected(completion_presenter._on_progress_save_failed)
		and level_flow.progress_restored.is_connected(completion_presenter._on_progress_restored),
		"level completion presenter reconnects all LevelFlow events after re-entry"
	)

	scene.remove_child(interaction_system)
	_expect(
		not is_instance_valid(interaction_system._actor)
		and not is_instance_valid(interaction_system.get_focused_target()),
		"ordinary interaction system clears actor and focus references while detached"
	)
	scene.add_child(interaction_system)
	await process_frame
	interaction_system._update_focus()
	_expect(
		interaction_system._actor == player,
		"ordinary interaction system resolves the current actor after re-entry"
	)
	_expect(
		interaction_system.get_focused_target() == a_xiao,
		"ordinary interaction system recomputes focus from live registered targets after re-entry"
	)

	if is_instance_valid(player) and is_instance_valid(camera) and is_instance_valid(resolver):
		var resolve_result := resolver.resolve_request(
			&"first_scene_visibility_probe",
			&"laugh",
			player.global_position + Vector3.UP * 1.35,
			camera.get_aim_forward(),
			5.0,
			42.0,
			player
		)
		if not resolve_result.is_resolved():
			print("Initial seed resolution failure code: %s" % resolve_result.failure_code)
		_expect(resolve_result.is_resolved(), "initial player position can see and reach the seed expression target")

	# Exercise scene detach/re-entry without changing the live gameplay state.
	var seed_registration := seed.get_node("ExpressionTargetRegistration") as ExpressionTargetRegistration
	if is_instance_valid(seed_registration) and is_instance_valid(resolver):
		scene.get_node("World/ResonanceSeed").remove_child(seed_registration)
		_expect(
			not resolver._registered.has(&"resonance_seed_01"),
			"expression target unregisters when its registration node leaves the scene tree"
		)
		scene.get_node("World/ResonanceSeed").add_child(seed_registration)
		await process_frame
		_expect(
			resolver._registered.has(&"resonance_seed_01"),
			"expression target registration is restored when its registration node re-enters"
		)

	if is_instance_valid(world_interaction) and is_instance_valid(expression):
		scene.remove_child(world_interaction)
		_expect(
			not expression.pulse_released.is_connected(world_interaction._on_pulse_released),
			"WorldInteraction disconnects expression events while detached"
		)
		scene.add_child(world_interaction)
		await process_frame
		_expect(
			expression.pulse_released.is_connected(world_interaction._on_pulse_released),
			"WorldInteraction reconnects expression events after re-entry"
		)

	if is_instance_valid(level_flow) and is_instance_valid(seed) and is_instance_valid(motor) and is_instance_valid(completion_zone):
		scene.remove_child(level_flow)
		_expect(
			not motor.out_of_bounds.is_connected(level_flow._on_player_out_of_bounds)
			and not seed.state_changed.is_connected(level_flow._on_seed_state_changed)
			and not seed.seed_landed_valid.is_connected(level_flow._on_seed_landed_valid)
			and not completion_zone.player_reached_high_platform.is_connected(level_flow._on_player_reached_high_platform),
			"LevelFlow disconnects all gameplay fact sources while detached"
		)
		scene.add_child(level_flow)
		await process_frame
		_expect(
			motor.out_of_bounds.is_connected(level_flow._on_player_out_of_bounds)
			and seed.state_changed.is_connected(level_flow._on_seed_state_changed)
			and seed.seed_landed_valid.is_connected(level_flow._on_seed_landed_valid)
			and completion_zone.player_reached_high_platform.is_connected(level_flow._on_player_reached_high_platform),
			"LevelFlow reconnects all gameplay fact sources after re-entry"
		)

	if is_instance_valid(expression) and is_instance_valid(seed) and is_instance_valid(world_interaction) and is_instance_valid(a_xiao):
		_world_results.clear()
		world_interaction.interaction_result.connect(_on_world_interaction_result)
		var a_xiao_reactions: Array[StringName] = []
		var a_xiao_reaction_lines: Array[String] = []
		var observed_pulse_tokens: Array[StringName] = []
		var observed_actor_ids: Array[String] = []
		expression.pulse_released.connect(
			func(token: StringName, _expression_id: StringName, _sequence: int, actor_id: String):
				observed_pulse_tokens.append(token)
				observed_actor_ids.append(actor_id)
		)
		a_xiao.reacted_to_expression.connect(func(expression_id: StringName): a_xiao_reactions.append(expression_id))
		a_xiao.spoke.connect(func(line: String, _count: int): a_xiao_reaction_lines.append(line))
		expression.release_cooldown_seconds = 0.0
		expression.handle_expression_intent(_make_intent(
			InputIntent.Phase.BEGIN,
			101
		), "player")
		expression.handle_expression_intent(_make_intent(
			InputIntent.Phase.END,
			102
		), "player")
		_expect(seed.get_state() == ResonanceSeed.State.LAUNCHED, "laugh release launches the registered seed in the assembled scene")
		_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED), "LevelFlow persists the accepted seed activation fact")
		_expect(a_xiao_reactions == [&"laugh"], "A-Xiao reacts to laughter without changing the world target result")
		_expect(observed_actor_ids == ["player"], "the assembled pulse signal preserves the player actor identity")
		_expect(a_xiao_reaction_lines.size() == 1 and a_xiao_reaction_lines[0].contains("心情不错"), "A-Xiao initially misreads laughter as a happy mood")
		a_xiao._on_player_expression(observed_pulse_tokens[0], &"laugh", 102, "player")
		_expect(a_xiao_reaction_lines.size() == 1, "duplicate pulse tokens cannot advance A-Xiao's memory")
		# Two further distinct releases complete A-Xiao's learning beat.
		expression.handle_expression_intent(_make_intent(InputIntent.Phase.BEGIN, 103), "player")
		expression.handle_expression_intent(_make_intent(InputIntent.Phase.END, 104), "player")
		expression.handle_expression_intent(_make_intent(InputIntent.Phase.BEGIN, 105), "player")
		expression.handle_expression_intent(_make_intent(InputIntent.Phase.END, 106), "player")
		_expect(
			level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME),
			"three distinct nearby laughs persist A-Xiao's change in understanding"
		)
		_expect(
			a_xiao_reaction_lines.size() == 3 and a_xiao_reaction_lines[2].contains("猜得太快"),
			"A-Xiao acknowledges that laughter does not always mean happiness"
		)
		var reactions_before_detach := a_xiao_reactions.size()
		var a_xiao_registration: Dictionary = interaction_system._registered.get(a_xiao.get_instance_id(), {})
		var a_xiao_exit_callable: Callable = a_xiao_registration.get("exit_callable", Callable())
		scene.remove_child(a_xiao)
		_expect(
			not a_xiao.tree_exiting.is_connected(a_xiao_exit_callable),
			"ordinary interaction target exit hook is disconnected when the companion unregisters"
		)
		_expect(
			not expression.pulse_released.is_connected(a_xiao._on_player_expression)
			and not level_flow.milestone_confirmed.is_connected(a_xiao._on_level_flow_milestone_confirmed),
			"A-Xiao disconnects expression and LevelFlow events while outside the scene tree"
		)
		expression.pulse_released.emit(&"detached_a_xiao_probe", &"laugh", 107, "player")
		_expect(
			a_xiao_reactions.size() == reactions_before_detach,
			"detached A-Xiao does not react to player expression events"
		)
		scene.add_child(a_xiao)
		await process_frame
		_expect(
			expression.pulse_released.is_connected(a_xiao._on_player_expression)
			and level_flow.milestone_confirmed.is_connected(a_xiao._on_level_flow_milestone_confirmed),
			"A-Xiao reconnects expression and LevelFlow events when re-entering the scene tree"
		)
		expression.pulse_released.emit(&"reattached_a_xiao_probe", &"laugh", 108, "player")
		_expect(
			a_xiao_reactions.size() == reactions_before_detach + 1,
			"reattached A-Xiao receives one expression event exactly once"
		)

		var old_expression_system := expression
		scene.remove_child(a_xiao)
		scene.remove_child(old_expression_system)
		var retired_services := Node.new()
		retired_services.name = "RetiredServices"
		scene.add_child(retired_services)
		retired_services.add_child(old_expression_system)
		var replacement_expression_system := ExpressionSystem.new()
		replacement_expression_system.name = "ExpressionSystem"
		scene.add_child(replacement_expression_system)
		scene.add_child(a_xiao)
		await process_frame
		_expect(
			a_xiao._expression_system == replacement_expression_system,
			"A-Xiao resolves the replacement ExpressionSystem after re-entry"
		)
		_expect(
			not old_expression_system.pulse_released.is_connected(a_xiao._on_player_expression)
			and replacement_expression_system.pulse_released.is_connected(a_xiao._on_player_expression),
			"A-Xiao disconnects the obsolete expression source and subscribes to the replacement"
		)
		_expect(
			is_instance_valid(old_expression_system)
			and old_expression_system.get_parent() == retired_services,
			"obsolete expression service remains owned by the scene fixture until teardown"
		)
		var reactions_before_replacement_event := a_xiao_reactions.size()
		var learned_revision_before_repeat := level_flow.get_progress_snapshot().revision
		var seed_state_before_companion_only_event := seed.get_state()
		var player_velocity_before_companion_only_event := motor.get_snapshot().velocity_snapshot
		replacement_expression_system.pulse_released.emit(
			&"replacement_expression_service_probe",
			&"laugh",
			109, "player"
		)
		_expect(
			a_xiao_reactions.size() == reactions_before_replacement_event + 1,
			"A-Xiao continues reacting exactly once through the replacement expression service"
		)
		_expect(
			a_xiao._laugh_reaction_count == 3
			and level_flow.get_progress_snapshot().revision == learned_revision_before_repeat,
			"post-learning laughter does not repeat or rewrite the persistent learning milestone"
		)
		_expect(
			seed.get_state() == seed_state_before_companion_only_event
			and motor.get_snapshot().velocity_snapshot.is_equal_approx(player_velocity_before_companion_only_event),
			"A-Xiao's companion-only reaction cannot alter seed state or player motion"
		)
		var reactions_before_remote_event := a_xiao_reactions.size()
		var player_position_before_remote_event := player.global_position
		player.global_position += Vector3(100.0, 0.0, 0.0)
		replacement_expression_system.pulse_released.emit(
			&"remote_expression_service_probe",
			&"laugh",
			110, "player"
		)
		player.global_position = player_position_before_remote_event
		_expect(
			a_xiao_reactions.size() == reactions_before_remote_event,
			"laughter outside A-Xiao's reaction range is ignored"
		)
		var has_accepted_world_settlement := false
		for result in _world_results:
			if result["status"] == WorldInteraction.Status.ACCEPTED:
				has_accepted_world_settlement = true
				break
		_expect(
			has_accepted_world_settlement,
			"assembled scene reports accepted expression-to-world settlement"
		)
		var seed_landed := false
		for _index in range(120):
			if seed.get_state() == ResonanceSeed.State.BOUNCE_READY:
				seed_landed = true
				break
			await physics_frame
		_expect(seed_landed, "seed reaches BounceReady on the mushroom cap in the assembled scene")
		_expect(
			level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
			"LevelFlow persists the confirmed seed landing fact"
		)

		var confirmed_progress := level_flow.get_progress_snapshot()
		var unconfirmed_progress := confirmed_progress.duplicate_snapshot()
		unconfirmed_progress.confirmed_milestones.erase(String(LevelFlow.MILESTONE_SEED_LANDED_VALID))
		level_flow.restore_from_snapshot(unconfirmed_progress)
		_expect(
			seed.get_state() == ResonanceSeed.State.DORMANT,
			"respawn does not restore BounceReady when the landing milestone was never confirmed"
		)
		level_flow.restore_from_snapshot(confirmed_progress)
		_expect(
			seed.get_state() == ResonanceSeed.State.BOUNCE_READY,
			"confirmed landing milestone reconstructs the seed as BounceReady"
		)

		motor.set_move_direction(Vector3.FORWARD)
		_expect(motor.request_jump(8001), "respawn probe queues a pending jump")
		_expect(
			motor.request_external_impulse(Vector3(1.0, 3.0, 0.0), &"scene_respawn_pending_impulse"),
			"respawn probe queues a pending external impulse"
		)
		var landed_event_id_before_respawn := motor.get_snapshot().landed_event_id
		var cancelled_expression_sequences: Array[int] = []
		expression.expression_cancelled.connect(
			func(_expression_id: StringName, sequence: int, _reason: int):
				cancelled_expression_sequences.append(sequence)
		)
		expression.handle_expression_intent(_make_intent(InputIntent.Phase.BEGIN, 8801), "player")
		_expect(
			expression._active_input_sequence == 8801,
			"respawn probe starts with an active held expression"
		)
		level_flow.respawn()
		_expect(
			expression._active_input_sequence == 0,
			"respawn cancels an expression that was still being held"
		)
		_expect(
			cancelled_expression_sequences == [8801],
			"respawn emits one explicit cancellation instead of releasing a pulse"
		)
		_expect(seed.get_state() == ResonanceSeed.State.BOUNCE_READY, "respawn rebuilds the seed from the confirmed landing milestone")
		_expect(player.global_position.is_equal_approx(checkpoint.global_position), "respawn returns the player to the confirmed checkpoint")
		_expect(motor._move_direction.is_zero_approx(), "respawn clears held movement direction")
		_expect(motor._pending_jump_sequence == 0, "respawn clears pending jump input")
		_expect(motor._pending_impulses.is_empty(), "respawn clears pending external impulses")
		for _index in range(20):
			await physics_frame
		_expect(
			motor.get_snapshot().landed_event_id == landed_event_id_before_respawn,
			"first checkpoint landing after respawn does not create a synthetic landed event"
		)

		for respawn_index in range(2):
			var landed_event_id_before_fall := motor.get_snapshot().landed_event_id
			motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(-2.0, -40.0, 4.0)))
			await physics_frame
			_expect(
				player.global_position.is_equal_approx(checkpoint.global_position),
				"out-of-bounds recovery %d returns to the same authoritative checkpoint" % (respawn_index + 1)
			)
			_expect(
				motor.get_snapshot().landed_event_id == landed_event_id_before_fall,
				"out-of-bounds recovery %d does not fabricate a landing edge" % (respawn_index + 1)
			)


	if is_instance_valid(interaction_system) and is_instance_valid(a_xiao):
		var focused := interaction_system.set_explicit_focus(a_xiao)
		_expect(focused, "player can explicitly focus A-Xiao as an ordinary interaction target")
		var a_xiao_lines: Array[String] = []
		a_xiao.spoke.connect(func(line: String, _count: int): a_xiao_lines.append(line))
		interaction_system.request_interaction(501)
		_expect(a_xiao.get_interaction_count() == 1, "talk interaction advances A-Xiao's first-meeting response")
		_expect(a_xiao_lines.size() == 1 and a_xiao_lines[0].contains("上次我把你的笑理解成开心"), "first conversation reflects A-Xiao's already formed learning memory")
		_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_MET_A_XIAO), "first meeting is stored as a persistent relationship milestone")
		var returning_a_xiao := AXiaoCompanion.new()
		returning_a_xiao.position = a_xiao.position
		returning_a_xiao.player_path = NodePath("../Player")
		returning_a_xiao.interaction_system_path = NodePath("../InteractionSystem")
		returning_a_xiao.expression_system_path = NodePath("../ExpressionSystem")
		returning_a_xiao.level_flow_path = NodePath("../LevelFlow")
		var returning_visual := Node3D.new()
		returning_visual.name = "VisualRoot"
		returning_a_xiao.add_child(returning_visual)
		var returning_speech := Label3D.new()
		returning_speech.name = "SpeechBubble"
		returning_a_xiao.add_child(returning_speech)
		scene.add_child(returning_a_xiao)
		var return_lines: Array[String] = []
		returning_a_xiao.spoke.connect(func(line: String, _count: int): return_lines.append(line))
		_expect(returning_a_xiao.request_interaction(player, 502), "returning A-Xiao instance accepts a later encounter")
		_expect(return_lines.size() == 1 and return_lines[0].contains("这次我先听你说"), "A-Xiao restores her changed listening behavior from persisted memory")
		returning_a_xiao.queue_free()

	if is_instance_valid(motor) and is_instance_valid(level_flow):
		motor.reset_motion(Transform3D(Basis.IDENTITY, Vector3(1.65, 2.4, -3.8)))
		for _index in range(20):
			await physics_frame
		_expect(not completion_zone.is_player_center_over_top_surface(player), "sidewall probe remains outside the high-platform top footprint")
		_expect(not level_flow.is_level_completed(), "high-platform sidewall contact does not complete the level")

		level_flow.respawn()
		for _index in range(20):
			await physics_frame
		_expect(motor.get_snapshot().grounded, "player is grounded at the checkpoint before the playable approach")

		var bounce_tokens: Array[StringName] = []
		bounce_surface.bounce_accepted.connect(
			func(contact_token: StringName, _activation: StringName, _body: CharacterBody3D):
				bounce_tokens.append(contact_token)
		)
		var staging_position := Vector3(0.0, player.global_position.y, 2.0)
		var approach_direction := staging_position - player.global_position
		approach_direction.y = 0.0
		motor.set_move_direction(approach_direction.normalized())
		for _index in range(90):
			await physics_frame
			var remaining := Vector2(
				staging_position.x - player.global_position.x,
				staging_position.z - player.global_position.z
			).length()
			if remaining <= 0.12:
				break
		motor.stop_horizontal_motion()
		for _index in range(15):
			await physics_frame
		_expect(
			Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(0.0, 2.0)) < 0.8,
			"player can approach the mushroom without scripted teleportation"
		)

		_expect(motor.request_jump(9001), "player can request the jump onto the mushroom")
		motor.set_move_direction(Vector3.FORWARD)
		for _index in range(15):
			await physics_frame
		motor.stop_horizontal_motion()
		for _index in range(90):
			if not bounce_tokens.is_empty():
				break
			await physics_frame
		_expect(bounce_tokens.size() == 1, "landing on the mushroom triggers exactly one seed bounce")
		_expect(
			motor.get_snapshot().velocity_snapshot.y > 0.0,
			"the mushroom bounce impulse is applied by CharacterMotor"
		)

		motor.set_move_direction(Vector3.FORWARD)
		for _index in range(48):
			await physics_frame
		motor.stop_horizontal_motion()
		for _index in range(120):
			if level_flow.is_level_completed():
				break
			await physics_frame
		_expect(level_flow.is_level_completed(), "player can steer the bounce onto the high platform and complete the encounter")
		_expect(completion_label.text.contains("抵达高台"), "completed encounter presents visible player feedback")
		_expect(completion_label.text.contains("进度已保存"), "completion HUD confirms persistence only after SaveRepository succeeds")
		_expect(
			level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
			"high-platform completion is stored as a confirmed milestone"
		)
		_expect(
			a_xiao.current_state == AXiaoCompanion.CompanionState.Remembering
			and a_xiao.transition_reason == &"player_reached_high_platform",
			"only LevelFlow's confirmed high-platform milestone enters terminal Remembering"
		)
		var remembering_reason := a_xiao.transition_reason
		level_flow.milestone_confirmed.emit(
			LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM,
			level_flow.get_progress_snapshot()
		)
		_expect(
			a_xiao.current_state == AXiaoCompanion.CompanionState.Remembering
			and a_xiao.transition_reason == remembering_reason,
			"duplicate high-platform milestone cannot repeat or regress terminal Remembering"
		)
		var persisted_completion := save_repository.load_snapshot()
		_expect(
			is_instance_valid(persisted_completion)
			and persisted_completion.has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
			"completed milestone can be read back from SaveRepository before scene unload"
		)
		_expect(
			level_flow.is_level_completion_saved(),
			"LevelFlow marks completion saved only after SaveRepository succeeds"
		)
		var repeated_completion_events: Array[ProgressSnapshot] = []
		level_flow.level_completed.connect(
			func(snapshot: ProgressSnapshot): repeated_completion_events.append(snapshot)
		)
		var rolled_back_progress := level_flow.get_progress_snapshot()
		rolled_back_progress.confirmed_milestones.erase(
			String(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)
		)
		level_flow.restore_from_snapshot(rolled_back_progress)
		_expect(
			not level_flow.is_level_completed(),
			"restoring a pre-completion snapshot clears the current completion state"
		)
		_expect(
			not completion_label.text.contains("抵达高台"),
			"restoring pre-completion progress also clears stale completion HUD feedback"
		)
		_expect(
			level_flow.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
			"the same level can be completed again after progress rollback"
		)
		_expect(
			repeated_completion_events.size() == 1,
			"a new completion after rollback emits exactly one fresh completion event"
		)
		if not _save_failures.is_empty():
			print("Observed save failures: %s" % str(_save_failures))
		print("Observed save success revisions: %s" % str(_save_success_revisions))

	# Traverse the actual village-to-echo seam with the live CharacterBody3D.
	motor.stop_horizontal_motion()
	player.global_position = Vector3(10.0, 0.6, 1.4)
	player.velocity = Vector3.ZERO
	player.force_update_transform()
	for _index in range(3):
		await physics_frame
	var started_grounded := player.is_on_floor()
	var stayed_grounded := started_grounded
	var first_lost_floor_position := Vector3.ZERO
	var first_lost_floor_velocity := Vector3.ZERO
	motor.set_move_direction(Vector3(0.0, 0.0, 1.0))
	for _index in range(60):
		await physics_frame
		if stayed_grounded and not player.is_on_floor():
			first_lost_floor_position = player.global_position
			first_lost_floor_velocity = player.velocity
		stayed_grounded = stayed_grounded and player.is_on_floor()
	motor.stop_horizontal_motion()
	if not started_grounded:
		print("Village-to-echo traversal did not begin grounded at %s; final position %s" % [str(player.global_position), str(player.global_position)])
	elif not stayed_grounded:
		print("Village-to-echo traversal lost floor at %s with velocity %s; final position %s" % [str(first_lost_floor_position), str(first_lost_floor_velocity), str(player.global_position)])
	_expect(started_grounded and stayed_grounded and player.global_position.z > 4.5,
		"the live player crosses from village ground onto echo forest ground without losing floor contact")

	scene.queue_free()
	await process_frame

	var restored_scene := packed.instantiate() as Node3D
	var restored_repository := restored_scene.get_node("SaveRepository") as SaveRepository
	restored_repository.save_file_path = "user://first_encounter_scene_validation.json"
	root.add_child(restored_scene)
	for _index in range(3):
		await physics_frame
	var restored_flow := restored_scene.get_node("LevelFlow") as LevelFlow
	var restored_seed := restored_scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var restored_label := restored_scene.get_node("HUD/Instructions") as Label
	_expect(restored_flow.is_level_completed(), "completed milestone survives a full scene reload")
	_expect(restored_seed.get_state() == ResonanceSeed.State.BOUNCE_READY, "scene reload reconstructs the confirmed seed landing state")
	_expect(restored_label.visible and restored_label.text.contains("抵达高台"), "completion feedback is restored from persisted progress")
	var restored_a_xiao := restored_scene.get_node("AXiao") as AXiaoCompanion
	var restored_player := restored_scene.get_node("Player") as CharacterBody3D
	var restored_a_xiao_lines: Array[String] = []
	restored_a_xiao.spoke.connect(
		func(line: String, _count: int): restored_a_xiao_lines.append(line)
	)
	_expect(restored_a_xiao.request_interaction(restored_player, 503), "restored A-Xiao accepts interaction after scene reload")
	_expect(
		restored_a_xiao_lines.size() == 1 and restored_a_xiao_lines[0].contains("这次我先听你说"),
		"A-Xiao's changed understanding survives a full scene reload"
	)
	restored_repository.delete_snapshot()
	restored_scene.queue_free()
	await process_frame

	print("")
	print("First encounter scene tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ground_surfaces_overlap(first: StaticBody3D, second: StaticBody3D) -> bool:
	if not is_instance_valid(first) or not is_instance_valid(second):
		return false
	var first_collision := first.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var second_collision := second.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not is_instance_valid(first_collision) or not is_instance_valid(second_collision):
		return false
	if not first_collision.shape is BoxShape3D or not second_collision.shape is BoxShape3D:
		return false
	var first_box := first_collision.shape as BoxShape3D
	var second_box := second_collision.shape as BoxShape3D
	var first_half := first_box.size * first_collision.global_transform.basis.get_scale() * 0.5
	var second_half := second_box.size * second_collision.global_transform.basis.get_scale() * 0.5
	var first_center := first_collision.global_position
	var second_center := second_collision.global_position
	var first_rect := Rect2(
		Vector2(first_center.x - first_half.x, first_center.z - first_half.z),
		Vector2(first_half.x * 2.0, first_half.z * 2.0)
	)
	var second_rect := Rect2(
		Vector2(second_center.x - second_half.x, second_center.z - second_half.z),
		Vector2(second_half.x * 2.0, second_half.z * 2.0)
	)
	var overlap := first_rect.intersection(second_rect)
	var first_top := first_center.y + first_half.y
	var second_top := second_center.y + second_half.y
	return overlap.size.x >= 0.5 and overlap.size.y >= 0.5 and absf(first_top - second_top) <= 0.02


func _make_intent(phase: int, sequence: int) -> InputIntent:
	return InputIntent.new(
		InputIntent.Action.EXPRESSION,
		phase,
		Vector2.ZERO,
		sequence,
		InputIntent.Source.SYSTEM,
		0,
		InputIntent.INVALID_POINTER_ID,
		Time.get_ticks_usec()
	)


func _on_world_interaction_result(
	pulse_token: StringName,
	status: int,
	reason: StringName,
	target: Node3D
) -> void:
	_world_results.append({
		"token": pulse_token,
		"status": status,
		"reason": reason,
		"target": target,
	})


func _expect_companion_hands_visible(
	model: Node3D,
	left_hand: MeshInstance3D,
	right_hand: MeshInstance3D,
	body_radius: float,
	pose_name: String
) -> void:
	if not is_instance_valid(model) or not is_instance_valid(left_hand) or not is_instance_valid(right_hand):
		_expect(false, "A-Xiao hands remain available during %s pose" % pose_name)
		return
	var body := model.get_node_or_null("Body") as MeshInstance3D
	var body_mesh := body.mesh as CapsuleMesh if is_instance_valid(body) else null
	_expect(is_instance_valid(body_mesh) and is_equal_approx(body_mesh.radius, body_radius),
		"A-Xiao torso occlusion probe uses the authored capsule during %s pose" % pose_name)
	if not is_instance_valid(body_mesh):
		return
	_expect(
		_companion_palm_exposed_surface_ratio(body, left_hand, body_mesh) >= 0.333333
		and _companion_palm_exposed_surface_ratio(body, right_hand, body_mesh) >= 0.333333,
		"at least one-third of each palm surface clears the torso capsule by 2cm during %s pose" % pose_name
	)
	_expect(
		left_hand.global_position.is_finite() and right_hand.global_position.is_finite(),
		"both A-Xiao hand transforms remain finite during %s pose" % pose_name
	)
	# Negative control: deliberately bury both palms at the torso capsule center.
	# The same surface sampler must reject this known-occluded configuration.
	var left_original_transform := left_hand.global_transform
	var right_original_transform := right_hand.global_transform
	var buried_transform := Transform3D(Basis.IDENTITY, body.global_position)
	left_hand.global_transform = buried_transform
	right_hand.global_transform = buried_transform
	var buried_left_ratio := _companion_palm_exposed_surface_ratio(body, left_hand, body_mesh)
	var buried_right_ratio := _companion_palm_exposed_surface_ratio(body, right_hand, body_mesh)
	left_hand.global_transform = left_original_transform
	right_hand.global_transform = right_original_transform
	_expect(
		buried_left_ratio < 0.333333 and buried_right_ratio < 0.333333,
		"the palm visibility probe rejects both hands when deliberately buried inside the torso during %s pose" % pose_name
	)


func _companion_palm_exposed_surface_ratio(
	body: MeshInstance3D,
	hand: MeshInstance3D,
	body_mesh: CapsuleMesh
) -> float:
	var palm := hand.mesh as SphereMesh
	if not is_instance_valid(body) or not is_instance_valid(hand) or not is_instance_valid(palm):
		return 0.0
	# Sample the actual transformed palm surface, not its center. A point is
	# exposed only when it lies at least 2cm outside the torso capsule volume.
	# The capsule's straight segment is vertical in the authored body-local space.
	var half_segment := maxf(0.0, body_mesh.height * 0.5 - body_mesh.radius)
	var sample_count := 48
	var exposed_count := 0
	var golden_angle := PI * (3.0 - sqrt(5.0))
	for index in range(sample_count):
		var y := 1.0 - (2.0 * (float(index) + 0.5) / float(sample_count))
		var ring_radius := sqrt(maxf(0.0, 1.0 - y * y))
		var angle := golden_angle * float(index)
		var surface_direction := Vector3(cos(angle) * ring_radius, y, sin(angle) * ring_radius)
		var world_point := hand.global_transform * (surface_direction * palm.radius)
		var body_point := body.to_local(world_point)
		var closest_segment_y := clampf(body_point.y, -half_segment, half_segment)
		var capsule_axis_point := Vector3(0.0, closest_segment_y, 0.0)
		if body_point.distance_to(capsule_axis_point) >= body_mesh.radius + 0.02:
			exposed_count += 1
	return float(exposed_count) / float(sample_count)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
