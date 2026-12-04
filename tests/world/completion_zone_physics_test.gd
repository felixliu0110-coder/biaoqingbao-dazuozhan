extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _world: Node3D
var _player: CharacterBody3D
var _motor: CharacterMotor
var _zone: CompletionZone
var _high_platform: StaticBody3D
var _wrong_floor: StaticBody3D
var _completion_events: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_create_fixture()
	await _wait_physics_frames(20)

	_expect(_zone.is_player_center_over_top_surface(_player), "wrong-support probe is horizontally inside the valid top footprint")
	_expect(not _zone.is_valid_floor_collider(_wrong_floor), "completion zone rejects the wrong support collider")
	_expect(_zone.is_valid_floor_collider(_high_platform), "completion zone recognizes its configured high-platform collider")
	await _wait_physics_frames(15)
	_expect(not _zone.is_completed(), "standing on a different support body inside the footprint never completes the level")
	_expect(_completion_events == 0, "wrong support body emits no completion fact")

	# Move the decoy platform away and settle on the actual high platform.
	_wrong_floor.global_position = Vector3(6.0, 0.85, 0.0)
	_zone.reset_completion()
	_reset_player(Vector3(0.0, 1.1, 0.0))
	await _wait_physics_frames(2)
	_motor.set_move_direction(Vector3.RIGHT)
	await _wait_physics_frames(8)
	_expect(_motor.get_snapshot().grounded, "high-speed probe remains physically grounded on the real platform")
	_expect(not _zone.is_completed(), "high horizontal speed continually resets the completion stability window")
	_expect(_completion_events == 0, "high-speed sliding emits no completion fact")
	_motor.stop_horizontal_motion()
	await _wait_physics_frames(35)
	_expect(_zone.is_completed(), "stopping on the valid platform allows a fresh stable window to complete")
	_expect(_completion_events == 1, "valid stable contact emits exactly one completion fact")

	# Edge contact: the player may still stand on the wide collider, but its center is outside the authored footprint.
	_zone.reset_completion()
	_reset_player(Vector3(1.35, 1.1, 0.0))
	await _wait_physics_frames(20)
	_expect(not _zone.is_player_center_over_top_surface(_player), "edge probe places player center outside the valid top footprint")
	_expect(not _zone.is_completed(), "edge-only contact cannot complete the level")
	_expect(_completion_events == 1, "edge-only contact emits no additional completion fact")

	# An interrupted stability window must restart from zero after leaving the trigger.
	_zone.reset_completion()
	_reset_player(Vector3(0.0, 1.1, 0.0))
	await _wait_physics_frames(4)
	_expect(not _zone.is_completed(), "brief valid contact shorter than the stability threshold does not complete")
	_reset_player(Vector3(3.0, 1.1, 0.0))
	await _wait_physics_frames(3)
	_expect(not _zone.is_completed(), "leaving the completion area clears the unfinished stability window")
	_reset_player(Vector3(0.0, 1.1, 0.0))
	await _wait_physics_frames(4)
	_expect(not _zone.is_completed(), "re-entering cannot reuse stability ticks accumulated before leaving")
	await _wait_physics_frames(20)
	_expect(_zone.is_completed(), "re-entering and remaining stable for a full window completes normally")
	_expect(_completion_events == 2, "the second valid completion lifecycle emits one additional fact")

	print("")
	print("Completion zone physics tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _create_fixture() -> void:
	_world = Node3D.new()
	_world.name = "CompletionZonePhysicsWorld"

	_high_platform = _make_box_body(
		"HighPlatform",
		Vector3(0.0, 0.2, 0.0),
		Vector3(4.0, 0.4, 4.0)
	)
	_world.add_child(_high_platform)

	_wrong_floor = _make_box_body(
		"WrongFloor",
		Vector3(0.9, 0.85, 0.0),
		Vector3(0.8, 0.3, 0.8)
	)
	_world.add_child(_wrong_floor)

	var zone_shape := BoxShape3D.new()
	zone_shape.size = Vector3(3.4, 2.2, 3.4)
	var zone_collision := CollisionShape3D.new()
	zone_collision.shape = zone_shape
	_zone = CompletionZone.new()
	_zone.name = "CompletionZone"
	_zone.motor_path = NodePath("../Player/CharacterMotor")
	_zone.valid_floor_body_path = NodePath("../HighPlatform")
	_zone.top_surface_half_extents = Vector2(1.2, 1.2)
	_zone.required_stable_ticks = 10
	_world.add_child(_zone)
	_zone.position = Vector3(0.0, 0.8, 0.0)
	_zone.add_child(zone_collision)

	_player = CharacterBody3D.new()
	_player.name = "Player"
	_player.floor_snap_length = 0.2
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.35
	capsule_shape.height = 1.2
	var player_collision := CollisionShape3D.new()
	player_collision.shape = capsule_shape
	_player.add_child(player_collision)
	_world.add_child(_player)
	_player.position = Vector3(0.9, 1.6, 0.0)

	_motor = CharacterMotor.new()
	_motor.name = "CharacterMotor"
	_player.add_child(_motor)

	# Enter the tree only after all NodePaths and collision shapes are assembled.
	root.add_child(_world)
	_zone.player_reached_high_platform.connect(_on_player_reached_high_platform)


func _on_player_reached_high_platform(_player_body: CharacterBody3D) -> void:
	_completion_events += 1


func _make_box_body(body_name: String, body_position: Vector3, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = body_position
	var shape := BoxShape3D.new()
	shape.size = box_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body


func _reset_player(destination: Vector3) -> void:
	_motor.reset_motion(Transform3D(Basis.IDENTITY, destination))
	_motor.stop_horizontal_motion()


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
