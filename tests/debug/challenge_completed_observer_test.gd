extends SceneTree

class FakeSnapshot extends RefCounted:
	var physics_tick: int = 42
	var grounded: bool = true
	var motion_locked: bool = false
	var falling_out_of_bounds: bool = false
	var floor_normal: Vector3 = Vector3.UP
	var grounded_ticks: int = 6
	var floor_collider_id: int = 987
	var velocity_snapshot: Vector3 = Vector3(1.0, 0.0, -2.0)


class FakeMotor extends Node:
	var snapshot := FakeSnapshot.new()
	func get_snapshot() -> FakeSnapshot:
		return snapshot


class FakeEncounter extends Node:
	signal challenge_completed(route_id: StringName, run_id: StringName, contribution_ids: Array[StringName])
	func is_run_active() -> bool: return true
	func get_run_id() -> StringName: return &"run_test_01"
	func get_selected_route_id() -> StringName: return &"direct_bridge"
	func get_completed_route_id() -> StringName: return &"direct_bridge"
	func get_current_gate_id() -> StringName: return &"east_landing_gate"
	func get_observation_classification() -> String: return "WINDOW_MISS"


class FakeBridge extends Node:
	func get_state() -> int: return 3
	func is_passage_stable() -> bool: return true
	func get_run_id() -> StringName: return &"run_test_01"


class FakeWind extends Node:
	func is_active() -> bool: return true
	func get_run_id() -> StringName: return &"run_test_01"
	func get_phase_id() -> StringName: return &"WEAK"
	func get_normalized_pressure() -> float: return 0.18


class FakeCompanion extends Node:
	func get_state() -> int: return 5
	func get_run_id() -> StringName: return &"run_test_01"
	func has_received_anchor_signal() -> bool: return true
	func is_anchor_fact_active() -> bool: return true
	func get_waypoint_index() -> int: return 2
	func get_tether_tension() -> float: return 0.35


class FakeTetherSnapshot extends RefCounted:
	var session_id: StringName = &"tether_test_01"
	var context_id: StringName = &"run_test_01"
	var target_id: StringName = &"little_timid_far_vine"
	var active: bool = true
	var physics_tick: int = 41
	var distance: float = 5.5
	var normalized_tension: float = 0.35
	var validity: StringName = &"valid"


class FakeTether extends Node:
	var snapshot := FakeTetherSnapshot.new()
	func get_last_snapshot() -> FakeTetherSnapshot:
		return snapshot


var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host_source_file := FileAccess.open("res://scripts/world/chapter01_encounter_host.gd", FileAccess.READ)
	var host_source := host_source_file.get_as_text() if is_instance_valid(host_source_file) else ""
	if is_instance_valid(host_source_file):
		host_source_file.close()
	_expect(host_source.contains("if not OS.is_debug_build()"), "host debug entry is guarded by the engine debug-build flag")
	_expect(host_source.contains('load("res://scripts/debug/challenge_completed_observer.gd")'), "observer is loaded dynamically rather than as a static scene dependency")
	_expect(not host_source.contains('preload("res://scripts/debug/challenge_completed_observer.gd")'), "release scene scripts do not preload the debug logger")
	_expect(host_source.contains("var _debug_challenge_observer: Node"), "host retains the debug observer instance for its lifetime")
	_expect(host_source.find("_install_debug_challenge_observer()") < host_source.find("_encounter.challenge_completed.connect(_on_challenge_completed)"), "observer subscribes before the host handler tears down the completed run")
	var workflow_file := FileAccess.open("res://.github/workflows/godot-input-validation.yml", FileAccess.READ)
	var workflow_source := workflow_file.get_as_text() if is_instance_valid(workflow_file) else ""
	if is_instance_valid(workflow_file):
		workflow_file.close()
	_expect(workflow_source.contains("Run debug challenge completion observer tests"), "observer test is registered in the Godot runtime CI workflow")

	var frame_overlay_file := FileAccess.open("res://scripts/debug/frame_time_debug_overlay.gd", FileAccess.READ)
	var frame_overlay_source := frame_overlay_file.get_as_text() if is_instance_valid(frame_overlay_file) else ""
	if is_instance_valid(frame_overlay_file):
		frame_overlay_file.close()
	_expect(frame_overlay_source.contains("Engine.get_frames_per_second()"), "frame timing overlay reports engine FPS")
	_expect(frame_overlay_source.contains("Performance.TIME_PROCESS"), "frame timing overlay reports process time")
	_expect(frame_overlay_source.contains("Performance.TIME_PHYSICS_PROCESS"), "frame timing overlay reports physics time")
	_expect(frame_overlay_source.contains("OS.is_debug_build()"), "frame timing overlay is restricted to debug builds")
	var main_scene_file := FileAccess.open("res://scenes/first_encounter_graybox.tscn", FileAccess.READ)
	var main_scene_source := main_scene_file.get_as_text() if is_instance_valid(main_scene_file) else ""
	if is_instance_valid(main_scene_file):
		main_scene_file.close()
	_expect(host_source.contains('load("res://scripts/debug/frame_time_debug_overlay.gd")'), "frame timing overlay is dynamically loaded by the debug host")
	_expect(not main_scene_source.contains("frame_time_debug_overlay.gd"), "release scene has no static frame timing overlay dependency")

	var observer_script := load("res://scripts/debug/challenge_completed_observer.gd") as Script
	_expect(is_instance_valid(observer_script), "debug challenge observer script loads in a debug test run")
	var observer_source_file := FileAccess.open("res://scripts/debug/challenge_completed_observer.gd", FileAccess.READ)
	var observer_source := observer_source_file.get_as_text() if is_instance_valid(observer_source_file) else ""
	if is_instance_valid(observer_source_file):
		observer_source_file.close()
	_expect(not observer_source.contains("_observed_grounded_ticks"), "observer does not synthesize a parallel grounded counter")
	_expect(observer_source.contains('grounded_ticks", 0'), "observer reads the authoritative grounded tick field")
	var motor_snapshot_file := FileAccess.open("res://scripts/player/motor_snapshot.gd", FileAccess.READ)
	var motor_snapshot_source := motor_snapshot_file.get_as_text() if is_instance_valid(motor_snapshot_file) else ""
	if is_instance_valid(motor_snapshot_file):
		motor_snapshot_file.close()
	_expect(motor_snapshot_source.contains("var grounded_ticks: int"), "motor snapshot publishes authoritative grounded ticks")
	var motor_file := FileAccess.open("res://scripts/player/character_motor.gd", FileAccess.READ)
	var motor_source := motor_file.get_as_text() if is_instance_valid(motor_file) else ""
	if is_instance_valid(motor_file):
		motor_file.close()
	_expect(motor_source.contains("func get_grounded_ticks() -> int"), "motor exposes its authoritative grounded tick counter")
	var encounter_file := FileAccess.open("res://scripts/world/little_timid_encounter_controller.gd", FileAccess.READ)
	var encounter_source := encounter_file.get_as_text() if is_instance_valid(encounter_file) else ""
	if is_instance_valid(encounter_file):
		encounter_file.close()
	_expect(encounter_source.contains("func get_current_gate_id() -> StringName"), "encounter exposes its current expected gate")
	_expect(encounter_source.contains("func get_observation_classification() -> String"), "encounter exposes its sampling classification")
	var companion_file := FileAccess.open("res://scripts/characters/little_timid_companion.gd", FileAccess.READ)
	var companion_source := companion_file.get_as_text() if is_instance_valid(companion_file) else ""
	if is_instance_valid(companion_file):
		companion_file.close()
	_expect(companion_source.contains("func has_received_anchor_signal() -> bool"), "companion exposes signal receipt independently from active anchor state")
	if not is_instance_valid(observer_script):
		quit(1)
		return

	var output_path := "user://challenge_completed_observer_test.jsonl"
	var absolute_path := ProjectSettings.globalize_path(output_path)
	if FileAccess.file_exists(absolute_path):
		DirAccess.remove_absolute(absolute_path)

	var encounter := FakeEncounter.new()
	var player := Node3D.new()
	player.position = Vector3(3.0, 1.0, -4.0)
	var motor := FakeMotor.new()
	var bridge := FakeBridge.new()
	var wind := FakeWind.new()
	var companion := FakeCompanion.new()
	var tether := FakeTether.new()
	var observer := observer_script.new() as Node
	observer.set("log_file_path", output_path)
	root.add_child(encounter)
	root.add_child(player)
	root.add_child(motor)
	root.add_child(bridge)
	root.add_child(wind)
	root.add_child(companion)
	root.add_child(tether)
	root.add_child(observer)

	_expect(bool(observer.call("bind", encounter, player, motor, bridge, companion, tether, wind)),
		"observer binds to the confirmed event and read-only context providers")
	_expect(encounter.is_connected("challenge_completed", Callable(observer, "_on_challenge_completed")),
		"observer subscribes as an independent challenge_completed listener")

	var contributions: Array[StringName] = [&"little_timid_fixed_anchor"]
	encounter.challenge_completed.emit(&"direct_bridge", &"run_test_01", contributions)
	_expect(FileAccess.file_exists(absolute_path), "one confirmed event creates the local JSONL log")
	var lines := _read_lines(absolute_path)
	_expect(lines.size() == 1, "one challenge_completed event appends exactly one record")
	var record: Dictionary = JSON.parse_string(lines[0]) if not lines.is_empty() else {}
	_expect(record.get("event", {}).get("name", "") == "challenge_completed", "record identifies only the confirmed challenge completion event")
	_expect(record.get("event", {}).get("route_id", "") == "direct_bridge", "record preserves the confirmed route id")
	_expect(record.get("event", {}).get("run_id", "") == "run_test_01", "record preserves the confirmed run id")
	_expect(record.get("event", {}).get("contribution_ids", []) == ["little_timid_fixed_anchor"], "record copies the confirmed contribution ids")
	_expect(record.get("context", {}).get("bridge", {}).get("passage_stable", false), "record captures bridge stability without changing it")
	_expect(record.get("context", {}).get("wind", {}).get("normalized_pressure", -1.0) == 0.18, "record captures the read-only wind pressure")
	_expect(record.get("context", {}).get("companion", {}).get("anchor_fact_active", false), "record captures the confirmed companion anchor fact")
	_expect(record.get("context", {}).get("player", {}).get("motor", {}).get("floor_collider_id", 0) == 987, "record captures the motor's immutable floor collider fact")
	_expect(record.get("context", {}).get("player", {}).get("motor", {}).get("grounded_ticks", 0) == 6, "record captures consecutive grounded ticks")
	_expect(record.get("context", {}).get("encounter", {}).get("current_gate", "") == "east_landing_gate", "record captures the current route gate")
	_expect(record.get("context", {}).get("classification", "") == "WINDOW_MISS", "record preserves a supported diagnostic classification")
	_expect(record.get("context", {}).get("companion", {}).get("companion_anchor_received", false), "record distinguishes anchor receipt from the active anchor fact")
	_expect(record.get("context", {}).get("tether", {}).get("target_id", "") == "little_timid_far_vine", "record captures the last read-only tether target")
	_expect(record.get("context", {}).get("tether", {}).get("tether_target_valid", false), "record explicitly marks a valid tether target")
	_expect(contributions == [&"little_timid_fixed_anchor"], "recording does not mutate the emitted contribution array")

	var empty: Array[StringName] = []
	encounter.challenge_completed.emit(&"observation_detour", &"run_test_02", empty)
	lines = _read_lines(absolute_path)
	_expect(lines.size() == 2, "a later confirmed event appends rather than overwrites the log")
	var second: Dictionary = JSON.parse_string(lines[1]) if lines.size() > 1 else {}
	_expect(second.get("event", {}).get("route_id", "") == "observation_detour", "each line retains its own event payload")

	var observer_callback := Callable(observer, "_on_challenge_completed")
	observer.queue_free()
	await process_frame
	_expect(not encounter.is_connected("challenge_completed", observer_callback),
		"observer disconnects cleanly when its debug node is freed")
	encounter.queue_free()
	player.queue_free()
	motor.queue_free()
	bridge.queue_free()
	wind.queue_free()
	companion.queue_free()
	tether.queue_free()
	await process_frame

	print("Challenge completed observer tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _read_lines(path: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if not is_instance_valid(file):
		return PackedStringArray()
	var content := file.get_as_text()
	file.close()
	return content.strip_edges().split("\n", false)


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
