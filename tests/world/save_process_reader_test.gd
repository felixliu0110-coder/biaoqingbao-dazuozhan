extends SceneTree

const SAVE_PATH := "user://cross_process_persistence_validation.json"

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	root.size = Vector2i(915, 412)
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "fresh process loads the first encounter scene")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	var repository := scene.get_node("SaveRepository") as SaveRepository
	repository.save_file_path = SAVE_PATH
	root.add_child(scene)
	for _index in range(3):
		await physics_frame

	var flow := scene.get_node("LevelFlow") as LevelFlow
	var seed := scene.get_node("World/ResonanceSeed") as ResonanceSeed
	var completion_label := scene.get_node("HUD/Instructions") as Label
	var snapshot := flow.get_progress_snapshot()
	_expect(flow.is_level_completed(), "fresh process restores the completed-level state")
	_expect(flow.is_level_completion_saved(), "fresh process recognizes the completion as persisted")
	_expect(not flow.is_progress_dirty(), "fresh process starts without unsaved progress")
	_expect(seed.get_state() == ResonanceSeed.State.BOUNCE_READY, "fresh process reconstructs the confirmed seed landing state")
	_expect(
		snapshot.has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED)
		and snapshot.has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID)
		and snapshot.has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
		"fresh process restores all three confirmed gameplay milestones"
	)
	_expect(
		completion_label.visible and completion_label.text.contains("进度已保存"),
		"fresh process restores the saved-completion HUD feedback"
	)

	_expect(repository.delete_snapshot(), "reader process cleans the cross-process test artifacts")
	print("")
	print("Cross-process persistence reader: %d passed, %d failed" % [_passed, _failed])
	scene.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + message)
	else:
		_failed += 1
		push_error("FAIL: " + message)
