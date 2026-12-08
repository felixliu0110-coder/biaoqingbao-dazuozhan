extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(packed != null, "the production first-encounter scene exists")
	if packed == null:
		_finish()
		return

	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	var player := game.get_node("Player") as CharacterBody3D
	var flow := game.get_node("LevelFlow") as LevelFlow
	var expressions := game.get_node("ExpressionSystem") as ExpressionSystem
	var route := game.get_node("World/VillageToAncientTreePath") as Chapter01RootOverlook
	var seed := game.get_node("World/RootOverlookEchoSeed") as RootOverlookEchoSeed
	_expect(is_instance_valid(player), "the production player is present")
	_expect(is_instance_valid(seed), "the root echo seed is mounted in the playable world")
	if not is_instance_valid(player) or not is_instance_valid(flow) or not is_instance_valid(expressions) or not is_instance_valid(route) or not is_instance_valid(seed):
		_finish()
		return

	flow.restore_from_snapshot(ProgressSnapshot.new())
	await process_frame
	var branch := route.get_node("RootOverlookBranch")
	var platforms := branch.get_children()
	_expect(not route.is_unlocked(), "the overlook stays closed before the root-heart answer")
	for platform in platforms:
		_expect((platform.get_node("CollisionShape3D") as CollisionShape3D).disabled, "each branch platform starts without collision")

	flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
	await process_frame
	_expect(not route.is_unlocked(), "answering the heart alone does not unlock the discovered branch")
	flow.confirm_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	await process_frame
	_expect(route.is_unlocked(), "the branch requires both a heart answer and the learned interruption")
	for platform in platforms:
		_expect(not (platform.get_node("CollisionShape3D") as CollisionShape3D).disabled, "the learned branch enables real platform collision")
		_expect((platform.get_node("MeshInstance3D") as MeshInstance3D).visible, "the learned branch reveals each platform mesh")

	var lookout := branch.get_node("RootLookout") as StaticBody3D
	var physics_player := CharacterBody3D.new()
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.28
	capsule_shape.height = 1.3
	capsule.shape = capsule_shape
	physics_player.add_child(capsule)
	root.add_child(physics_player)
	physics_player.global_position = lookout.global_position + Vector3.UP * 2.0
	await physics_frame
	var landed_on_lookout := false
	for _tick in 90:
		physics_player.velocity = Vector3(0.0, -4.0, 0.0)
		physics_player.move_and_slide()
		if physics_player.is_on_floor():
			for collision_index in physics_player.get_slide_collision_count():
				if physics_player.get_slide_collision(collision_index).get_collider() == lookout:
					landed_on_lookout = true
					break
			break
		await physics_frame
	_expect(landed_on_lookout, "the revealed route supports a real CharacterBody3D landing on its lookout")

	player.velocity = Vector3.ZERO
	player.global_position = lookout.global_position + Vector3.UP * 1.0
	expressions.pulse_released.emit(&"root_overlook_test", &"laugh", 1)
	await process_frame
	await physics_frame
	_expect(seed.is_revealed(), "laughing from the physical lookout reveals the hidden root echo seed")
	_expect(not seed.is_collected(), "revealing the seed does not count as collecting it")

	# Enter through the real Area3D body signal using the actual player collider.
	player.velocity = Vector3.ZERO
	player.global_position = seed.global_position
	await physics_frame
	await physics_frame
	_expect(seed.is_collected(), "entering the seed's pickup Area3D with the player body collects it")
	_expect(flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED), "the root echo seed discovery is durable")

	var saved := flow.get_progress_snapshot()
	flow.restore_from_snapshot(saved)
	await process_frame
	_expect(not seed.is_revealed() and seed.is_collected(), "restoring a collected seed does not reveal it again")
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Root overlook tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
