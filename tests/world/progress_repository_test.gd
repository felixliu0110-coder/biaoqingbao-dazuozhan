extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var repository := SaveRepository.new()
	repository.save_file_path = "user://progress_repository_validation.json"
	root.add_child(repository)
	repository.delete_snapshot()

	var first := ProgressSnapshot.new()
	first.checkpoint_id = &"start"
	first.checkpoint_transform = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	first.confirm_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED)

	_expect(repository.save_snapshot(first), "first progress snapshot saves")
	var first_loaded := repository.load_snapshot()
	_expect(
		is_instance_valid(first_loaded)
		and first_loaded.revision == first.revision
		and first_loaded.has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED),
		"saved snapshot round-trips with confirmed milestones"
	)
	_expect(
		is_instance_valid(first_loaded)
		and first_loaded.checkpoint_transform.origin.is_equal_approx(Vector3(1.0, 2.0, 3.0)),
		"checkpoint transform round-trips"
	)

	var second := first.duplicate_snapshot()
	second.confirm_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID)
	_expect(repository.save_snapshot(second), "second save rotates previous primary to backup")

	var corrupt := FileAccess.open(repository.save_file_path, FileAccess.WRITE)
	_expect(is_instance_valid(corrupt), "test can open primary save for corruption probe")
	if is_instance_valid(corrupt):
		corrupt.store_string("{\"schema_version\":999}")
		corrupt.close()

	var recovered := repository.load_snapshot()
	_expect(
		is_instance_valid(recovered)
		and recovered.revision == first.revision
		and recovered.has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED)
		and not recovered.has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
		"corrupt primary recovers the last known-good backup"
	)

	var repaired := recovered.duplicate_snapshot()
	repaired.confirm_milestone(&"post_recovery_save")
	_expect(repository.save_snapshot(repaired), "saving after recovery does not rotate a corrupt primary over the valid backup")
	var corrupt_again := FileAccess.open(repository.save_file_path, FileAccess.WRITE)
	_expect(is_instance_valid(corrupt_again), "test can corrupt the repaired primary for a second recovery probe")
	if is_instance_valid(corrupt_again):
		corrupt_again.store_string("{\"schema_version\":999}")
		corrupt_again.close()
	var recovered_again := repository.load_snapshot()
	_expect(
		is_instance_valid(recovered_again)
		and recovered_again.revision == first.revision
		and not recovered_again.has_milestone(&"post_recovery_save"),
		"valid backup remains recoverable after saving over a corrupt primary"
	)

	var corrupt_primary := FileAccess.open(repository.save_file_path, FileAccess.WRITE)
	_expect(is_instance_valid(corrupt_primary), "test can create a doubly-corrupt primary save")
	if is_instance_valid(corrupt_primary):
		corrupt_primary.store_string("not-json")
		corrupt_primary.close()
	var corrupt_backup := FileAccess.open(repository.save_file_path + ".bak", FileAccess.WRITE)
	_expect(is_instance_valid(corrupt_backup), "test can create a doubly-corrupt backup save")
	if is_instance_valid(corrupt_backup):
		corrupt_backup.store_string("{\\"schema_version\\":999}")
		corrupt_backup.close()

	var load_failures: Array[StringName] = []
	repository.load_failed.connect(
		func(reason: StringName): load_failures.append(reason)
	)
	var no_recovery := repository.load_snapshot()
	_expect(
		not is_instance_valid(no_recovery),
		"when both primary and backup are invalid, repository returns no snapshot instead of inventing progress"
	)
	_expect(
		load_failures.has(&"primary_and_backup_invalid"),
		"double corruption emits an explicit load failure reason"
	)

	_expect(repository.delete_snapshot(), "test save artifacts can be cleaned up")
	print("")
	print("Progress repository tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
