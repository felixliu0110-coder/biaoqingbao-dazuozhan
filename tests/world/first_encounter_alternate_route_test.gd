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
		_expect(completion_zone.valid_floor_body_path == NodePath("../HighPlatform"),
			"both routes converge on the same authoritative completion platform")

	scene.queue_free()
	await process_frame
	_finish()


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
