extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("JOURNAL_STAGE: create host")
	var host := Node.new()
	root.add_child(host)
	var flow := LevelFlow.new()
	flow.name = "LevelFlow"
	host.add_child(flow)
	var presenter := ExperienceJournalPresenter.new()
	presenter.name = "ExperienceJournalPresenter"
	presenter.level_flow_path = NodePath("../LevelFlow")
	host.add_child(presenter)
	print("JOURNAL_STAGE: await initial frame")
	await process_frame
	print("JOURNAL_STAGE: initial frame ready")

	var initial_snapshot := ProgressSnapshot.new()
	print("JOURNAL_STAGE: empty snapshot refresh")
	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED, initial_snapshot)
	_expect(presenter.get_entry_ids().is_empty(), "the journal does not invent discoveries absent from the confirmed snapshot")

	var discovered := ProgressSnapshot.new()
	discovered.confirm_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
	discovered.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY)
	discovered.confirm_milestone(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING)
	discovered.confirm_milestone(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN)
	print("JOURNAL_STAGE: discovered snapshot refresh")
	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN, discovered)
	print("JOURNAL_STAGE: discovered snapshot rendered")
	_expect(presenter.get_entry_ids().size() == 4, "the journal renders only the four confirmed experiences")
	_expect(presenter.get_entry_ids().has(&"found_quiet_echo_seed"), "a personally found optional collectible appears in the journal")
	_expect(presenter.get_entry_ids().has(&"connected_mimic_pattern"), "a derived cross-encounter discovery appears after confirmation")
	_expect(not presenter.get_entry_ids().has(&"found_root_echo_seed"), "undiscovered secrets remain absent rather than leaking their answers")

	var open_button := presenter.get_node("ExperienceJournalLayer/OpenJournalButton") as Button
	print("JOURNAL_STAGE: open journal")
	_expect(is_instance_valid(open_button), "the HUD exposes the journal entry button")
	if is_instance_valid(open_button):
		open_button.pressed.emit()
	print("JOURNAL_STAGE: journal opened")
	_expect(presenter.is_journal_open(), "the journal opens from its in-world HUD button")
	var close_button := presenter.get_node_or_null("ExperienceJournalLayer/ExperienceJournalPanel/JournalColumn/JournalHeader/CloseButton") as Button
	_expect(is_instance_valid(close_button), "the journal exposes a direct close control")
	print("JOURNAL_STAGE: close journal")
	if is_instance_valid(close_button):
		close_button.pressed.emit()
	_expect(not presenter.is_journal_open(), "the close control returns to exploration without changing progress")

	var restored := ProgressSnapshot.new()
	restored.confirm_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
	print("JOURNAL_STAGE: restore snapshot")
	flow.progress_restored.emit(restored)
	_expect(presenter.get_entry_ids().size() == 1, "restoring an older snapshot removes entries that are no longer confirmed")
	_expect(presenter.get_entry_ids()[0] == &"found_quiet_echo_seed", "the restored journal reflects the authoritative saved facts")

	print("JOURNAL_STAGE: cleanup")
	host.queue_free()
	await process_frame
	print("Experience journal presenter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
