extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _recovery_events: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed := load("res://tests/fixtures/chapter01_encounter_integration_fixture.tscn") as PackedScene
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
	var encounter := scene.get_node("LittleTimidRootGorge/RouteEvidence/EncounterController") as LittleTimidEncounterController
	var bounds := scene.get_node("LittleTimidRootGorge/RouteEvidence/EncounterBounds") as Area3D
	var recovery_trigger := scene.get_node("LittleTimidRootGorge/RouteEvidence/MossRecoveryTrigger") as Area3D
	var host := scene.get_node("Chapter01EncounterHost") as Chapter01EncounterHost
	var tether_presenter := scene.get_node("LittleTimidRootGorge/Presentation") as TetherConnectionPresenter
	var near_anchor := scene.get_node("LittleTimidRootGorge/Mechanisms/VineConnectionTargets/NearVineTarget") as TetherableAnchor
	var far_anchor := scene.get_node("LittleTimidRootGorge/Mechanisms/VineConnectionTargets/FarVineTarget") as TetherableAnchor
	var bridge := scene.get_node("LittleTimidRootGorge/Mechanisms/RootBridge") as RootBridgeController
	var companion := scene.get_node("LittleTimidRootGorge/Characters/LittleTimid") as LittleTimidCompanion
	var instructions := scene.get_node("HUD/Instructions") as Label
	var main_ground := scene.get_node("Ground") as StaticBody3D
	var approach_ground := scene.get_node("LittleTimidRootGorge/Geometry/GorgeApproachGround") as StaticBody3D
	var bridge_deck := scene.get_node("LittleTimidRootGorge/Geometry/BridgeDeck") as AnimatableBody3D
	var recovery_checkpoint := scene.get_node("Checkpoint") as Checkpoint
	recovery_trigger.body_entered.connect(_on_recovery_trigger_body_entered)

	_expect(is_instance_valid(player) and is_instance_valid(motor), "chapter scene has one authoritative player and motor")
	_expect(is_instance_valid(host) and is_instance_valid(bounds), "chapter host binds the encounter boundary")
	_expect(tether.max_tether_distance >= 19.99, "chapter tether range is at least the verified direct bridge-and-gap traversal distance; actual=%s" % str(tether.max_tether_distance))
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
	_expect(
		is_instance_valid(controls._expression_entry_button)
		and not controls._expression_entry_button.visible
		and controls._release_zone != null
		and not controls._release_zone.visible
		and is_instance_valid(controls._laugh_option_button)
		and controls._laugh_option_button.visible
		and is_instance_valid(controls._skeptic_option_button)
		and controls._skeptic_option_button.visible
		and controls._laugh_region_id > 0
		and controls._skeptic_region_id > 0,
		"chapter exposes direct LAUGH and SKEPTIC actions while legacy entry and release controls remain hidden"
	)
	_expect(not tether.get("_context_active"), "tether context is inactive outside the encounter")

	

	player.velocity = Vector3.ZERO
	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -12.5))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == main_ground.get_instance_id(), "player physics settles on the chapter ground before the encounter boundary")
	_expect(not encounter.is_run_active() and controls._tether_region_id == 0 and not controls._tether_zone.visible, "TETHER region is unregistered before entering the encounter boundary")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -18.0))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == approach_ground.get_instance_id(), "player physics confirms support from the encounter start-safe platform")
	_expect(encounter.is_run_active() and controls._tether_region_id > 0 and controls._tether_zone.visible, "crossing into the encounter boundary starts its run and registers the visible TETHER region")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, -24.0))
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == approach_ground.get_instance_id(), "player physics confirms the direct approach is the active floor collider")
	_expect(encounter.is_run_active(), "the direct approach remains inside the same encounter run")

	await _settle_player_on_floor(player, motor, Vector3(0.0, 0.6, 4.0))
	await physics_frame
	_expect(not encounter.is_run_active() and controls._tether_region_id == 0 and not controls._tether_zone.visible, "leaving the encounter unregisters and hides the TETHER region after the physical approach test")

	
	var before := level_flow.get_progress_snapshot()
	host._on_encounter_bounds_body_entered(player)
	await process_frame
	var first_run_id := encounter.get_run_id()
	host._on_encounter_bounds_body_entered(player)
	await process_frame
	_expect(encounter.get_run_id() == first_run_id, "repeated encounter entry is idempotent and retains the same run identity")
	_expect(encounter.is_run_active() and not first_run_id.is_empty(), "entering the encounter boundary starts a unique run")
	_expect(controls._tether_region_id > 0 and controls._tether_zone.visible, "encounter entry registers and shows the TETHER region")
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

	# A completed run owns the HUD even while teardown is still emitting live state callbacks.
	host._completion_locked_run_id = first_run_id
	var locked_completion_text := instructions.text
	host._on_bridge_state_changed(RootBridgeController.State.PLAYER_TENSIONED, first_run_id)
	host._on_companion_state_changed(LittleTimidCompanion.State.APPROACHING_ANCHOR, first_run_id)
	host._on_tether_session_rejected(&"no_target", 2)
	_expect(instructions.text == locked_completion_text, "terminal completion lock rejects stale bridge, companion, and tether HUD updates")
	host._completion_locked_run_id = &""

	encounter.abort_run(&"integration_test_abort")
	await process_frame
	_expect(not encounter.is_run_active(), "aborting the encounter closes its temporary run")
	_expect(not tether.get("_context_active"), "aborting the run cancels and deactivates tether context")
	_expect(not tether_presenter.is_connection_visible() and tether_presenter._run_id.is_empty(), "aborting the run clears tether presentation state")
	_expect(controls._tether_region_id == 0 and not controls._tether_zone.visible, "aborting the run unregisters and hides the TETHER region")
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
	_expect(controls._tether_region_id > 0 and controls._tether_zone.visible, "host re-entry registers and shows the TETHER region")
	_expect(instructions.text.contains("前方的根桥断开了"), "host re-entry replaces stale A-Xiao instructions with the encounter prompt")
	encounter.abort_run(&"lifecycle_test_cleanup")
	await process_frame

	host._on_encounter_bounds_body_entered(player)
	var recovery_run_id := encounter.get_run_id()
	var initial_recovery_events := _recovery_events
	await _enter_recovery_trigger(player, motor, recovery_trigger, initial_recovery_events)
	await process_frame
	var checkpoint := recovery_checkpoint
	var first_recovery_landed := await _wait_for_grounded(motor, main_ground.get_instance_id(), 90)
	_expect(not recovery_run_id.is_empty() and not encounter.is_run_active(), "moss recovery resets the player and aborts the active encounter run")
	_expect(_recovery_events == initial_recovery_events + 1, "moss recovery is caused by a real body_entered edge")
	_expect(first_recovery_landed, "checkpoint recovery waits for real grounded contact on the continuous chapter ground")
	_expect(absf(player.global_position.x - checkpoint.global_position.x) < 0.02 and absf(player.global_position.z - checkpoint.global_position.z) < 0.02 and absf(player.global_position.y - 0.6) < 0.05, "checkpoint recovery settles at the capsule-supported floor height instead of the authored spawn height")
	_expect(not tether.get("_context_active"), "checkpoint recovery closes the active tether context")
	_expect(controls._tether_region_id == 0 and not controls._tether_zone.visible, "checkpoint recovery unregisters and hides the TETHER region")
	_expect(not controls._tether_active, "checkpoint recovery clears stale tether-active presentation")
	# Each cycle must leave the trigger volume before a new physical entry edge.
	for recovery_index in range(5):
		var events_before_cycle := _recovery_events
		_expect(not recovery_trigger.overlaps_body(player), "recovery cycle %d begins outside the trigger volume" % (recovery_index + 1))
		await physics_frame
		await _enter_recovery_trigger(player, motor, recovery_trigger, events_before_cycle)
		await process_frame
		var landed_again := await _wait_for_grounded(motor, main_ground.get_instance_id(), 90)
		_expect(_recovery_events == events_before_cycle + 1, "recovery cycle %d emits a fresh body_entered edge" % (recovery_index + 1))
		_expect(landed_again, "recovery cycle %d waits for grounded checkpoint contact" % (recovery_index + 1))
		_expect(absf(player.global_position.y - 0.6) < 0.05, "recovery cycle %d settles to capsule floor height" % (recovery_index + 1))
		_expect(controls._tether_region_id == 0 and not controls._tether_zone.visible and not controls._tether_active, "recovery cycle %d leaves TETHER unregistered, hidden, and inactive" % (recovery_index + 1))
	var after_recovery := level_flow.get_progress_snapshot()
	_expect(after_recovery.revision == before.revision, "failed encounter recovery does not create or overwrite chapter progress")

	_expect(save_repository.save_snapshot(before), "challenge baseline is written through the real SaveRepository before the run")
	# Enter the gorge through its real overlap polling path before starting the challenge.
	player.global_position = Vector3(0.0, 0.6, -18.0)
	player.force_update_transform()
	for settle_tick in range(4):
		await physics_frame
	var second_run_id := encounter.get_run_id()
	# Establish a real tether session and let the companion complete its physical anchor behavior.
	var tether_intent := InputIntent.new(InputIntent.Action.TETHER, InputIntent.Phase.BEGIN, Vector2.ZERO, 9001, InputIntent.Source.SYSTEM)
	tether.handle_tether_intent(tether_intent)
	_expect(tether.get_state() == TetherSessionController.State.ACTIVE, "real tether intent resolves and opens a session against the near vine")
	for anchor_tick in range(600):
		await physics_frame
		if companion.is_anchor_fact_active():
			break
	_expect(companion.is_anchor_fact_active(), "Little Timid reaches and confirms the physical far-anchor fact")
	_expect(bridge.is_passage_stable(), "real tether snapshot, companion anchor, and safe wind make the bridge stable")
	await _move_player_to_z(player, motor, -23.0)
	_expect(encounter.get_selected_route_id() == &"direct_bridge", "physical movement across the direct-entry gate selects the direct route")
	await _move_player_to_z(player, motor, -25.2)
	_expect(motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == approach_ground.get_instance_id(), "jump launch is grounded on DirectApproach after the direct-entry gate")
	var jump_accepted := motor.request_jump(9102)
	motor.set_facing_direction(Vector3(0.0, 0.0, -1.0))
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	var left_ground := false
	var landed_on_bridge := false
	for jump_tick in range(150):
		await physics_frame
		if not motor.get_snapshot().grounded:
			left_ground = true
		if left_ground and motor.get_snapshot().grounded and motor.get_snapshot().floor_collider_id == bridge_deck.get_instance_id():
			landed_on_bridge = true
			break
	motor.stop_horizontal_motion()
	_expect(jump_accepted and left_ground, "player performs a real Motor jump from DirectApproach")
	_expect(landed_on_bridge, "real jump clears the 2.5m gap and lands on the BridgeDeck collider")
	await _move_player_to_z(player, motor, -30.5)
	_expect(encounter.is_stable_passage_exit_pending(second_run_id), "physical bridge-commit crossing latches the stable passage for the current run")
	await _move_player_to_z(player, motor, -40.5)
	for exit_tick in range(8):
		await physics_frame
	await process_frame
	_expect(host.get_completed_this_session(), "challenge completion is surfaced by the chapter host")
	_expect(not encounter.is_run_active(), "successful challenge closes its temporary run")
	_expect(not tether.get("_context_active"), "successful challenge ends the tether context")
	_expect(not tether_presenter.is_connection_visible() and tether_presenter._run_id.is_empty(), "successful challenge clears tether presentation state")
	_expect(controls._tether_region_id == 0 and not controls._tether_zone.visible, "successful challenge unregisters and hides the TETHER region")
	_expect(instructions.text.contains("断根风道"), "successful challenge updates the shared chapter HUD")
	var after_complete := level_flow.get_progress_snapshot()
	_expect(after_complete.revision == before.revision, "encounter completion remains transient and does not mutate schema v1")
	var disk_after_complete := save_repository.load_snapshot()
	_expect(is_instance_valid(disk_after_complete), "challenge validation reads back the durable JSON snapshot")
	if is_instance_valid(disk_after_complete):
		_expect(disk_after_complete.revision == before.revision, "challenge completion leaves the disk snapshot revision unchanged")
		_expect(disk_after_complete.confirmed_milestones == before.confirmed_milestones, "challenge completion leaves disk confirmed milestones unchanged")
		_expect(disk_after_complete.to_dictionary() == before.to_dictionary(), "challenge completion leaves the full disk schema-v1 snapshot unchanged")

	save_repository.delete_snapshot()
	scene.free()
	print("")
	print("Chapter one encounter integration tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _move_player_to_z(player: CharacterBody3D, motor: CharacterMotor, target_z: float) -> void:
	motor.set_facing_direction(Vector3(0.0, 0.0, -1.0))
	motor.set_move_direction(Vector3(0.0, 0.0, -1.0))
	var ticks := 0
	while player.global_position.z > target_z and ticks < 480:
		await physics_frame
		ticks += 1
	motor.stop_horizontal_motion()
	for settle_tick in range(4):
		await physics_frame


func _settle_player_on_floor(player: CharacterBody3D, motor: CharacterMotor, position: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = position
	player.force_update_transform()
	for index in range(10):
		await physics_frame


func _enter_recovery_trigger(player: CharacterBody3D, motor: CharacterMotor, trigger: Area3D, previous_event_count: int) -> void:
	while trigger.overlaps_body(player):
		await physics_frame
	player.global_position = trigger.global_position + Vector3.UP * 0.5
	player.force_update_transform()
	for tick in range(90):
		if _recovery_events > previous_event_count:
			return
		await physics_frame


func _wait_for_grounded(motor: CharacterMotor, expected_floor_id: int, max_ticks: int) -> bool:
	for tick in range(max_ticks):
		await physics_frame
		var snapshot := motor.get_snapshot()
		if snapshot.grounded and snapshot.floor_collider_id == expected_floor_id:
			return true
	return false


func _on_recovery_trigger_body_entered(_body: Node3D) -> void:
	_recovery_events += 1


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
