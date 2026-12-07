extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node.new()
	root.add_child(host)
	var flow := LevelFlow.new()
	flow.name = "LevelFlow"
	host.add_child(flow)
	var label := Label.new()
	label.name = "DiscoveryToast"
	host.add_child(label)
	var presenter := DiscoveryFeedbackPresenter.new()
	presenter.name = "Presenter"
	presenter.level_flow_path = NodePath("../LevelFlow")
	presenter.discovery_label_path = NodePath("../DiscoveryToast")
	host.add_child(presenter)
	await process_frame

	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO, ProgressSnapshot.new())
	_expect(not label.visible, "ordinary observation milestones do not produce a collectible toast")
	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED, ProgressSnapshot.new())
	_expect(label.visible, "a newly found optional collectible produces immediate visible feedback")
	_expect(label.text.contains("静息回声种"), "the toast identifies the discovery without revealing undiscovered content")
	_expect(label.text.contains("自己的节奏"), "the toast reinforces the encounter's observation-and-timing theme")
	presenter._on_milestone_confirmed(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED, ProgressSnapshot.new())
	_expect(label.visible and label.text.contains("静息回声种"), "repeated presentation refreshes the same toast rather than stacking duplicate panels")
	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY, ProgressSnapshot.new())
	_expect(label.visible and label.text.contains("旧落点"), "the mimic discovery receives its own short discovery toast")
	_expect(label.text.contains("没记住条件"), "the second discovery communicates the causal mistake rather than only naming the character")
	flow.milestone_confirmed.emit(LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING, ProgressSnapshot.new())
	_expect(label.visible and label.text.contains("真正的落点"), "the player receives a discovery toast after physically confirming the current landing condition")

	host.queue_free()
	await process_frame
	print("Discovery feedback presenter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
