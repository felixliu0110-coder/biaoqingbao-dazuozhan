extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(915, 412)
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "first encounter loads with its optional physical route")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://first_encounter_alternate_route_validation.json"
	save_repository.delete_snapshot()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame

	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	var route := scene.get_node_or_null("World/AlternateRoute") as Node3D
	var high_platform := scene.get_node("World/HighPlatform") as StaticBody3D
	_expect(is_instance_valid(motor), "alternate route uses the shared authoritative CharacterMotor")
	_expect(is_instance_valid(route), "the first encounter exposes a separate ascending stone route")
	_expect(is_instance_valid(seed) and seed.get_state() == ResonanceSeed.State.DORMANT,
		"the alternate route can be evaluated before activating the resonance seed")
	_expect(not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED),
		"the alternate route does not fabricate or require the seed activation milestone")

	if is_instance_valid(route) and is_instance_valid(motor) and is_instance_valid(high_platform):
		var targets: Array[StaticBody3D] = []
		for step_name in [&"Step01", &"Step02", &"Step03"]:
			var step := route.get_node_or_null(NodePath(String(step_name))) as StaticBody3D
			_expect(is_instance_valid(step), "alternate route contains %s" % String(step_name))
			if not is_instance_valid(step):
				continue
			var collision := step.get_node_or_null("CollisionShape3D") as CollisionShape3D
			var visual := step.get_node_or_null("MeshInstance3D") as MeshInstance3D
			_expect(is_instance_valid(collision) and collision.shape is BoxShape3D,
				"%s has a real box collision surface" % String(step_name))
			_expect(is_instance_valid(visual) and visual.mesh is BoxMesh and visual.visible,
				"%s has visible matching graybox geometry" % String(step_name))
			if is_instance_valid(collision) and collision.shape is BoxShape3D and is_instance_valid(visual) and visual.mesh is BoxMesh:
				var shape := collision.shape as BoxShape3D
				var mesh := visual.mesh as BoxMesh
				_expect(shape.size.is_equal_approx(mesh.size),
					"%s visual footprint matches its physical support" % String(step_name))
				_expect(is_equal_approx(shape.size.y, 0.7),
					"%s keeps the authored 0.7m rise interval" % String(step_name))
			targets.append(step)

		if targets.size() == 3:
			var previous_center := Vector3(4.0, 0.0, 3.5)
			var previous_top := 0.0
			var ordered_targets: Array[StaticBody3D] = [targets[0], targets[1], targets[2], high_platform]
			for index in range(ordered_targets.size()):
				var target := ordered_targets[index]
				var target_top := target.global_position.y
				if index < 3:
					var target_shape := (target.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
					target_top += target_shape.size.y * 0.5
				else:
					var high_shape := (high_platform.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
					target_top += high_shape.size.y * 0.5
				var center_distance := Vector2(
					target.global_position.x - previous_center.x,
					target.global_position.z - previous_center.z
				).length()
				# Each raised step has a 0.5m run-up allowance. The first jump starts
				# from the open ground approach and does not need that allowance.
				var required_distance := center_distance if index == 0 else maxf(0.0, center_distance - 0.5)
				var rise := target_top - previous_top
				var discriminant := motor.jump_velocity * motor.jump_velocity - 2.0 * motor.gravity * rise
				_expect(discriminant >= 0.0, "jump %d has a physically reachable vertical rise" % (index + 1))
				var conservative_range := 0.0
				if discriminant >= 0.0:
					var flight_time := (motor.jump_velocity + sqrt(discriminant)) / motor.gravity
					var acceleration_time := motor.move_speed / motor.ground_acceleration
					if flight_time > acceleration_time:
						conservative_range = motor.move_speed * flight_time - motor.move_speed * motor.move_speed / (2.0 * motor.ground_acceleration)
					else:
						conservative_range = 0.5 * motor.ground_acceleration * flight_time * flight_time
					_expect(required_distance <= conservative_range,
						"jump %d fits the current movement and jump envelope (%.2fm <= %.2fm)" % [index + 1, required_distance, conservative_range])
				previous_center = target.global_position
				previous_top = target_top

		var completion_zone := scene.get_node("World/CompletionZone") as CompletionZone
		if targets.size() == 3:
			_expect(_platform_overlap_on_both_axes(targets[1], targets[2], 0.45),
				"third and fourth route landings overlap across both horizontal axes")
			_expect(_platform_overlap_on_both_axes(targets[2], high_platform, 0.35),
				"fourth route landing and final high platform provide a broad two-axis landing overlap")
		_expect(completion_zone.valid_floor_body_path == NodePath("../HighPlatform"),
			"both routes converge on the same authoritative completion platform")

		if targets.size() == 3:
			await _run_physical_traversal(scene, motor, targets, high_platform, seed, level_flow)

	scene.queue_free()
	await process_frame
	_finish()



func _run_physical_traversal(
	scene: Node3D,
	motor: CharacterMotor,
	steps: Array[StaticBody3D],
	high_platform: StaticBody3D,
	seed: ResonanceSeed,
	level_flow: LevelFlow
) -> void:
	var player := scene.get_node("Player") as CharacterBody3D
	var ground := scene.get_node("World/Ground") as StaticBody3D
	var route_targets: Array[StaticBody3D] = [steps[0], steps[1], steps[2], high_platform]
	var route_sources: Array[StaticBody3D] = [ground, steps[0], steps[1], steps[2]]
	# Test setup places the character at the open approach. Every subsequent
	# platform transition is performed by CharacterMotor and move_and_slide().
	# Begin at the authored spawn and walk to the open approach. Do not teleport
	# the body: this verifies the same contact acquisition used during play.
	# The authored spawn is 0.35m above the ground because of the capsule's
	# half-height. Let gravity and move_and_slide establish real contact instead
	# of assuming a fixed number of frames is enough.
	var initial_snapshot := motor.get_snapshot()
	var spawn_settled := false
	for _tick in range(30):
		await physics_frame
		initial_snapshot = motor.get_snapshot()
		if initial_snapshot.grounded:
			spawn_settled = true
			break
	_expect(spawn_settled,
		"physical route traversal settles onto the ground from the authored spawn")
	await _drive_to_support_point(motor, player, Vector3(4.0, 0.0, 6.0))
	var approach_snapshot := motor.get_snapshot()
	_expect(approach_snapshot.grounded and approach_snapshot.floor_collider_id == ground.get_instance_id(),
		"walking to the open approach confirms the real ground collider")

	var sequence := 100
	for index in range(route_targets.size()):
		var source := route_sources[index]
		var target := route_targets[index]
		var source_top := _platform_top(source)
		var target_top := _platform_top(target)
		var source_center := source.global_position
		var target_center := target.global_position
		var direction_origin := player.global_position if index == 0 else source_center
		var direction := Vector3(target_center.x - direction_origin.x, 0.0, target_center.z - direction_origin.z).normalized()
		var launch_position := Vector3(source_center.x, source_top + 0.95, source_center.z)
		if index > 0:
			# Start near the rear half of the source platform, then build speed
			# across its top instead of jumping from a stationary center point.
			launch_position -= direction * 0.55
			await _drive_to_support_point(motor, player, launch_position)
		else:
			# The ground approach is open; the player has room to build speed.
			launch_position = player.global_position

		motor.set_move_direction(direction)
		await _wait_physics_frames(12 if index == 0 else 8)
		var launch_snapshot := motor.get_snapshot()
		_expect(launch_snapshot.grounded and launch_snapshot.floor_collider_id == source.get_instance_id(),
			"physical route segment %d builds its run-up while supported by the expected surface" % (index + 1))
		print("ALT_ROUTE_LAUNCH segment=%d position=%s velocity=%s floor=%d" % [
			index + 1, player.global_position, player.velocity, launch_snapshot.floor_collider_id
		])

		sequence += 1
		_expect(motor.request_jump(sequence), "physical route segment %d accepts a real jump request" % (index + 1))
		var left_ground := false
		var landed_on_target := false
		var target_point := Vector2(target_center.x, target_center.z)
		for tick in range(90):
			var remaining := Vector2(player.global_position.x, player.global_position.z).distance_to(target_point)
			if remaining > 0.48:
				motor.set_move_direction(direction)
			else:
				motor.stop_horizontal_motion()
			await physics_frame
			var current := motor.get_snapshot()
			if tick % 6 == 0:
				print("ALT_ROUTE_TRACE segment=%d tick=%d position=%s velocity=%s grounded=%s floor=%d" % [
					index + 1, tick, player.global_position, player.velocity, current.grounded, current.floor_collider_id
				])
			if not current.grounded:
				left_ground = true
			elif left_ground:
				landed_on_target = current.floor_collider_id == target.get_instance_id()
				break
		_expect(left_ground, "physical route segment %d leaves its source through the jump impulse" % (index + 1))
		_expect(landed_on_target,
			"physical route segment %d lands on the intended collider (rise %.2fm)" % [index + 1, target_top - source_top])
		motor.stop_horizontal_motion()
		await _wait_physics_frames(8)
		var settled := motor.get_snapshot()
		_expect(settled.grounded and settled.floor_collider_id == target.get_instance_id(),
			"physical route segment %d settles with the target as confirmed floor support" % (index + 1))
		if not landed_on_target:
			break

	await _wait_physics_frames(24)
	_expect(level_flow.is_level_completed(),
		"physically traversing the stone route reaches the shared level completion state")
	_expect(seed.get_state() == ResonanceSeed.State.DORMANT,
		"physical alternate-route traversal leaves the resonance seed dormant")
	_expect(not level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED),
		"physical alternate-route traversal does not grant the seed activation milestone")


func _platform_overlap_on_both_axes(first: StaticBody3D, second: StaticBody3D, minimum: float) -> bool:
	var first_shape := (first.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var second_shape := (second.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var overlap_x := (first_shape.size.x + second_shape.size.x) * 0.5 - absf(first.global_position.x - second.global_position.x)
	var overlap_z := (first_shape.size.z + second_shape.size.z) * 0.5 - absf(first.global_position.z - second.global_position.z)
	return overlap_x >= minimum and overlap_z >= minimum


func _drive_to_support_point(
	motor: CharacterMotor,
	player: CharacterBody3D,
	target: Vector3
) -> void:
	for tick in range(90):
		var offset := Vector3(target.x - player.global_position.x, 0.0, target.z - player.global_position.z)
		if offset.length() > 0.22:
			motor.set_move_direction(offset.normalized())
		else:
			motor.stop_horizontal_motion()
		await physics_frame
		if offset.length() <= 0.22 and motor.get_snapshot().grounded:
			break
	motor.stop_horizontal_motion()
	await _wait_physics_frames(8)


func _platform_top(platform: StaticBody3D) -> float:
	var collision := platform.get_node("CollisionShape3D") as CollisionShape3D
	var shape := collision.shape as BoxShape3D
	return platform.global_position.y + shape.size.y * 0.5


func _wait_physics_frames(count: int) -> void:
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
	print("First encounter alternate route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
