extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/resonance_playground.tscn") as PackedScene
	_expect(is_instance_valid(packed), "independent resonance playground scene loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _index in range(35):
		await physics_frame

	_expect(scene.get_node_or_null("World/ResonanceSeed") is ResonanceSeed, "playground owns an independent resonance seed")
	_expect(scene.get_node_or_null("World/MushroomCap") is StaticBody3D, "seed route has a physical mushroom cap")
	_expect(scene.get_node_or_null("World/MushroomStem") is StaticBody3D, "mushroom cap is visibly and physically supported by its stem")
	_expect(scene.get_node_or_null("World/BounceSurface") is BounceSurface, "seed route reuses the transactional bounce surface")
	_expect(scene.get_node_or_null("World/BounceSurface/ContactGate") is ContactGate, "bounce is gated by a real contact lifecycle")
	_expect(scene.get_node_or_null("World/HighPlatform") is StaticBody3D, "both routes converge on a physical high platform")
	var start_ground := scene.get_node("World/Ground") as StaticBody3D
	var target_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	var ground_collision := start_ground.get_node("CollisionShape3D") as CollisionShape3D
	var ground_mesh := start_ground.get_node("MeshInstance3D") as MeshInstance3D
	var collision_box := ground_collision.shape as BoxShape3D
	var visual_box := ground_mesh.mesh as BoxMesh
	_expect(visual_box.size.is_equal_approx(collision_box.size),
		"start-island visible mesh exactly matches its physical collision footprint")
	var visible_ground_back_edge := start_ground.global_position.z - visual_box.size.z * 0.5
	var visible_goal_front_edge := target_platform.global_position.z + 1.6
	_expect(visible_ground_back_edge > visible_goal_front_edge,
		"the visible start-island edge leaves the same real gap shown by collision geometry")
	_expect(start_ground.global_position.z - 5.0 > target_platform.global_position.z + 1.6,
		"main route crosses a real gap rather than walking on a continuous floor")
	_expect(scene.get_node_or_null("World/CompletionZone") is CompletionZone, "one completion zone owns the final landing fact")
	_expect(scene.get_node_or_null("World/AlternateRoute/Step01") is StaticBody3D
		and scene.get_node_or_null("World/AlternateRoute/Step02") is StaticBody3D
		and scene.get_node_or_null("World/AlternateRoute/Step03") is StaticBody3D,
		"ordinary route contains three physical stepping platforms")

	for marker_index in range(1, 4):
		var marker_path := "World/AlternateRoute/Step%02d/RouteMarker%02d" % [marker_index, marker_index]
		var route_marker := scene.get_node_or_null(marker_path) as Node3D
		_expect(is_instance_valid(route_marker)
			and route_marker.get_node_or_null("Post") is MeshInstance3D
			and route_marker.get_node_or_null("Beacon") is MeshInstance3D,
			"ordinary route step %d has a visible visual-only wayfinding marker" % marker_index)
		if is_instance_valid(route_marker):
			_expect(route_marker.get_child_count() == 2,
				"ordinary route marker %d contains no extra collision or gameplay node" % marker_index)
	var goal_marker := scene.get_node_or_null("World/HighPlatform/GoalMarker") as Node3D
	_expect(is_instance_valid(goal_marker)
		and goal_marker.get_node_or_null("Post") is MeshInstance3D
		and goal_marker.get_node_or_null("Beacon") is MeshInstance3D,
		"shared destination has a distinct visual-only beacon")
	if is_instance_valid(goal_marker):
		_expect(goal_marker.get_child_count() == 2,
			"destination beacon is visual-only and does not alter its physical landing surface")

	var player := scene.get_node("Player") as CharacterBody3D
	var axiao_model := scene.get_node_or_null("Player/VisualRoot/AxiaoModel") as Node3D
	_expect(is_instance_valid(axiao_model), "playground renders the actual reusable AXiao visual instead of a capsule placeholder")
	_expect(axiao_model.get_node_or_null("Head") is MeshInstance3D
		and axiao_model.get_node_or_null("EyeLeft") is MeshInstance3D
		and axiao_model.get_node_or_null("EyeRight") is MeshInstance3D
		and axiao_model.get_node_or_null("Mouth") is MeshInstance3D,
		"player avatar includes its head and readable facial features")
	_expect(axiao_model.get_node_or_null("LeftArm/Hand") is MeshInstance3D
		and axiao_model.get_node_or_null("RightArm/Hand") is MeshInstance3D,
		"both of AXiao's hands are present in the playable avatar")
	_expect(axiao_model.get_node_or_null("LeftArm/Hand/Finger01") is MeshInstance3D
		and axiao_model.get_node_or_null("LeftArm/Hand/Thumb") is MeshInstance3D
		and axiao_model.get_node_or_null("RightArm/Hand/Finger01") is MeshInstance3D
		and axiao_model.get_node_or_null("RightArm/Hand/Thumb") is MeshInstance3D,
		"both hands retain their authored fingers and thumbs")
	var left_arm_mesh := axiao_model.get_node("LeftArm/Mesh") as MeshInstance3D
	var right_arm_mesh := axiao_model.get_node("RightArm/Mesh") as MeshInstance3D
	var left_hand := axiao_model.get_node("LeftArm/Hand") as MeshInstance3D
	var right_hand := axiao_model.get_node("RightArm/Hand") as MeshInstance3D
	_expect(left_hand.global_position.distance_to(left_arm_mesh.global_position) < 0.2
		and right_hand.global_position.distance_to(right_arm_mesh.global_position) < 0.2,
		"both hands sit at the ends of their arms instead of floating forward near the ground")
	_expect(left_hand.global_position.y > 0.4 and right_hand.global_position.y > 0.4,
		"both hands remain visibly raised above the ground plane")
	var left_palm := left_hand.mesh as SphereMesh
	var right_palm := right_hand.mesh as SphereMesh
	_expect(is_equal_approx(left_palm.radius, 0.23) and is_equal_approx(right_palm.radius, 0.23)
		and is_equal_approx(left_palm.height, 0.46) and is_equal_approx(right_palm.height, 0.46),
		"both playable palms use the shared readable A-Xiao hand proportions")

	var left_hand_paths := ["Finger01", "Finger02", "Finger03", "Finger04", "Thumb"]
	var right_hand_paths := ["Finger01", "Finger02", "Finger03", "Finger04", "Thumb"]
	for hand_index in range(left_hand_paths.size()):
		var left_digit := axiao_model.get_node("LeftArm/Hand/" + left_hand_paths[hand_index]) as MeshInstance3D
		var right_digit := axiao_model.get_node("RightArm/Hand/" + right_hand_paths[hand_index]) as MeshInstance3D
		var expected_right_x := -left_digit.position.x
		_expect(is_equal_approx(right_digit.position.x, expected_right_x)
			and is_equal_approx(right_digit.position.y, left_digit.position.y)
			and is_equal_approx(right_digit.position.z, left_digit.position.z)
			and right_digit.scale.is_equal_approx(left_digit.scale)
			and right_digit.rotation.is_equal_approx(Vector3(left_digit.rotation.x, left_digit.rotation.y, -left_digit.rotation.z)),
			"right-hand %s mirrors left-hand geometry and orientation" % right_hand_paths[hand_index])
	var player_capsule := (player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_expect(is_instance_valid(player_capsule) and is_equal_approx(player_capsule.height, 1.9),
		"player collision capsule is sized to the full AXiao body rather than the old short placeholder")
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var ordinary_steps: Array[StaticBody3D] = [
		scene.get_node("World/AlternateRoute/Step01") as StaticBody3D,
		scene.get_node("World/AlternateRoute/Step02") as StaticBody3D,
		scene.get_node("World/AlternateRoute/Step03") as StaticBody3D,
	]
	var ordinary_sources: Array[StaticBody3D] = [
		scene.get_node("World/Ground") as StaticBody3D,
		ordinary_steps[0],
		ordinary_steps[1],
		ordinary_steps[2],
	]
	var ordinary_targets: Array[StaticBody3D] = [
		ordinary_steps[0],
		ordinary_steps[1],
		ordinary_steps[2],
		target_platform,
	]

	# Require broad top-surface overlap for the final two landings.
	var step03_shape := ordinary_steps[2].get_node("CollisionShape3D").shape as BoxShape3D
	var goal_shape := target_platform.get_node("CollisionShape3D").shape as BoxShape3D
	var final_overlap_x := (step03_shape.size.x + goal_shape.size.x) * 0.5 - absf(
		ordinary_steps[2].global_position.x - target_platform.global_position.x
	)
	var final_overlap_z := (step03_shape.size.z + goal_shape.size.z) * 0.5 - absf(
		ordinary_steps[2].global_position.z - target_platform.global_position.z
	)
	_expect(final_overlap_x >= 0.65 and final_overlap_z >= 0.65,
		"third step and high platform provide broad two-axis landing overlap, not corner contact")
	_expect(absf(ordinary_steps[2].global_position.x - target_platform.global_position.x) <= 0.25,
		"final ordinary-route landing is aligned straight ahead instead of diagonally across platform corners")
	_expect(absf(ordinary_steps[2].global_position.z - target_platform.global_position.z) <= 2.5,
		"final ordinary-route landing remains a short, readable forward jump")
	var ordinary_max_jump_height := motor.jump_velocity * motor.jump_velocity / (2.0 * motor.gravity)
	var ordinary_max_air_time := 2.0 * motor.jump_velocity / motor.gravity
	_expect(ordinary_max_jump_height > 0.7,
		"ordinary route's repeated 0.7m rises fit inside the motor's physical jump height")
	_expect(ordinary_max_air_time > 0.0,
		"ordinary route relies on the shared finite jump arc rather than a route-specific movement override")
	for index in range(ordinary_targets.size()):
		var source_shape := ordinary_sources[index].get_node("CollisionShape3D").shape as BoxShape3D
		var target_shape := ordinary_targets[index].get_node("CollisionShape3D").shape as BoxShape3D
		var source_top := ordinary_sources[index].global_position.y + source_shape.size.y * 0.5
		var target_top := ordinary_targets[index].global_position.y + target_shape.size.y * 0.5
		var expected_rise := 0.6 if index == ordinary_targets.size() - 1 else 0.7
		_expect(is_equal_approx(target_top - source_top, expected_rise),
			"ordinary route segment %d uses its authored %.1fm rise" % [index + 1, expected_rise])
		if index > 0:
			var horizontal_gap := Vector2(
				ordinary_targets[index].global_position.x - ordinary_sources[index].global_position.x,
				ordinary_targets[index].global_position.z - ordinary_sources[index].global_position.z
			).length()
			_expect(horizontal_gap < motor.move_speed * ordinary_max_air_time,
				"ordinary route segment %d stays within the shared jump's theoretical horizontal envelope" % (index + 1))
	var bounce_surface := scene.get_node("World/BounceSurface") as BounceSurface
	var mushroom_cap := scene.get_node("World/MushroomCap") as StaticBody3D
	var mushroom_shape := mushroom_cap.get_node("CollisionShape3D").shape as CylinderShape3D
	var mushroom_top := mushroom_cap.global_position.y + mushroom_shape.height * 0.5
	var bounce_peak_height := bounce_surface.bounce_impulse.y * bounce_surface.bounce_impulse.y / (2.0 * motor.gravity)
	_expect(bounce_surface.bounce_impulse.y > motor.jump_velocity,
		"expression route uses a visibly stronger contact-gated bounce than an ordinary jump")
	_expect(bounce_peak_height > target_platform.global_position.y + 0.3 - mushroom_top,
		"expression route's committed bounce has vertical headroom to reach the shared high platform")
	_expect(Vector2(
			target_platform.global_position.x - mushroom_cap.global_position.x,
			target_platform.global_position.z - mushroom_cap.global_position.z
		).length() > 4.0,
		"expression route trades fewer jumps for a longer single powered crossing")
	var adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	var camera := scene.get_node("Player/CameraRig/CameraController") as CameraController
	var flow := scene.get_node("PlaygroundFlow") as ResonancePlaygroundFlow
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var resolver := scene.get_node("TargetResolver") as TargetResolver
	var world_interaction := scene.get_node("WorldInteraction") as WorldInteraction
	var completion := scene.get_node("World/CompletionZone") as CompletionZone
	_expect(is_instance_valid(camera),
		"playground uses the independently rotatable shared camera controller")
	_expect(is_instance_valid(scene.get_node_or_null("InputSystem/InputAdapter"))
		and is_instance_valid(scene.get_node_or_null("InputSystem/InputRouter"))
		and is_instance_valid(scene.get_node_or_null("PlayerInputBridge")),
		"playground routes touch and desktop input through the shared intent pipeline")
	_expect(scene.get_node_or_null("AXiao") == null
		and scene.get_node_or_null("LevelFlow") == null
		and scene.get_node_or_null("SaveRepository") == null,
		"playground does not import chapter companion or persistent chapter progression")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT, "seed starts dormant")
	_expect(resolver._registered.has(&"resonance_seed_playground"), "seed registers as an expression target")
	_expect(not completion.is_completed(), "completion starts inactive")
	_expect(not flow.is_completed(), "playground flow starts incomplete")
	var initial_seed_angle := camera.get_aim_forward().angle_to(
		(seed.global_position - camera.global_position).normalized()
	)
	_expect(initial_seed_angle <= deg_to_rad(world_interaction.pulse_max_angle_degrees),
		"the seed is already inside the expression aim cone from the authored first camera view")
	var route_entry_marker := scene.get_node_or_null("World/AlternateRouteEntryMarker") as Node3D
	_expect(is_instance_valid(route_entry_marker)
		and route_entry_marker.get_node_or_null("Post") is MeshInstance3D
		and route_entry_marker.get_node_or_null("Beacon") is MeshInstance3D,
		"ordinary route has a nearby visual entry marker at the start island")
	if is_instance_valid(route_entry_marker):
		_expect(route_entry_marker.get_child_count() == 2,
			"ordinary route entry marker is visual-only with no collision or gameplay nodes")
		var entry_beacon := route_entry_marker.get_node("Beacon") as MeshInstance3D
		var initial_entry_marker_angle := camera.get_aim_forward().angle_to(
			(entry_beacon.global_position - camera.global_position).normalized()
		)
		_expect(initial_entry_marker_angle <= deg_to_rad(45.0),
			"the nearby alternate-route entry marker is inside the initial camera view cone")
		var initial_entry_marker_screen_right := camera.get_flat_right().dot(
			(entry_beacon.global_position - camera.global_position).normalized()
		)
		_expect(initial_entry_marker_screen_right > 0.0,
			"the ordinary route entry marker appears on the screen-right side of the initial camera view")
	var initial_status := scene.get_node("HUD/Status") as Label
	var replay_button := scene.get_node("HUD/Replay") as Button
	_expect(initial_status.text.contains("欢笑") and initial_status.text.contains("右侧踏台"),
		"first-time guidance communicates both the expression route and the ordinary alternate route")
	_expect(not replay_button.visible,
		"replay remains hidden until the player genuinely completes the challenge")

	var grounded_after_spawn := false
	for _index in range(30):
		await physics_frame
		if motor.get_snapshot().grounded and player.is_on_floor():
			grounded_after_spawn = true
			break
	_expect(grounded_after_spawn, "player physically settles onto the authored start floor")
	if grounded_after_spawn:
		var fall_activation_started := seed.receive_expression(&"fall-recovery-test", &"laugh")
		_expect(fall_activation_started and seed.get_state() == ResonanceSeed.State.LAUNCHED,
			"fall recovery setup starts with a genuinely active seed")
		player.global_position.y = -9.0
		await _wait_frames(3)
		_expect(player.global_position.distance_to(scene.get_node("Spawn").global_position) < 0.2,
			"falling below the recovery boundary returns the player to the authored spawn")
		_expect(seed.get_state() == ResonanceSeed.State.DORMANT,
			"fall recovery clears an active seed back to dormant state")
		_expect(initial_status.text.contains("没踩稳") and initial_status.text.contains("掉下去了"),
			"fall recovery explains the failure instead of silently restarting")
		await _run_alternate_route_traversal(scene, player, motor, flow, seed)

	replay_button.emit_signal("pressed")
	_expect(initial_status.text.contains("重新开始")
		and not initial_status.text.contains("掉下去了"),
		"manual replay button uses neutral feedback rather than mislabeling player intent as failure")
	for _index in range(3):
		await physics_frame
	_expect(player.global_position.distance_to(scene.get_node("Spawn").global_position) < 0.2,
		"replay restores the authored spawn through CharacterMotor reset")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT,
		"replay resets the seed without fabricating a launch")
	_expect(not completion.is_completed() and not flow.is_completed(),
		"replay clears completion state")
	await _run_seed_route(scene, player, motor, flow, seed)
	replay_button.emit_signal("pressed")
	_expect(adapter._input_enabled, "the visible replay button restores gameplay input after completion")
	_expect(not flow.is_completed() and not replay_button.visible,
		"the replay button clears completion and hides itself")
	_expect(player.global_position.distance_to(scene.get_node("Spawn").global_position) < 0.2,
		"the replay button returns the player to the authored spawn")

	scene.queue_free()
	await process_frame
	_finish()


func _run_alternate_route_traversal(
	scene: Node3D,
	player: CharacterBody3D,
	motor: CharacterMotor,
	flow: ResonancePlaygroundFlow,
	seed: ResonanceSeed
) -> void:
	var ground := scene.get_node("World/Ground") as StaticBody3D
	var steps: Array[StaticBody3D] = [
		scene.get_node("World/AlternateRoute/Step01") as StaticBody3D,
		scene.get_node("World/AlternateRoute/Step02") as StaticBody3D,
		scene.get_node("World/AlternateRoute/Step03") as StaticBody3D,
	]
	var high_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	var targets: Array[StaticBody3D] = [steps[0], steps[1], steps[2], high_platform]
	var sources: Array[StaticBody3D] = [ground, steps[0], steps[1], steps[2]]

	await _drive_to_support_point(motor, player, Vector3(4.0, 0.0, 4.0))
	var approach := motor.get_snapshot()
	_expect(approach.grounded and approach.floor_collider_id == ground.get_instance_id(),
		"ordinary route begins from a real supported position on the start platform")

	var sequence := 700
	for index in range(targets.size()):
		var source := sources[index]
		var target := targets[index]
		var source_center := source.global_position
		var target_center := target.global_position
		var direction_origin := player.global_position if index == 0 else source_center
		var direction := Vector3(target_center.x - direction_origin.x, 0.0, target_center.z - direction_origin.z).normalized()
		if index > 0:
			var launch_position := source_center - direction * 0.55
			await _drive_to_support_point(motor, player, launch_position)
		motor.set_move_direction(direction)
		await _wait_frames(8 if index > 0 else 12)
		var launch_snapshot := motor.get_snapshot()
		_expect(launch_snapshot.grounded and launch_snapshot.floor_collider_id == source.get_instance_id(),
			"ordinary route segment %d builds speed on its intended source support" % (index + 1))
		sequence += 1
		_expect(motor.request_jump(sequence),
			"ordinary route segment %d issues a real CharacterMotor jump" % (index + 1))

		var left_ground := false
		var landed_on_target := false
		for tick in range(90):
			var remaining := Vector2(
				target_center.x - player.global_position.x,
				target_center.z - player.global_position.z
			).length()
			if remaining > 0.45:
				motor.set_move_direction(direction)
			else:
				motor.stop_horizontal_motion()
			await physics_frame
			var snapshot := motor.get_snapshot()
			if not snapshot.grounded:
				left_ground = true
			elif left_ground:
				landed_on_target = snapshot.floor_collider_id == target.get_instance_id()
				break
		_expect(left_ground, "ordinary route segment %d leaves the source through physics" % (index + 1))
		_expect(landed_on_target,
			"ordinary route segment %d lands on its intended physical collider" % (index + 1))
		motor.stop_horizontal_motion()
		await _wait_frames(8)
		var settled := motor.get_snapshot()
		_expect(settled.grounded and settled.floor_collider_id == target.get_instance_id(),
			"ordinary route segment %d confirms stable support after landing" % (index + 1))
		if not landed_on_target:
			return

	# The final landing may occur near the platform edge; walk to its center so
	# CompletionZone must still verify the same physical top surface and stability.
	await _drive_to_support_point(motor, player, Vector3(high_platform.global_position.x, 0.0, high_platform.global_position.z))
	await _wait_frames(24)
	_expect(flow.is_completed(),
		"physical alternate route completes through the shared stable-top CompletionZone")
	var status := scene.get_node("HUD/Status") as Label
	var route_replay_button := scene.get_node("HUD/Replay") as Button
	var route_adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	_expect(status.text.contains("抵达高台") and status.text.contains("世界发生了变化"),
		"ordinary-route completion presents the authored achievement feedback")
	_expect(route_replay_button.visible,
		"ordinary-route completion reveals the replay button only after success")
	_expect(not route_adapter._input_enabled,
		"ordinary-route completion cancels active input ownership and disables gameplay input")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT,
		"ordinary route reaches the goal without activating the resonance seed")


func _run_seed_route(
	scene: Node3D,
	player: CharacterBody3D,
	motor: CharacterMotor,
	flow: ResonancePlaygroundFlow,
	seed: ResonanceSeed
) -> void:
	var expression := scene.get_node("ExpressionSystem") as ExpressionSystem
	var begin := InputIntent.new(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.BEGIN,
		Vector2.ZERO,
		3000,
		InputIntent.Source.TOUCH,
		0,
		903,
		Time.get_ticks_usec()
	)
	expression.handle_expression_intent(begin, "player")
	await _wait_frames(2)
	var finish := InputIntent.new(
		InputIntent.Action.EXPRESSION,
		InputIntent.Phase.END,
		Vector2.ZERO,
		3001,
		InputIntent.Source.TOUCH,
		0,
		903,
		Time.get_ticks_usec()
	)
	expression.handle_expression_intent(finish, "player")

	var seed_ready := false
	for _tick in range(180):
		await physics_frame
		if seed.get_state() == ResonanceSeed.State.BOUNCE_READY:
			seed_ready = true
			break
	_expect(seed_ready, "real camera-directed laugh activates the seed and confirms its stable landing")
	if not seed_ready:
		return

	await _drive_to_support_point(motor, player, Vector3(-1.5, 0.0, 1.5))
	var ground := scene.get_node("World/Ground") as StaticBody3D
	_expect(motor.get_snapshot().grounded
		and motor.get_snapshot().floor_collider_id == ground.get_instance_id(),
		"seed route approaches the mushroom from the actual start island")

	var mushroom := scene.get_node("World/MushroomCap") as StaticBody3D
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	_expect(motor.request_jump(3100), "player requests a real jump onto the mushroom cap")
	var left_ground := false
	var landed_on_cap := false
	for _tick in range(90):
		var cap_distance := Vector2(
			mushroom.global_position.x - player.global_position.x,
			mushroom.global_position.z - player.global_position.z
		).length()
		if cap_distance > 0.35:
			motor.set_move_direction(Vector3(mushroom.global_position.x - player.global_position.x, 0.0, mushroom.global_position.z - player.global_position.z).normalized())
		else:
			motor.stop_horizontal_motion()
		await physics_frame
		var snapshot := motor.get_snapshot()
		if not snapshot.grounded:
			left_ground = true
		elif left_ground:
			landed_on_cap = snapshot.floor_collider_id == mushroom.get_instance_id()
			break
	_expect(left_ground and landed_on_cap,
		"player physically jumps from the start island and lands on the mushroom cap")
	motor.stop_horizontal_motion()

	var bounced := false
	for _tick in range(20):
		await physics_frame
		if seed.get_state() == ResonanceSeed.State.COOLDOWN:
			bounced = true
			break
	_expect(bounced, "top-contact gate commits exactly one seed bounce after the real landing")
	if not bounced:
		return
	_expect(player.velocity.y > 8.0, "accepted bounce impulse is applied by CharacterMotor")

	var high_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	var target := Vector2(high_platform.global_position.x, high_platform.global_position.z)
	var landed_on_high := false
	var left_cap := false
	for _tick in range(120):
		var remaining := Vector2(player.global_position.x, player.global_position.z).distance_to(target)
		if remaining > 0.4:
			motor.set_move_direction(Vector3(target.x - player.global_position.x, 0.0, target.y - player.global_position.z).normalized())
		else:
			motor.stop_horizontal_motion()
		await physics_frame
		var snapshot := motor.get_snapshot()
		if not snapshot.grounded:
			left_cap = true
		elif left_cap:
			landed_on_high = snapshot.floor_collider_id == high_platform.get_instance_id()
			break
	_expect(landed_on_high, "seed bounce route lands on the intended high-platform collider")
	motor.stop_horizontal_motion()
	await _wait_frames(24)
	_expect(flow.is_completed(), "seed route completes through the same stable-top CompletionZone")
	var status := scene.get_node("HUD/Status") as Label
	var route_replay_button := scene.get_node("HUD/Replay") as Button
	var route_adapter := scene.get_node("InputSystem/InputAdapter") as InputAdapter
	_expect(status.text.contains("抵达高台") and status.text.contains("世界发生了变化"),
		"resonance-route completion presents the authored achievement feedback")
	_expect(route_replay_button.visible,
		"resonance-route completion reveals the replay button only after success")
	_expect(not route_adapter._input_enabled,
		"resonance-route completion cancels active input ownership and disables gameplay input")


func _drive_to_support_point(
	motor: CharacterMotor,
	player: CharacterBody3D,
	target: Vector3
) -> void:
	for _tick in range(120):
		var offset := Vector3(target.x - player.global_position.x, 0.0, target.z - player.global_position.z)
		if offset.length() > 0.18:
			motor.set_move_direction(offset.normalized())
		else:
			motor.stop_horizontal_motion()
		await physics_frame
		if offset.length() <= 0.18 and motor.get_snapshot().grounded:
			break
	motor.stop_horizontal_motion()
	await _wait_frames(6)


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Resonance playground tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
