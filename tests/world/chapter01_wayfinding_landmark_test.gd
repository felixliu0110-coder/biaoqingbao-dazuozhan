extends SceneTree

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "chapter scene loads with the wayfinding landmark")
	if not is_instance_valid(packed):
		_finish()
		return
	var scene := packed.instantiate() as Node3D
	var save_repository := scene.get_node("SaveRepository") as SaveRepository
	save_repository.save_file_path = "user://chapter01_wayfinding_validation.json"
	save_repository.delete_snapshot()
	root.add_child(scene)
	await process_frame
	var marker := scene.get_node_or_null("World/WayfindingMarker") as Node3D
	_expect(is_instance_valid(marker), "the shared chapter world contains one wayfinding landmark")
	if is_instance_valid(marker):
		_expect(marker.global_position.is_equal_approx(Vector3(7.5, 0.0, 4.5)),
			"the landmark is placed at the open route junction, not inside an encounter")
		var expected_parts: Array[StringName] = [
			&"Base", &"CentralSpine", &"WestSpine", &"EastSpine", &"TopMarker"
		]
		for part_name in expected_parts:
			_expect(marker.get_node_or_null(NodePath(String(part_name))) is MeshInstance3D,
				"wayfinding landmark includes %s graybox geometry" % String(part_name))
		_expect((marker.get_node("CentralSpine") as Node3D).position.y >= 2.0,
			"the central spine creates a tall silhouette visible above nearby encounter props")
		_expect(marker.get_node_or_null("DirectionIndicator/DirectionCrossbar") is MeshInstance3D,
			"the rotating direction indicator retains its crossbar")
		_expect(marker.get_node_or_null("DirectionIndicator/ArrowHead") is MeshInstance3D,
			"the direction indicator has a readable arrowhead")
		_expect(marker.get_child_count() == expected_parts.size() + 4,
			"the landmark stays a compact assembly with three memory tokens")
		var echo_memory := marker.get_node("EchoMemory") as MeshInstance3D
		var scare_memory := marker.get_node("ScareMemory") as MeshInstance3D
		var mimic_memory := marker.get_node("MimicMemory") as MeshInstance3D
		_expect(not echo_memory.visible and not scare_memory.visible and not mimic_memory.visible,
			"all three memory tokens begin dark before the player witnesses those encounters")
		_expect(_count_collision_nodes(marker) == 0,
			"the landmark adds no collision obstruction to the shared traversal space")
		var flow := scene.get_node("LevelFlow") as LevelFlow
		var indicator := marker.get_node("DirectionIndicator") as Node3D
		_expect(marker.get_guided_destination_id() == &"echo_forest",
			"the marker initially points toward the first unobserved major encounter")
		var initial_direction := (Vector3(10.0, 0.0, 10.0) - marker.global_position).normalized()
		initial_direction.y = 0.0
		_expect(marker.get_guided_direction_world().dot(initial_direction.normalized()) > 0.995,
			"the arrowhead aligns with the actual Echo Forest direction")
		_expect(indicator.visible, "the guidance remains visible while a major encounter is unobserved")
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
		_expect(echo_memory.visible and not scare_memory.visible and not mimic_memory.visible,
			"the Echo Forest memory token lights only after its discovery is confirmed")
		_expect(marker.get_memory_token_count() == 1,
			"the landmark visibly records one completed encounter")
		_expect(marker.get_guided_destination_id() == &"scare_camp",
			"confirming the Echo Forest discovery redirects the marker toward the Scare Camp")
		var scare_direction := (Vector3(-11.0, 0.0, 6.0) - marker.global_position)
		scare_direction.y = 0.0
		_expect(marker.get_guided_direction_world().dot(scare_direction.normalized()) > 0.995,
			"the marker rotates to the Scare Camp without moving the player or camera")
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD)
		_expect(echo_memory.visible and scare_memory.visible and not mimic_memory.visible,
			"the Scare Camp token lights without erasing the earlier memory")
		_expect(marker.get_guided_destination_id() == &"ancient_tree",
			"confirming the Scare Camp discovery redirects the marker toward the Ancient Tree")
		flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)
		_expect(echo_memory.visible and scare_memory.visible and mimic_memory.visible,
			"the Ancient Tree token completes the landmark three-part memory")
		_expect(marker.get_memory_token_count() == 3,
			"all three witnessed encounters remain represented in the world")
		var saved_progress := flow.get_progress_snapshot()
		flow.restore_from_snapshot(saved_progress)
		_expect(marker.get_memory_token_count() == 3,
			"the three memory tokens restore from saved chapter progress")
		_expect(marker.get_guided_destination_id() == &"ancient_tree" and indicator.visible,
			"the marker keeps guiding toward the true root after the mimic's stale copy is observed")
		flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING)
		_expect(marker.get_guided_destination_id() == &"ancient_tree" and indicator.visible,
			"the marker remains active until the revealed root heart is actually answered")
		flow.confirm_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		_expect(marker.get_guided_destination_id().is_empty() and not indicator.visible,
			"the marker rests only after the player completes the real root-heart interaction")
	var high_platform := scene.get_node("World/HighPlatform") as Node3D
	_expect(marker.global_position.distance_to(high_platform.global_position) >= 7.0,
		"the landmark stays clear of the central jump tutorial")
	var player := scene.get_node("Player") as Node3D
	_expect(marker.global_position.distance_to(player.global_position) >= 8.0,
		"the landmark does not crowd the player spawn")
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
