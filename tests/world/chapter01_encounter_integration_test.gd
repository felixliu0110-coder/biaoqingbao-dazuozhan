extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter one main scene resource loads")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://chapter01_encounter_integration_validation.json"
	save_repository.delete_snapshot()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await physics_frame

	var player := scene.get_node("Player") as CharacterBody3D
	var motor := scene.get_node("Player/CharacterMotor") as CharacterMotor
	var resolver := scene.get_node("TetherTargetResolver") as TetherTargetResolver
	var tether := scene.get_node("TetherSessionController") as TetherSessionController
	var controls := scene.get_node("HUD/TouchControls") as TouchControls
	var level_flow := scene.get_node("LevelFlow") as LevelFlow
	var encounter := scene.get_node("World/Encounters/LittleTimidRootGorge/RouteEvidence/EncounterController") as LittleTimidEncounterController
	var bounds := scene.get_node("World/Encounters/LittleTimidRootGorge/RouteEvidence/EncounterBounds") as Area3D
	var recovery_trigger := scene.get_node("World/Encounters/LittleTimidRootGorge/RouteEvidence/MossRecoveryTrigger") as Area3D
	var host := scene.get_node("Chapter01EncounterHost") as Chapter01EncounterHost
	var tether_presenter := scene.get_node("World/Encounters/LittleTimidRootGorge/Presentation") as TetherConnectionPresenter
	var near_anchor := scene.get_node("World/Encounters/LittleTimidRootGorge/Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	var far_anchor := scene.get_node("World/Encounters/LittleTimidRootGorge/Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	var bridge := scene.get_node("World/Encounters/LittleTimidRootGorge/Mechanisms/RootBridge") as RootBridgeController
	var companion := scene.get_node("World/Encounters/LittleTimidRootGorge/Characters/LittleTimid") as LittleTimidCompanion
	var instructions := scene.get_node("HUD/Instructions") as Label
	var main_ground := scene.get_node("World/Ground") as StaticBody3D
	var direct_approach := scene.get_node("World/Encounters/LittleTimidRootGorge/Geometry/DirectApproach") as StaticBody3D
	var ground_shape := (main_ground.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var direct_shape := (direct_approach.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var bounds_shape := (bounds.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var ground_min_z := main_ground.global_position.z - ground_shape.size.z * main_ground.global_basis.get_scale().z * 0.5
	var ground_max_z := main_ground.global_position.z + ground_shape.size.z * main_ground.global_basis.get_scale().z * 0.5
	var direct_max_z := direct_approach.global_position.z + direct_shape.size.z * direct_approach.global_basis.get_scale().z * 0.5
	var encounter_entry_z := bounds.global_position.z + bounds_shape.size.z * 0.5

	_expect(is_instance_valid(player) and is_instance_valid(motor), "chapter scene has one authoritative player and motor")
	_expect(_count_named_nodes(scene, &"Player") == 1, "encounter integration does not create a second Player")
	_expect(_count_named_nodes(scene, &"InputAdapter") == 1, "encounter integration reuses the chapter InputAdapter")
	_expect(_count_named_nodes(scene, &"InputRouter") == 1, "encounter integration reuses the chapter InputRouter")
	_expect(_count_named_nodes(scene, &"CameraRig") == 1, "encounter integration reuses the chapter camera")
	_expect(_count_named_nodes(scene, &"TouchControls") == 1, "encounter integration reuses the chapter touch HUD")
	_expect(_count_named_nodes(scene, &"LevelFlow") == 1, "encounter integration reuses the chapter LevelFlow")
	_expect(_count_named_nodes(scene, &"SaveRepository") == 1, "encounter integration reuses the chapter SaveRepository")
	_expect(_count_named_nodes(scene, &"TetherTargetResolver") == 1, "chapter composes one tether target resolver")
	_expect(_count_named_nodes(scene, &"TetherSessionController") == 1, "chapter composes one tether session controller")
	_expect(is_instance_valid(host) and is_instance_valid(bounds), "chapter host binds the encounter boundary")
	_expect(is_instance_valid(tether_presenter), "encounter presentation owns one tether connection presenter")
	_expect(tether.max_tether_distance >= 19.99, "chapter tether range is at least the verified direct bridge-and-gap traversal distance; actual=%s" % str(tether.max_tether_distance))
	_expect(tether_presenter._controller == tether, "presenter consumes the chapter shared tether controller")
	_expect(direct_max_z < ground_min_z, "direct approach route floor does not overlap the first encounter's main ground")
	_expect(encounter_entry_z < ground_min_z, "encounter boundary begins beyond the first encounter ground edge")
	_expect(bounds.body_entered.is_connected(Callable(host, "_on_encounter_bounds_body_entered")), "encounter boundary signal is connected to the chapter host")
	_expect(host._initialized, "chapter host validates and binds every shared encounter dependency")
	_expect(host._companion.state_changed.is_connected(Callable(host, "_on_companion_state_changed")), "companion state changes are connected to the shared chapter HUD")
	_expect(host._root_bridge.bridge_state_changed.is_connected(Callable(host, "_on_bridge_state_changed")), "bridge stability changes are connected to the shared chapter HUD")
	_expect(tether.session_rejected.is_connected(Callable(host, "_on_tether_session_rejected")), "rejected tether attempts are connected to the shared chapter HUD")
	_expect(recovery_trigger.body_entered.is_connected(Callable(host, "_on_moss_recovery_trigger_body_entered")), "moss recovery trigger is connected to the shared LevelFlow")
	_expect(is_instance_valid(encounter) and not encounter.is_run_active(), "encounter scene is composed but remains dormant before entry")
	_expect(is_instance_valid(resolver) and resolver._registered.size() == 2, "both encounter anchors register with the shared resolver")
	_expect(is_instance_valid(near_anchor) and near_anchor.supports_tether(), "near vine remains a valid tether target")
	_expect(is_instance_valid(far_anchor) and far_anchor.supports_tether(), "far vine remains a valid tether target")
	_expect(is_instance_valid(bridge) and is_instance_valid(companion), "encounter owns its bridge and companion, not player services")
	_expect(controls._ability_action == InputIntent.Action.EXPRESSION, "chapter begins in laugh mode outside the encounter")
	_expect(not tether.get("_context_active"), "tether context is inactive outside the encounter")

	# Verify the authored approach is physically continuous, not merely geometrically adjacent.
	var safe_ground := scene.get_node("World/Encounters/LittleTimidRootGorge/Geometry/StartSafeGround") as StaticBody3D
	var safe_shape := (safe_ground.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var safe_min_z := safe_ground.global_position.z - safe_shape.size.z * safe_ground.global_basis.get_scale().z * 0.5
	var safe_max_z := safe_ground.global_position.z + safe_shape.size.z * safe_ground.global_basis.get_scale().z * 0.5
	var direct_min_z := direct_approach.global_position.z - direct_shape.size.z * direct_approach.global_basis.get_scale().z * 0.5
	_expect(ground_min_z < safe_max_z and ground_max_z > safe_min_z, "chapter ground overlaps the encounter safe platform to form a continuous approach")
	_expect(safe_min_z < direct_max_z and safe_max_z > direct_min_z, "encounter safe platform overlaps the direct approach without a floor gap")

	player.velocity = Vector3.ZERO
	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -12.5))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == main_ground.get_instance_id(), "player physics settles on the chapter ground before the encounter boundary")
	_expect(not encounter.is_run_active() and controls._ability_action == InputIntent.Action.EXPRESSION, "laugh remains available before entering the encounter boundary")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -18.0))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == safe_ground.get_instance_id(), "player physics confirms support from the encounter start-safe platform")
	_expect(encounter.is_run_active() and controls._ability_action == InputIntent.Action.TETHER, "crossing into the encounter boundary starts its run and switches to tether")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -24.0))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == direct_approach.get_instance_id(), "player physics confirms the direct approach is the active floor collider")
	_expect(encounter.is_run_active(), "the direct approach remains inside the same encounter run")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, 4.0))
	await physics_frame
	_expect(not encounter.is_run_active() and controls._ability_action == InputIntent.Action.EXPRESSION, "leaving the encounter restores the laugh ability after the physical approach test")

	
	var before := level_flow.get_progress_snapshot()
	host._on_encounter_bounds_body_entered(player)
	await process_frame
	var first_run_id := encounter.get_run_id()
	_expect(encounter.is_run_active() and not first_run_id.is_empty(), "entering the encounter boundary starts a unique run")
	_expect(controls._ability_action == InputIntent.Action.TETHER, "encounter entry switches the shared ability control to tether")
	_expect(tether_presenter._run_id == first_run_id, "encounter entry scopes tether presentation to the active run")
	_expect(tether.get("_context_id") == first_run_id and tether.get("_context_active"), "shared tether service receives the encounter run context")
	_expect(bridge.get_run_id() == first_run_id and companion.get_run_id() == first_run_id, "bridge and Little Timid receive the same run identity")
	host._on_tether_session_rejected(&"no_target", 1)
	_expect(instructions.text.contains("镜头对准藤蔓锚点"), "HUD explains how to recover when tether targeting fails")
	host._on_companion_state_changed(LittleTimidCompanion.State.APPROACHING_ANCHOR, first_run_id)
	_expect(instructions.text.contains("沿着根枝"), "HUD explains that Little Timid is moving to the far anchor")
	host._on_bridge_state_changed(RootBridgeController.State.COMPANION_ANCHORED, first_run_id)
	_expect(instructions.text.contains("你的牵念没有连接"), "HUD distinguishes a disconnected player link from a wind delay")
	host._on_bridge_state_changed(RootBridgeController.State.RECOVERING, first_run_id)
	_expect(instructions.text.contains("风势太强"), "HUD explains that strong wind is preventing a stable crossing")

	# Once bridge_commit is proven, later live tether/companion/bridge updates
	# must not regress the player-facing route phase back to the connection prompt.
	_expect(encounter._route_sequence.consume_gate(&"direct_entry", first_run_id), "direct route entry evidence selects the direct bridge route")
	encounter._stable_passage_proven_run_id = first_run_id
	_expect(encounter._route_sequence.consume_gate(&"bridge_commit", first_run_id), "stable bridge commitment advances the route to its east exit")
	host._on_stable_passage_committed(first_run_id)
	_expect(instructions.text.contains("东侧出口"), "bridge commitment immediately advances the HUD to the east exit")
	host._on_bridge_state_changed(RootBridgeController.State.RECOVERING, first_run_id)
	_expect(instructions.text.contains("东侧出口"), "later bridge state changes cannot regress the exit-phase HUD")
	host._on_companion_state_changed(LittleTimidCompanion.State.RECOVERING, first_run_id)
	_expect(instructions.text.contains("东侧出口"), "later companion recovery cannot regress the exit-phase HUD")
	_expect(encounter.is_stable_passage_exit_pending(first_run_id), "encounter authority exposes the latched exit phase for the same run")

	encounter.abort_run(&"integration_test_abort")
	await process_frame
	_expect(not encounter.is_run_active(), "aborting the encounter closes its temporary run")
	_expect(not tether.get("_context_active"), "aborting the run cancels and deactivates tether context")
	_expect(not tether_presenter.is_connection_visible() and tether_presenter._run_id.is_empty(), "aborting the run clears tether presentation state")
	_expect(controls._ability_action == InputIntent.Action.EXPRESSION, "aborting the run restores the laugh control")
	var after_abort := level_flow.get_progress_snapshot()
	_expect(after_abort.revision == before.revision, "aborted encounter does not mutate the chapter save revision")
	_expect(after_abort.confirmed_milestones == before.confirmed_milestones, "aborted encounter does not write encounter facts into schema v1")

	# Detach and re-add only the host while the player remains inside the encounter.
	# _ready() must not be relied on for a second lifecycle; _enter_tree() must rebind.
	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -18.0))
	_expect(encounter.is_run_active(), "player enters the encounter before host lifecycle re-entry")
	scene.remove_child(host)
	await process_frame
	_expect(not encounter.is_run_active(), "detaching the chapter host aborts the old temporary run")
	scene.add_child(host)
	await process_frame
	await physics_frame
	await physics_frame
	_expect(encounter.is_run_active(), "re-entering the chapter host detects an already-overlapping player and starts a fresh run")
	_expect(controls._ability_action == InputIntent.Action.TETHER, "host re-entry restores the tether ability instead of leaving the laugh button")
	_expect(instructions.text.contains("前方的根桥断开了"), "host re-entry replaces stale A-Xiao instructions with the encounter prompt")
	encounter.abort_run(&"lifecycle_test_cleanup")
	await process_frame

	host._on_encounter_bounds_body_entered(player)
	var recovery_run_id := encounter.get_run_id()
	player.global_position = recovery_trigger.global_position + Vector3.UP * 0.5
	host._on_moss_recovery_trigger_body_entered(player)
	await process_frame
	await physics_frame
	var checkpoint := scene.get_node("Checkpoint") as Checkpoint
	_expect(not recovery_run_id.is_empty() and not encounter.is_run_active(), "moss recovery resets the player and aborts the active encounter run")
	_expect(player.global_position.is_equal_approx(checkpoint.global_position), "moss recovery returns the player to the one authored chapter checkpoint")
	_expect(not tether.get("_context_active"), "checkpoint recovery closes the active tether context")
	_expect(controls._ability_action == InputIntent.Action.EXPRESSION, "checkpoint recovery restores the laugh control")
	_expect(not controls._tether_active, "checkpoint recovery clears stale tether-active presentation")
	# Repeated reset cycles must leave the shared ability control in a known state.
	for recovery_index in range(5):
		host._on_moss_recovery_trigger_body_entered(player)
		await process_frame
		await physics_frame
		_expect(controls._ability_action == InputIntent.Action.EXPRESSION and not controls._tether_active, "recovery cycle %d leaves the shared ability control reset" % (recovery_index + 1))
	var after_recovery := level_flow.get_progress_snapshot()
	_expect(after_recovery.revision == before.revision, "failed encounter recovery does not create or overwrite chapter progress")

	host._on_encounter_bounds_body_entered(player)
	var second_run_id := encounter.get_run_id()
	var contribution_ids: Array[StringName] = [&"little_timid_fixed_anchor"]
	host._on_challenge_completed(&"direct_bridge", second_run_id, contribution_ids)
	await process_frame
	_expect(host.get_completed_this_session(), "challenge completion is surfaced by the chapter host")
	_expect(not encounter.is_run_active(), "successful challenge closes its temporary run")
	_expect(not tether.get("_context_active"), "successful challenge ends the tether context")
	_expect(not tether_presenter.is_connection_visible() and tether_presenter._run_id.is_empty(), "successful challenge clears tether presentation state")
	_expect(controls._ability_action == InputIntent.Action.EXPRESSION, "successful challenge restores the laugh control")
	_expect(instructions.text.contains("断根风道"), "successful challenge updates the shared chapter HUD")
	var after_complete := level_flow.get_progress_snapshot()
	_expect(after_complete.revision == before.revision, "encounter completion remains transient and does not mutate schema v1")

	save_repository.delete_snapshot()
	scene.free()
	print("")
	print("Chapter one encounter integration tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _settle_player_on_floor(player: CharacterBody3D, motor: CharacterMotor, position: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = position
	player.force_update_transform()
	for index in range(10):
		await physics_frame


func _count_named_nodes(node: Node, target_name: StringName) -> int:
	var count := 1 if node.name == target_name else 0
	for child in node.get_children():
		count += _count_named_nodes(child, target_name)
	return count


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
