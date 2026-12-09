extends SceneTree

class RejectingSaveRepository extends Node:
	func save_snapshot(_snapshot: ProgressSnapshot) -> bool:
		return false


class AcceptingSaveRepository extends Node:
	func save_snapshot(_snapshot: ProgressSnapshot) -> bool:
		return true


var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var flow := LevelFlow.new()
	flow._snapshot = ProgressSnapshot.new()
	var rejecting_repository := RejectingSaveRepository.new()
	var accepting_repository := AcceptingSaveRepository.new()
	flow._save_repository = rejecting_repository
	var failures: Array[StringName] = []
	var completion_events: Array[int] = []
	var saved_events: Array[int] = []
	flow.progress_save_failed.connect(func(reason: StringName): failures.append(reason))
	flow.level_completed.connect(func(_snapshot: ProgressSnapshot): completion_events.append(1))
	flow.level_completion_saved.connect(func(_snapshot: ProgressSnapshot): saved_events.append(1))

	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
		"valid high-platform fact completes the current run even if persistence fails"
	)
	_expect(flow.is_level_completed(), "in-memory run completion remains authoritative")
	_expect(not flow.is_level_completion_saved(), "failed persistence is not reported as saved")
	_expect(flow.is_progress_dirty(), "failed persistence retains dirty progress for retry")
	_expect(failures == [&"save_failed"], "save failure is surfaced to the caller")
	_expect(completion_events.size() == 1, "current-run completion is announced exactly once")
	_expect(saved_events.is_empty(), "failed save emits no persisted-completion event")

	flow._save_repository = accepting_repository
	_expect(flow.retry_save_progress(), "dirty completion can be persisted by an explicit retry")
	_expect(not flow.is_progress_dirty(), "successful retry clears dirty progress")
	_expect(flow.is_level_completion_saved(), "successful retry marks completion as persisted")
	_expect(saved_events.size() == 1, "successful persistence emits one saved-completion event")
	_expect(flow.retry_save_progress(), "retrying a clean snapshot is an idempotent no-op")
	_expect(saved_events.size() == 1, "clean retry does not emit duplicate saved events")
	_expect(
		not flow.confirm_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM),
		"duplicate completion fact is rejected"
	)
	_expect(completion_events.size() == 1, "duplicate completion fact cannot announce completion twice")

	flow._save_repository = rejecting_repository
	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED),
		"a later confirmed milestone remains in memory when its save fails"
	)
	_expect(flow.is_progress_dirty(), "later save failure marks the complete snapshot dirty")
	flow._save_repository = accepting_repository
	flow._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	_expect(
		not flow.is_progress_dirty(),
		"returning application focus automatically retries the dirty snapshot"
	)
	_expect(
		flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_ACTIVATED),
		"focus-triggered save retry retains all confirmed milestones"
	)

	flow._save_repository = rejecting_repository
	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
		"mobile-resume probe records another confirmed milestone before persistence fails"
	)
	flow._save_repository = accepting_repository
	flow._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await process_frame
	_expect(
		not flow.is_progress_dirty(),
		"Android application-resumed notification automatically retries dirty progress"
	)
	_expect(
		flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SEED_LANDED_VALID),
		"resume-triggered retry retains the newly confirmed seed milestone"
	)

	flow._save_repository = rejecting_repository
	_expect(
		flow.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO),
		"application-pause probe records a confirmed milestone before persistence fails"
	)
	flow._save_repository = accepting_repository
	flow._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_expect(
		not flow.is_progress_dirty(),
		"Android application-paused notification synchronously retries dirty progress"
	)
	_expect(
		flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_MET_A_XIAO),
		"pause-triggered save retains the newly confirmed relationship milestone"
	)

	# Cross-encounter pattern discoveries are derived only after both source facts exist.
	var pattern_flow := LevelFlow.new()
	pattern_flow._snapshot = ProgressSnapshot.new()
	pattern_flow._save_repository = accepting_repository
	var pattern_events: Array[StringName] = []
	pattern_flow.milestone_confirmed.connect(
		func(milestone_id: StringName, _snapshot: ProgressSnapshot) -> void:
			pattern_events.append(milestone_id)
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO),
		"the first misread experience is recorded independently"
	)
	_expect(
		not pattern_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN),
		"one experience alone cannot unlock a cross-encounter conclusion"
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD),
		"the second misread experience is recorded independently"
	)
	_expect(
		pattern_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN),
		"the shared misread pattern is derived when both authored experiences are confirmed"
	)
	_expect(
		pattern_events.count(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN) == 1,
		"the shared misread conclusion emits exactly one discovery event"
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY),
		"the stale-copy experience is recorded independently"
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING),
		"the player-confirmed true landing is recorded independently"
	)
	_expect(
		pattern_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN),
		"the mimic pattern is derived from stale copying and the player's verified alternative"
	)

	_expect(
		pattern_events.count(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN) == 1,
		"the mimic conclusion emits exactly one discovery event"
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION),
		"the village's player-caused mutual correction is accepted as a known durable fact"
	)
	_expect(
		pattern_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION),
		"the mutual-correction fact remains in the progress snapshot"
	)
	_expect(
		pattern_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_SHARED_CORRECTION),
		"A-Xiao can record reflecting on the shared correction after hearing about it"
	)
	pattern_flow.free()
	await process_frame

	flow._save_repository = null
	flow._snapshot = null
	flow.free()
	rejecting_repository.free()
	accepting_repository.free()
	await process_frame

	print("")
	print("LevelFlow save transaction tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
