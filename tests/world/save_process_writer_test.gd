extends SceneTree

const SAVE_PATH := "user://cross_process_persistence_validation.json"

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	root.size = Vector2i(915, 412)
	var packed := load("res://scenes/first_encounter_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "writer process loads the first encounter scene")
	if not is_instance_valid(packed):
		quit(1)
		return

	var scene := packed.instantiate() as Node3D
	var repository := scene.get_node("SaveRepository") as SaveRepository
	repository.save_file_path = SAVE_PATH
	repository.delete_snapshot()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame

	var flow := scene.get_node("LevelFlow") as LevelFlow
	_expect(flow.confirm_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED), "writer process confirms seed activation")
	_expect(flow.confirm_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID), "writer process confirms valid seed landing")
	_expect(flow.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM), "writer process confirms high-platform completion")
	_expect(flow.is_level_completion_saved(), "writer process finishes with completion durably saved")
	_expect(not flow.is_progress_dirty(), "writer process exits with no unsaved progress")

	print("")
	print("Cross-process persistence writer: %d passed, %d failed" % [_passed, _failed])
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
