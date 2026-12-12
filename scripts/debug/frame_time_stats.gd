extends RefCounted
class_name FrameTimeStats
## Deterministic frame-time aggregation. No gameplay dependencies.

const BUDGET_60_MS := 16.7
const BUDGET_30_MS := 33.3
const SCENARIOS := {
	"normal_move_stop": "普通移动与停止",
	"jump_land": "连续跳跃与落地",
	"move_camera": "移动与镜头转向",
	"village_npc": "村落 NPC 与同伴活动",
	"long_run": "长时间运行与温度变化",
}

var _samples: Array[float] = []
var _over_60 := 0
var _over_30 := 0
var _started_unix := 0
var _ended_unix := 0
var _started_at_iso := ""
var _ended_at_iso := ""
var _started_ticks_usec := 0
var _ended_ticks_usec := 0
var _temperature_start := "N/A"
var _temperature_end := "N/A"
var _scene_name := ""
var _scene_stage := ""
var _scenario_id := ""
var _sampling := false
var _records: Array[Dictionary] = []


func start(scene_name: String, scene_stage: String, scenario_id: String, temperature: String = "N/A") -> void:
	_samples.clear()
	_over_60 = 0
	_over_30 = 0
	_started_unix = int(Time.get_unix_time_from_system())
	_started_at_iso = Time.get_datetime_string_from_system(false)
	_ended_unix = 0
	_ended_at_iso = ""
	_started_ticks_usec = Time.get_ticks_usec()
	_ended_ticks_usec = 0
	_temperature_start = temperature if not temperature.is_empty() else "N/A"
	_temperature_end = "N/A"
	_scene_name = scene_name
	_scene_stage = scene_stage
	_scenario_id = scenario_id
	_sampling = true


func stop(temperature: String = "N/A") -> void:
	if not _sampling:
		return
	_sampling = false
	_ended_unix = int(Time.get_unix_time_from_system())
	_ended_at_iso = Time.get_datetime_string_from_system(false)
	_ended_ticks_usec = Time.get_ticks_usec()
	_temperature_end = temperature if not temperature.is_empty() else "N/A"


func is_sampling() -> bool:
	return _sampling


func add_frame(frame_ms: float) -> void:
	if not _sampling or not is_finite(frame_ms) or frame_ms <= 0.0:
		return
	_samples.append(frame_ms)
	if frame_ms > BUDGET_60_MS:
		_over_60 += 1
	if frame_ms > BUDGET_30_MS:
		_over_30 += 1


func clear() -> void:
	_sampling = false
	_samples.clear()
	_over_60 = 0
	_over_30 = 0
	_started_unix = 0
	_ended_unix = 0
	_started_at_iso = ""
	_ended_at_iso = ""
	_started_ticks_usec = 0
	_ended_ticks_usec = 0
	_temperature_start = "N/A"
	_temperature_end = "N/A"
	_records.clear()


func snapshot() -> Dictionary:
	var sorted := _samples.duplicate()
	sorted.sort()
	var count := sorted.size()
	var p50 := _percentile(sorted, 0.50)
	var p95 := _percentile(sorted, 0.95)
	var p99 := _percentile(sorted, 0.99)
	var low_fps := _one_percent_low_fps(sorted)
	var duration := 0.0
	if _started_ticks_usec > 0:
		var end_ticks := _ended_ticks_usec if _ended_ticks_usec > 0 else Time.get_ticks_usec()
		duration = float(end_ticks - _started_ticks_usec) / 1000000.0
	return {
		"scenario_id": _scenario_id,
		"scenario_name": str(SCENARIOS.get(_scenario_id, _scenario_id)),
		"scene_name": _scene_name,
		"scene_stage": _scene_stage,
		"sample_count": count,
		"sampling": _sampling,
		"duration_seconds": duration,
		"started_at_unix": _started_unix,
		"ended_at_unix": _ended_unix,
		"started_at": _started_at_iso,
		"ended_at": _ended_at_iso,
		"temperature_start": _temperature_start,
		"temperature_end": _temperature_end,
		"fps_1_percent_low": low_fps,
		"frame_ms_p50": p50,
		"frame_ms_p95": p95,
		"frame_ms_p99": p99,
		"frame_ms_max": sorted[count - 1] if count > 0 else 0.0,
		"over_16_7ms_count": _over_60,
		"over_16_7ms_ratio": float(_over_60) / float(count) if count > 0 else 0.0,
		"over_33_3ms_count": _over_30,
		"over_33_3ms_ratio": float(_over_30) / float(count) if count > 0 else 0.0,
	}


func save_scenario_record() -> Dictionary:
	var record := snapshot()
	if not SCENARIOS.has(_scenario_id):
		return {}
	_records.append(record.duplicate(true))
	return record


func get_records() -> Array[Dictionary]:
	return _records.duplicate(true)


func export_json() -> String:
	return JSON.stringify({
		"schema_version": 1,
		"exported_at_unix": int(Time.get_unix_time_from_system()),
		"records": _records.duplicate(true),
		"current": snapshot(),
	}, "\t")


func _one_percent_low_fps(sorted: Array[float]) -> float:
	if sorted.is_empty():
		return 0.0
	var slow_count := maxi(1, int(ceil(float(sorted.size()) * 0.01)))
	var total := 0.0
	for index in range(sorted.size() - slow_count, sorted.size()):
		total += sorted[index]
	var average_slowest_ms := total / float(slow_count)
	return 1000.0 / average_slowest_ms if average_slowest_ms > 0.0 else 0.0


func _percentile(sorted: Array[float], percentile: float) -> float:
	if sorted.is_empty():
		return 0.0
	var index := clampi(int(ceil(percentile * float(sorted.size()))) - 1, 0, sorted.size() - 1)
	return sorted[index]
