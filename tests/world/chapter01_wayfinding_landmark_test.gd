extends SceneTree

const FIXTURE_PATH := "res://tests/fixtures/wayfinding_landmark_fixture.tscn"
const TEST_SAVE_PATH := "user://chapter01_wayfinding_landmark_fixture_validation.json"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(FIXTURE_PATH) as PackedScene
	_expect(is_instance_valid(packed), "isolated wayfinding fixture loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = TEST_SAVE_PATH
	_expect(save_repository.delete_snapshot(), "the fixture's dedicated save files are cleared before the test")
	root.add_child(scene)
	await process_frame

	var marker := scene.get_node_or_null("World/WayfindingMarker") as Chapter01WayfindingMarker
	var flow := scene.get_node_or_null("LevelFlow") as LevelFlow
	_expect(
		is_instance_valid(marker) and is_instance_valid(flow) and is_instance_valid(save_repository),
		"fixture provides the production landmark, LevelFlow, and SaveRepository"
	)
	if not is_instance_valid(marker) or not is_instance_valid(flow):
		scene.queue_free()
		save_repository.delete_snapshot()
		await process_frame
		_finish()
		return

	_expect(
		marker.get("_level_flow") == flow
		and flow.progress_restored.is_connected(Callable(marker, "_on_progress_restored"))
		and flow.milestone_confirmed.is_connected(Callable(marker, "_on_milestone_confirmed")),
		"the marker resolves and subscribes to this fixture's actual LevelFlow"
	)

	var expected_parts: Array[StringName] = [
		&"Base", &"CentralSpine", &"WestSpine", &"EastSpine", &"TopMarker"
	]
	for part_name in expected_parts:
		_expect(
			marker.get_node_or_null(NodePath(String(part_name))) is MeshInstance3D,
			"wayfinding landmark includes %s graybox geometry" % String(part_name)
		)
	_expect(
		(marker.get_node("CentralSpine") as Node3D).position.y >= 2.0,
		"the central spine preserves its tall graybox silhouette"
	)
	_expect(
		marker.get_node_or_null("DirectionIndicator/DirectionCrossbar") is MeshInstance3D,
		"the rotating direction indicator retains its crossbar"
	)
	_expect(
		marker.get_node_or_null("DirectionIndicator/ArrowHead") is MeshInstance3D,
		"the direction indicator retains its arrowhead"
	)
	_expect(
		marker.get_child_count() == expected_parts.size() + 4,
		"the landmark remains a compact nine-child assembly with three memory tokens"
	)

	var echo_memory := marker.get_node("EchoMemory") as MeshInstance3D
	var scare_memory := marker.get_node("ScareMemory") as MeshInstance3D
	var mimic_memory := marker.get_node("MimicMemory") as MeshInstance3D
	var indicator := marker.get_node("DirectionIndicator") as Node3D
	_expect(
		not echo_memory.visible and not scare_memory.visible and not mimic_memory.visible,
		"all three memory tokens begin dark before their encounters are witnessed"
	)
	_expect(
		_count_collision_nodes(marker) == 0,
		"the independent landmark scene contains no collision obstruction"
	)

	_expect(
		marker.get_guided_destination_id() == &"echo_forest",
		"the marker initially points toward the first unobserved major encounter"
	)
	var initial_direction := Vector3(10.0, 0.0, 10.0) - marker.global_position
	initial_direction.y = 0.0
	_expect(
		marker.get_guided_direction_world().dot(initial_direction.normalized()) > 0.995,
		"the initial arrow aligns with the Echo Forest target direction"
	)
	_expect(
		indicator.visible,
		"guidance remains visible while a major encounter is unobserved"
	)

	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO),
		"LevelFlow accepts the confirmed Echo Forest discovery"
	)
	_expect(
		echo_memory.visible and not scare_memory.visible and not mimic_memory.visible,
		"the Echo Forest memory token lights only after its discovery is confirmed"
	)
	_expect(marker.get_memory_token_count() == 1, "the landmark records one completed encounter")
	_expect(
		marker.get_guided_destination_id() == &"scare_camp",
		"the Echo Forest discovery redirects guidance toward the Scare Camp"
	)
	var scare_direction := Vector3(-11.0, 0.0, 6.0) - marker.global_position
	scare_direction.y = 0.0
	_expect(
		marker.get_guided_direction_world().dot(scare_direction.normalized()) > 0.995,
		"the marker arrow rotates to align with the Scare Camp target"
	)

	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD),
		"LevelFlow accepts the confirmed Scare Camp discovery"
	)
	_expect(
		echo_memory.visible and scare_memory.visible and not mimic_memory.visible,
		"the Scare Camp token lights without erasing the earlier memory"
	)
	_expect(
		marker.get_guided_destination_id() == &"ancient_tree",
		"the Scare Camp discovery redirects guidance toward the Ancient Tree"
	)

	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY),
		"LevelFlow accepts the confirmed mimic stale-copy discovery"
	)
	_expect(
		echo_memory.visible and scare_memory.visible and mimic_memory.visible,
		"the Ancient Tree token completes the three-part memory"
	)
	_expect(
		marker.get_memory_token_count() == 3,
		"all three witnessed encounters remain represented in the world"
	)

	# L81 is an in-memory ProgressSnapshot restore, not a disk read. First move
	# the marker to its completed/hidden state, then restore the earlier snapshot
	# to prove the progress_restored signal really drives the visible state back.
	var saved_progress := flow.get_progress_snapshot()
	var completed_progress := saved_progress.duplicate_snapshot()
	_expect(
		completed_progress.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART),
		"an isolated snapshot can represent the answered-root terminal state"
	)
	var restored_events := [0]
	flow.progress_restored.connect(
		func(_snapshot: ProgressSnapshot) -> void:
			restored_events[0] += 1
	)
	flow.restore_from_snapshot(completed_progress)
	_expect(
		restored_events[0] == 1,
		"restoring the terminal snapshot emits progress_restored exactly once"
	)
	_expect(
		marker.get_guided_destination_id().is_empty() and not indicator.visible,
		"the real progress_restored signal moves the marker into its hidden terminal state"
	)
	flow.restore_from_snapshot(saved_progress)
	_expect(
		restored_events[0] == 2,
		"restoring the earlier snapshot emits a second progress_restored event"
	)
	_expect(
		marker.get_memory_token_count() == 3
		and echo_memory.visible and scare_memory.visible and mimic_memory.visible,
		"the three memory tokens visibly return from the restored in-memory snapshot"
	)
	_expect(
		marker.get_guided_destination_id() == &"ancient_tree" and indicator.visible,
		"the restored snapshot reactivates guidance toward the true root"
	)

	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING),
		"LevelFlow accepts the true-root landing discovery"
	)
	_expect(
		marker.get_guided_destination_id() == &"ancient_tree" and indicator.visible,
		"finding the true-root landing does not end guidance before the heart is answered"
	)
	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART),
		"LevelFlow accepts the answered-root-heart completion"
	)
	_expect(
		marker.get_guided_destination_id().is_empty() and not indicator.visible,
		"the marker rests only after the real root-heart interaction is completed"
	)
	_expect(
		not flow.is_progress_dirty(),
		"the real SaveRepository persists the fixture's confirmed progress successfully"
	)

	scene.queue_free()
	save_repository.delete_snapshot()
	await process_frame
	_finish()


func _count_collision_nodes(node: Node) -> int:
	var count := 1 if node is CollisionObject3D or node is CollisionShape3D else 0
	for child in node.get_children():
		count += _count_collision_nodes(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Chapter one wayfinding landmark tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
