extends SceneTree

const SAVE_PATH := "user://cross_process_persistence_validation.json"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var repository := SaveRepository.new()
	repository.save_file_path = SAVE_PATH
	root.add_child(repository)

	var snapshot := repository.load_snapshot()
	_expect(is_instance_valid(snapshot), "fresh process loads the snapshot written by the previous process")
	if is_instance_valid(snapshot):
		_expect(snapshot.revision == 2, "fresh process restores the exact committed revision")
		_expect(snapshot.checkpoint_id == &"start", "fresh process restores the checkpoint identifier")
		_expect(
			snapshot.checkpoint_transform.origin.is_equal_approx(Vector3(3.0, 1.0, 4.0)),
			"fresh process restores the checkpoint transform"
		)
		_expect(
			snapshot.has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
			"fresh process restores the completed-level milestone"
		)
		_expect(
			snapshot.has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
			"fresh process restores the confirmed seed-landing milestone"
		)

	_expect(repository.delete_snapshot(), "reader process cleans the cross-process test artifacts")
	print("")
	print("Cross-process persistence reader: %d passed, %d failed" % [_passed, _failed])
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
