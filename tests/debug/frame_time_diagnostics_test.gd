extends SceneTree

const StatsScript = preload("res://scripts/debug/frame_time_stats.gd")
var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var stats := StatsScript.new()
	stats.start("first_encounter_graybox", "normal_move_stop", "normal_move_stop", "N/A")
	stats.add_frame(10.0)
	stats.add_frame(16.7)
	stats.add_frame(20.0)
	stats.add_frame(40.0)
	stats.stop("N/A")
	var data: Dictionary = stats.snapshot()
	_expect(data.sample_count == 4, "frame sampler counts valid samples")
	_expect(is_equal_approx(data.frame_ms_p50, 16.7), "P50 uses nearest-rank percentile")
	_expect(is_equal_approx(data.frame_ms_p95, 40.0) and is_equal_approx(data.frame_ms_p99, 40.0), "P95 and P99 retain the long-tail frame")
	_expect(is_equal_approx(data.fps_1_percent_low, 25.0), "1% Low FPS is derived from P99 frame time")
	_expect(data.frame_ms_max == 40.0, "maximum frame time is retained")
	_expect(data.over_16_7ms_count == 2 and data.over_33_3ms_count == 1, "60 and 30 FPS budget overrun counts are correct")
	_expect(is_equal_approx(data.over_16_7ms_ratio, 0.5) and is_equal_approx(data.over_33_3ms_ratio, 0.25), "budget overrun ratios use the sample count")
	_expect(data.temperature_start == "N/A" and data.temperature_end == "N/A", "unavailable device temperature remains N/A")
	_expect(data.scene_name == "first_encounter_graybox" and data.scene_stage == "normal_move_stop", "scene name and stage are captured")
	_expect(data.sample_count == 4 and data.started_at_unix > 0, "sample count and timestamp are recorded")
	stats.save_scenario_record()
	_expect(stats.get_records().size() == 1, "first scenario record is stored independently")
	for scenario_id in StatsScript.SCENARIOS:
		stats.start("first_encounter_graybox", scenario_id, scenario_id, "N/A")
		stats.add_frame(12.0)
		stats.stop("N/A")
		stats.save_scenario_record()
	_expect(stats.get_records().size() == 6, "all five retest scenarios can be stored independently")
	var exported := stats.export_json()
	var parsed: Dictionary = JSON.parse_string(exported)
	_expect(parsed.records.size() == 6 and parsed.current.scenario_id == "long_run", "export contains all scenario records and current snapshot")
	stats.clear()
	_expect(stats.snapshot().sample_count == 0 and stats.get_records().is_empty(), "clear removes samples and saved scenario records")
	stats.start("scene", "stage", "jump_land")
	stats.add_frame(8.0)
	_expect(stats.snapshot().sample_count == 1 and stats.snapshot().sampling, "restart begins a fresh independent sampling window")
	stats.stop()
	stats.add_frame(9.0)
	_expect(stats.snapshot().sample_count == 1, "stopped sampling rejects subsequent frames")
	print("Frame time diagnostics tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
