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

	var unknown_milestone_data := first.to_dictionary()
	unknown_milestone_data["confirmed_milestones"].append("unrecognized_future_milestone")
	_expect(
		not is_instance_valid(ProgressSnapshot.from_dictionary(unknown_milestone_data)),
		"snapshot parser rejects unknown milestone identifiers instead of silently preserving them"
	)
	_expect(
		not first.confirm_milestone(&"unrecognized_future_milestone"),
		"runtime snapshot refuses to confirm an unknown milestone"
	)

	var degenerate_transform_data := first.to_dictionary()
	degenerate_transform_data["checkpoint_transform"]["basis_z"] = degenerate_transform_data["checkpoint_transform"]["basis_x"].duplicate()
	_expect(
		not is_instance_valid(ProgressSnapshot.from_dictionary(degenerate_transform_data)),
		"snapshot parser rejects a singular checkpoint basis"
	)

	var fractional_schema_data := first.to_dictionary()
	fractional_schema_data["schema_version"] = 1.5
	_expect(
		not is_instance_valid(ProgressSnapshot.from_dictionary(fractional_schema_data)),
		"snapshot parser rejects a non-integer schema version"
	)

	var integral_float_data := first.to_dictionary()
	integral_float_data["schema_version"] = 1.0
	integral_float_data["revision"] = float(first.revision)
	_expect(
		is_instance_valid(ProgressSnapshot.from_dictionary(integral_float_data)),
		"snapshot parser accepts JSON numbers that are mathematically integral"
	)

	var invalid_runtime_snapshot := first.duplicate_snapshot()
	invalid_runtime_snapshot.checkpoint_transform = Transform3D(
		Basis(Vector3.RIGHT, Vector3.UP, Vector3.RIGHT),
		Vector3.ZERO
	)
	_expect(not invalid_runtime_snapshot.is_valid(), "in-memory snapshot rejects a singular checkpoint transform")
	_expect(
		not repository.save_snapshot(invalid_runtime_snapshot),
		"repository refuses to write an invalid in-memory snapshot"
	)

	# Force the temporary-file open to fail while preserving an existing primary.
	var blocked_temp_path := repository.save_file_path + ".tmp"
	var blocked_temp_absolute := ProjectSettings.globalize_path(blocked_temp_path)
	_expect(
		DirAccess.make_dir_absolute(blocked_temp_absolute) == OK,
		"test can block the temporary save path without touching the primary"
	)
	var failed_write_candidate := first.duplicate_snapshot()
	failed_write_candidate.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO)
	_expect(
		not repository.save_snapshot(failed_write_candidate),
		"temporary-file open failure rejects the new save"
	)
	var preserved_after_write_failure := repository.load_snapshot()
	_expect(
		is_instance_valid(preserved_after_write_failure)
		and preserved_after_write_failure.revision == first.revision
		and not preserved_after_write_failure.has_milestone(LevelFlow.MILESTONE_MET_A_XIAO),
		"temporary write failure preserves the last valid primary snapshot"
	)
	_expect(
		DirAccess.remove_absolute(blocked_temp_absolute) == OK,
		"test removes the blocked temporary path before continuing"
	)

	# A directory occupying the backup filename forces the primary-to-backup rename to fail.
	var blocked_backup_path := repository.save_file_path + ".bak"
	var blocked_backup_absolute := ProjectSettings.globalize_path(blocked_backup_path)
	_expect(
		DirAccess.make_dir_absolute(blocked_backup_absolute) == OK,
		"test can block the backup destination without touching the primary"
	)
	var failed_rotation_candidate := first.duplicate_snapshot()
	failed_rotation_candidate.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO)
	_expect(
		not repository.save_snapshot(failed_rotation_candidate),
		"backup rename failure rejects rotation before replacing the primary"
	)
	var preserved_after_rotation_failure := repository.load_snapshot()
	_expect(
		is_instance_valid(preserved_after_rotation_failure)
		and preserved_after_rotation_failure.revision == first.revision
		and not preserved_after_rotation_failure.has_milestone(LevelFlow.MILESTONE_MET_A_XIAO),
		"backup rename failure preserves the last valid primary snapshot"
	)
	_expect(
		DirAccess.remove_absolute(blocked_backup_absolute) == OK,
		"test removes the blocked backup destination before continuing"
	)

	var second := first.duplicate_snapshot()
	second.confirm_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID)
	_expect(repository.save_snapshot(second), "second save rotates previous primary to backup")
	_expect(
		repository.save_snapshot(second.duplicate_snapshot()),
		"an identical same-revision retry is accepted idempotently"
	)
	var backup_after_idempotent_retry := repository._read_snapshot(repository.save_file_path + ".bak")
	_expect(
		is_instance_valid(backup_after_idempotent_retry)
		and backup_after_idempotent_retry.revision == first.revision
		and not backup_after_idempotent_retry.has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
		"idempotent retry does not rotate the previous valid snapshot out of the backup"
	)
	var stale_write_failures: Array[StringName] = []
	repository.save_failed.connect(
		func(reason: StringName): stale_write_failures.append(reason)
	)
	_expect(
		not repository.save_snapshot(first.duplicate_snapshot()),
		"a stale snapshot from an older runtime instance is rejected"
	)
	_expect(
		stale_write_failures.has(&"stale_snapshot"),
		"stale snapshot rejection exposes an explicit conflict reason"
	)
	var after_stale_write := repository.load_snapshot()
	_expect(
		is_instance_valid(after_stale_write)
		and after_stale_write.revision == second.revision
		and after_stale_write.has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
		"rejecting a stale writer preserves the newest confirmed progress"
	)
	var same_revision_conflict := second.duplicate_snapshot()
	same_revision_conflict.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO)
	same_revision_conflict.revision = second.revision
	_expect(
		not repository.save_snapshot(same_revision_conflict),
		"a divergent snapshot cannot reuse an existing revision number"
	)
	_expect(
		stale_write_failures.has(&"revision_conflict"),
		"same-revision divergent write exposes an explicit conflict reason"
	)
	var after_revision_conflict := repository.load_snapshot()
	_expect(
		is_instance_valid(after_revision_conflict)
		and after_revision_conflict.to_dictionary() == second.to_dictionary(),
		"same-revision conflict leaves the persisted snapshot unchanged"
	)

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
	_expect(
		repository.save_snapshot(recovered.duplicate_snapshot()),
		"an identical snapshot recovered from backup can repair a corrupt primary"
	)
	var repaired_primary := repository._read_snapshot(repository.save_file_path)
	_expect(
		is_instance_valid(repaired_primary)
		and repaired_primary.to_dictionary() == recovered.to_dictionary(),
		"backup-based idempotent recovery restores a valid primary without losing progress"
	)

	var repaired := recovered.duplicate_snapshot()
	repaired.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO)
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
		and not recovered_again.has_milestone(LevelFlow.MILESTONE_MET_A_XIAO),
		"valid backup remains recoverable after saving over a corrupt primary"
	)

	# A missing primary with a valid backup must recover the backup directly.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(repository.save_file_path))
	var absent_primary_recovery := repository.load_snapshot()
	_expect(
		is_instance_valid(absent_primary_recovery)
		and absent_primary_recovery.revision == first.revision,
		"missing primary recovers a valid backup"
	)
	var corrupt_primary := FileAccess.open(repository.save_file_path, FileAccess.WRITE)
	_expect(is_instance_valid(corrupt_primary), "test can create a doubly-corrupt primary save")
	if is_instance_valid(corrupt_primary):
		corrupt_primary.store_string("not-json")
		corrupt_primary.close()
	var corrupt_backup := FileAccess.open(repository.save_file_path + ".bak", FileAccess.WRITE)
	_expect(is_instance_valid(corrupt_backup), "test can create a doubly-corrupt backup save")
	if is_instance_valid(corrupt_backup):
		corrupt_backup.store_string("{\"schema_version\":999}")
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

	# A-Xiao's share and later reflection must survive an actual file-backed save/load.
	var companion_memory := ProgressSnapshot.new()
	_expect(
		companion_memory.confirm_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED),
		"companion memory fixture records the player's intentional discovery share"
	)
	_expect(
		companion_memory.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED),
		"companion memory fixture records A-Xiao's one-time later reflection"
	)
	_expect(repository.save_snapshot(companion_memory), "shared-discovery relationship memory saves to the real repository")
	var companion_memory_after_reload := repository.load_snapshot()
	_expect(
		is_instance_valid(companion_memory_after_reload)
		and companion_memory_after_reload.has_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED)
		and companion_memory_after_reload.has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED),
		"both sides of A-Xiao's shared-discovery memory survive a file-backed reload"
	)
	_expect(
		is_instance_valid(companion_memory_after_reload)
		and not companion_memory_after_reload.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED),
		"reloaded companion reflection remains one-time and cannot be granted twice"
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
