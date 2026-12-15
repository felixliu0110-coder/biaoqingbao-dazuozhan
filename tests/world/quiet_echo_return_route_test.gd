extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("QUIET_RETURN_STAGE: create host")
	var host := Node3D.new()
	root.add_child(host)
	var ground := StaticBody3D.new()
	ground.name = "GroundMarker"
	ground.position = Vector3(0.0, -0.04, 0.0)
	_add_ground_patch(ground, "West", Vector3(-3.6, 0.0, 0.0), Vector3(4.8, 0.08, 16.0))
	_add_ground_patch(ground, "East", Vector3(3.75, 0.0, 0.0), Vector3(4.5, 0.08, 16.0))
	_add_ground_patch(ground, "North", Vector3(0.15, 0.0, 1.9), Vector3(2.7, 0.08, 12.2))
	_add_ground_patch(ground, "South", Vector3(0.15, 0.0, -7.05), Vector3(2.7, 0.08, 1.9))
	host.add_child(ground)

	var pod := Node3D.new()
	pod.name = "QuietSeedPod"
	pod.position = Vector3(-4.55, 0.0, -4.65)
	host.add_child(pod)

	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = pod.position + Vector3(0.0, 0.9, 0.0)
	player.collision_layer = 1
	player.collision_mask = 1
	var player_collision := CollisionShape3D.new()
	player_collision.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	player_collision.shape = capsule
	player.add_child(player_collision)
	host.add_child(player)

	var expressions := ExpressionSystem.new()
	expressions.name = "ExpressionSystem"
	host.add_child(expressions)
	var flow := LevelFlow.new()
	flow.name = "LevelFlow"
	host.add_child(flow)
	var echo := EchoForestEncounter.new()
	echo.name = "EchoEncounter"
	host.add_child(echo)

	var route := QuietEchoReturnRoute.new()
	route.name = "QuietReturnRoute"
	route.player_path = NodePath("../Player")
	route.expression_system_path = NodePath("../ExpressionSystem")
	route.level_flow_path = NodePath("../LevelFlow")
	route.anchor_path = NodePath("../GroundMarker")
	route.pod_path = NodePath("../QuietSeedPod")
	route.rhythm_source_path = NodePath("../EchoEncounter")
	host.add_child(route)
	await process_frame

	print("QUIET_RETURN_STAGE: prepare prerequisites")
	flow.confirm_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED)
	flow.confirm_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
	var grounded_at_seed := false
	for _tick in 90:
		player.velocity.y -= 9.8 / 60.0
		player.move_and_slide()
		await physics_frame
		if player.is_on_floor():
			grounded_at_seed = true
			break
	print("QUIET_RETURN_STAGE: grounded at seed pod")
	_expect(grounded_at_seed, "the player is physically grounded beside the remembered seed pod")
	if not grounded_at_seed:
		host.queue_free()
		await process_frame
		_finish()
		return

	print("QUIET_RETURN_STAGE: reject wrong beat")
	echo._ambient_elapsed = 0.0
	expressions.pulse_released.emit(&"laugh:wrong-beat", &"laugh", 1, "player")
	_expect(not route.is_revealed(), "the route stays hidden when the laugh lands during the false rhythm's active swing")
	var gap_query := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.0, -5.15), Vector3(0.0, -0.2, -5.15))
	gap_query.exclude = [player.get_rid()]
	gap_query.collision_mask = player.collision_mask
	_expect(player.get_world_3d().direct_space_state.intersect_ray(gap_query).is_empty(), "the remembered route spans a real gap with no hidden ground collider")
	print("QUIET_RETURN_STAGE: reveal on pause")
	echo._ambient_elapsed = PI / (2.0 * 2.3)
	expressions.pulse_released.emit(&"laugh:remembered-pause", &"laugh", 2, "player")
	await create_timer(0.02).timeout
	_expect(route.is_revealed(), "the shared seed and connected misread insight reveal the route only during the false rhythm pause")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_REVEALED_QUIET_ECHO_RETURN_PATH), "revealing the route is saved as a distinct confirmed discovery")
	var bridge := route.get_node_or_null("QuietReturnBridge") as StaticBody3D
	var shelf := route.get_node_or_null("QuietReturnShelf") as StaticBody3D
	_expect(is_instance_valid(bridge) and is_instance_valid(shelf), "the route creates both physical platform bodies")
	if not is_instance_valid(bridge) or not is_instance_valid(shelf):
		host.queue_free()
		await process_frame
		quit(1)
		return
	_expect(bridge.visible and shelf.visible, "the revealed bridge and destination shelf become visible together")
	# Probe the bridge-only span: x=0 overlaps both bridge and shelf, so the
	# ray may legitimately return either collider depending on broadphase order.
	var revealed_gap_query := PhysicsRayQueryParameters3D.create(Vector3(-0.6, 1.0, -5.15), Vector3(-0.6, -0.2, -5.15))
	revealed_gap_query.exclude = [player.get_rid()]
	revealed_gap_query.collision_mask = player.collision_mask
	var revealed_gap_hit := player.get_world_3d().direct_space_state.intersect_ray(revealed_gap_query)
	_expect(not revealed_gap_hit.is_empty() and revealed_gap_hit.get("collider") == bridge, "revealing the route fills the gap with the actual bridge collider")
	var bridge_collision := bridge.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var shelf_collision := shelf.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_expect(is_instance_valid(bridge_collision) and is_instance_valid(shelf_collision), "both route platforms expose stable collision nodes")
	await create_timer(0.02).timeout
	_expect(is_instance_valid(bridge_collision) and is_instance_valid(shelf_collision) and not bridge_collision.disabled and not shelf_collision.disabled, "both revealed platforms gain real collision, not visuals alone")

	print("QUIET_RETURN_STAGE: restore route")
	var saved := flow.get_progress_snapshot()
	flow.restore_from_snapshot(saved)
	await create_timer(0.02).timeout
	_expect(route.is_revealed() and bridge.visible and shelf.visible, "the physical return route is reconstructed after progress restoration")
	_expect(not route.is_found(), "revealing the route does not pretend the player has reached its destination")

	print("QUIET_RETURN_STAGE: walk across the revealed root bridge")
	player.velocity = Vector3.ZERO
	var reached_shelf := false
	for _tick in 240:
		player.velocity.x = 2.8
		player.velocity.y -= 9.8 / 60.0
		player.move_and_slide()
		await physics_frame
		await process_frame
		if route.is_found():
			reached_shelf = true
			break
	_expect(player.is_on_floor(), "the player remains physically supported while crossing the fissure")
	_expect(reached_shelf, "the player reaches the destination shelf before the bounded traversal ends")
	var final_ray_from := player.global_position + Vector3.DOWN * 0.68
	var final_query := PhysicsRayQueryParameters3D.create(final_ray_from, final_ray_from + Vector3.DOWN * 0.4)
	final_query.exclude = [player.get_rid(), bridge.get_rid(), ground.get_rid()]
	final_query.collision_mask = player.collision_mask
	var final_hit := player.get_world_3d().direct_space_state.intersect_ray(final_query)
	print("QUIET_RETURN_DEBUG: position=%s velocity=%s floor=%s hit=%s shelf=%s" % [player.global_position, player.velocity, player.is_on_floor(), final_hit.get("collider").name if not final_hit.is_empty() else "none", shelf.global_position])
	_expect(not final_hit.is_empty() and final_hit.get("collider") == shelf, "the player reaches the far shelf through its real collision surface")
	_expect(route.is_found(), "walking from the west bank across the bridge to the destination shelf confirms the discovery")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_RETURN_PATH), "the physically reached shelf is persisted separately from route revelation")

	print("QUIET_RETURN_STAGE: cleanup")
	host.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("Quiet echo return route tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _add_ground_patch(parent: StaticBody3D, patch_name: String, offset: Vector3, dimensions: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.name = "%sCollision" % patch_name
	collision.position = offset
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	parent.add_child(collision)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
