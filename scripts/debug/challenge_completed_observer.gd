extends Node
## Debug-only, read-only observer for the confirmed challenge_completed fact.
## This node never calls gameplay mutators and writes only to the local user:// directory.

@export var log_file_path: String = "user://debug/challenge_completed.jsonl"

var _encounter: Node
var _player: Node3D
var _motor: Node
var _bridge: Node
var _companion: Node
var _tether: Node
var _wind: Node


func bind(
	encounter: Node,
	player: Node3D,
	motor: Node,
	bridge: Node,
	companion: Node,
	tether: Node,
	wind: Node
) -> bool:
	if not OS.is_debug_build():
		return false
	if not is_instance_valid(encounter) or not is_instance_valid(player):
		return false
	if not encounter.has_signal("challenge_completed"):
		return false
	_encounter = encounter
	_player = player
	_motor = motor
	_bridge = bridge
	_companion = companion
	_tether = tether
	_wind = wind
	var callback := Callable(self, "_on_challenge_completed")
	if not _encounter.is_connected("challenge_completed", callback):
		_encounter.connect("challenge_completed", callback)
	return true


func _exit_tree() -> void:
	if is_instance_valid(_encounter):
		var callback := Callable(self, "_on_challenge_completed")
		if _encounter.is_connected("challenge_completed", callback):
			_encounter.disconnect("challenge_completed", callback)


func _on_challenge_completed(
	route_id: StringName,
	run_id: StringName,
	contribution_ids: Array[StringName]
) -> void:
	if not OS.is_debug_build():
		return
	var record := {
		"event": {
			"name": "challenge_completed",
			"route_id": String(route_id),
			"run_id": String(run_id),
			"contribution_ids": _string_names_to_array(contribution_ids)
		},
		"observed_at": {
			"utc": Time.get_datetime_string_from_system(true),
			"monotonic_usec": Time.get_ticks_usec(),
			"process_frame": Engine.get_process_frames(),
			"physics_frame": Engine.get_physics_frames()
		},
		"context": _capture_read_only_context()
	}
	if not _append_record(record):
		push_warning("ChallengeCompletedObserver: could not append the debug observation record.")


func _capture_read_only_context() -> Dictionary:
	var context := {
		"scene_path": "",
		"encounter": {},
		"player": {},
		"bridge": {},
		"wind": {},
		"companion": {},
		"tether": {}
	}
	var tree := get_tree()
	if is_instance_valid(tree) and is_instance_valid(tree.current_scene):
		context["scene_path"] = tree.current_scene.scene_file_path
	if is_instance_valid(_encounter):
		context["encounter"] = {
			"run_active": bool(_read(_encounter, "is_run_active", false)),
			"run_id": String(_read(_encounter, "get_run_id", &"")),
			"selected_route_id": String(_read(_encounter, "get_selected_route_id", &"")),
			"completed_route_id": String(_read(_encounter, "get_completed_route_id", &""))
		}
	if is_instance_valid(_player):
		context["player"] = {
			"position": _vector3_to_dict(_player.global_position),
			"motor": _capture_motor_snapshot()
		}
	if is_instance_valid(_bridge):
		var bridge_state := int(_read(_bridge, "get_state", -1))
		context["bridge"] = {
			"state": bridge_state,
			"state_name": _bridge_state_name(bridge_state),
			"passage_stable": bool(_read(_bridge, "is_passage_stable", false)),
			"run_id": String(_read(_bridge, "get_run_id", &""))
		}
	if is_instance_valid(_wind):
		context["wind"] = {
			"active": bool(_read(_wind, "is_active", false)),
			"run_id": String(_read(_wind, "get_run_id", &"")),
			"phase_id": String(_read(_wind, "get_phase_id", &"")),
			"normalized_pressure": float(_read(_wind, "get_normalized_pressure", 0.0))
		}
	if is_instance_valid(_companion):
		var companion_state := int(_read(_companion, "get_state", -1))
		context["companion"] = {
			"state": companion_state,
			"state_name": _companion_state_name(companion_state),
			"run_id": String(_read(_companion, "get_run_id", &"")),
			"anchor_fact_active": bool(_read(_companion, "is_anchor_fact_active", false)),
			"waypoint_index": int(_read(_companion, "get_waypoint_index", -1)),
			"tether_tension": float(_read(_companion, "get_tether_tension", 0.0))
		}
	if is_instance_valid(_tether):
		context["tether"] = _capture_tether_snapshot()
	return context


func _capture_motor_snapshot() -> Dictionary:
	if not is_instance_valid(_motor) or not _motor.has_method("get_snapshot"):
		return {}
	var snapshot: Variant = _motor.call("get_snapshot")
	if not is_instance_valid(snapshot):
		return {}
	return {
		"physics_tick": int(snapshot.get("physics_tick")),
		"grounded": bool(snapshot.get("grounded")),
		"motion_locked": bool(snapshot.get("motion_locked")),
		"falling_out_of_bounds": bool(snapshot.get("falling_out_of_bounds")),
		"floor_normal": _vector3_to_dict(snapshot.get("floor_normal")),
		"floor_collider_id": int(snapshot.get("floor_collider_id")),
		"velocity": _vector3_to_dict(snapshot.get("velocity_snapshot"))
	}


func _capture_tether_snapshot() -> Dictionary:
	if not _tether.has_method("get_last_snapshot"):
		return {}
	var snapshot: Variant = _tether.call("get_last_snapshot")
	if not is_instance_valid(snapshot):
		return {}
	return {
		"session_id": String(snapshot.get("session_id")),
		"context_id": String(snapshot.get("context_id")),
		"target_id": String(snapshot.get("target_id")),
		"active": bool(snapshot.get("active")),
		"physics_tick": int(snapshot.get("physics_tick")),
		"distance": float(snapshot.get("distance")),
		"normalized_tension": float(snapshot.get("normalized_tension")),
		"validity": String(snapshot.get("validity"))
	}


func _append_record(record: Dictionary) -> bool:
	var absolute_path := ProjectSettings.globalize_path(log_file_path)
	var directory_path := absolute_path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(directory_path) != OK and not DirAccess.dir_exists_absolute(directory_path):
		return false
	var file := FileAccess.open(absolute_path, FileAccess.READ_WRITE if FileAccess.file_exists(absolute_path) else FileAccess.WRITE_READ)
	if not is_instance_valid(file):
		return false
	file.seek_end()
	file.store_line(JSON.stringify(record))
	file.flush()
	file.close()
	return true


func _read(source: Object, method_name: StringName, fallback: Variant) -> Variant:
	if not is_instance_valid(source) or not source.has_method(method_name):
		return fallback
	return source.call(method_name)


func _vector3_to_dict(value: Variant) -> Dictionary:
	if value is Vector3:
		return {"x": value.x, "y": value.y, "z": value.z}
	return {}


func _string_names_to_array(values: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(String(value))
	return result


func _bridge_state_name(state: int) -> String:
	match state:
		0: return "UNSTABLE"
		1: return "PLAYER_TENSIONED"
		2: return "COMPANION_ANCHORED"
		3: return "PASSAGE_STABLE"
		4: return "RECOVERING"
	return "UNKNOWN"


func _companion_state_name(state: int) -> String:
	match state:
		0: return "OBSERVING"
		1: return "ALERTED"
		2: return "SIGNALING"
		3: return "APPROACHING_ANCHOR"
		4: return "ANCHORING"
		5: return "FIXED_ANCHOR_ACTIVE"
		6: return "RECOVERING"
	return "UNKNOWN"
