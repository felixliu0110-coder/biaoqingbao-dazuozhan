extends SceneTree

const SAVE_PATH := "user://cross_process_persistence_validation.json"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var repository := SaveRepository.new()
	repository.save_file_path = SAVE_PATH
	root.add_child(repository)
	repository.delete_snapshot()

	var snapshot := ProgressSnapshot.new()
	snapshot.checkpoint_id = &"start"
	snapshot.checkpoint_transform = Transform3D(Basis.IDENTITY, Vector3(3.0, 1.0, 4.0))
	snapshot.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)
	snapshot.confirm_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID)

	var saved := repository.save_snapshot(snapshot)
	_expect(saved, "writer process commits a valid completion snapshot")
	_expect(not FileAccess.file_exists(SAVE_PATH + ".tmp"), "writer process leaves no uncommitted temporary file")

	print("")
	print("Cross-process persistence writer: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


var _passed: int = 0
var _failed: int = 0


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + message)
	else:
		_failed += 1
		push_error("FAIL: " + message)
