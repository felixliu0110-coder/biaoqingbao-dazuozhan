extends Node
class_name LittleTimidEncounterController
## Owns one temporary run context for the root-gorge encounter.
## It does not own player motion, input routing, route proof, or persistence.

signal run_started(run_id: StringName)
signal run_aborted(run_id: StringName, reason: StringName)
signal run_finished(run_id: StringName)

@export var tether_resolver_path: NodePath = NodePath("../Mechanisms/TetherTargetResolver")
@export var near_anchor_path: NodePath = NodePath("../Mechanisms/VineConnectionTargets/NearVineTarget")
@export var far_anchor_path: NodePath = NodePath("../Mechanisms/VineConnectionTargets/FarVineTarget")
@export var root_bridge_path: NodePath = NodePath("../Mechanisms/RootBridge")
@export var wind_cycle_path: NodePath = NodePath("../Mechanisms/WindCycle")

var _tether_controller: TetherSessionController
var _resolver: TetherTargetResolver
var _player: Node3D
var _motor: CharacterMotor
var _root_bridge: RootBridgeController
var _wind_cycle: WindCycleController
var _run_sequence: int = 0
var _run_id: StringName = &""
var _run_active: bool = false
var _ready_once: bool = false


func _ready() -> void:
	_ready_once = true
	_resolve_local_targets()


func _enter_tree() -> void:
	if _ready_once:
		call_deferred("_resolve_local_targets")


func _exit_tree() -> void:
	_abort_active_run(&"scene_unloaded")
	if is_instance_valid(_tether_controller):
		_tether_controller.set_context(&"", false)


func bind_runtime(
	tether_controller: TetherSessionController,
	resolver: TetherTargetResolver,
	player: Node3D,
	motor: CharacterMotor
) -> bool:
	if not is_instance_valid(tether_controller) or not is_instance_valid(resolver):
		return false
	if not is_instance_valid(player) or not is_instance_valid(motor):
		return false
	if _run_active:
		_abort_active_run(&"runtime_rebound")
	_tether_controller = tether_controller
	_resolver = resolver
	if is_instance_valid(_root_bridge):
		_root_bridge.bind_tether_controller(_tether_controller)
	_player = player
	_motor = motor
	_resolve_local_targets()
	return true


func begin_run() -> StringName:
	if not is_instance_valid(_tether_controller) or not is_instance_valid(_resolver):
		return &""
	if not is_instance_valid(_player) or not is_instance_valid(_motor):
		return &""
	if _run_active:
		return _run_id
	_run_sequence += 1
	_run_id = StringName("little_timid_root_gorge:%d" % _run_sequence)
	_run_active = true
	_tether_controller.set_context(_run_id, true)
	if is_instance_valid(_root_bridge):
		_root_bridge.begin_run(_run_id)
	if is_instance_valid(_wind_cycle):
		_wind_cycle.begin_run(_run_id)
	run_started.emit(_run_id)
	return _run_id


func abort_run(reason: StringName = &"aborted") -> void:
	_abort_active_run(reason)


func finish_run() -> void:
	if not _run_active:
		return
	var finished_id := _run_id
	_run_active = false
	_run_id = &""
	if is_instance_valid(_tether_controller):
		_tether_controller.set_context(&"", false)
	if is_instance_valid(_wind_cycle):
		_wind_cycle.end_run(finished_id)
	if is_instance_valid(_root_bridge):
		_root_bridge.end_run()
	run_finished.emit(finished_id)


func is_run_active() -> bool:
	return _run_active


func get_run_id() -> StringName:
	return _run_id


func _resolve_local_targets() -> void:
	_root_bridge = get_node_or_null(root_bridge_path) as RootBridgeController
	_wind_cycle = get_node_or_null(wind_cycle_path) as WindCycleController
	if is_instance_valid(_wind_cycle) and not _wind_cycle.wind_state_updated.is_connected(_on_wind_state_updated):
		_wind_cycle.wind_state_updated.connect(_on_wind_state_updated)
	if is_instance_valid(_root_bridge) and is_instance_valid(_tether_controller):
		_root_bridge.bind_tether_controller(_tether_controller)
	var resolver := get_node_or_null(tether_resolver_path) as TetherTargetResolver
	if is_instance_valid(resolver):
		_resolver = resolver
	_bind_anchor(near_anchor_path)
	_bind_anchor(far_anchor_path)


func _on_wind_state_updated(phase_id: StringName, normalized_pressure: float, run_id: StringName) -> void:
	if is_instance_valid(_root_bridge):
		_root_bridge.set_wind_state(phase_id, normalized_pressure, run_id)


func _bind_anchor(path: NodePath) -> void:
	var anchor := get_node_or_null(path) as TetherableAnchor
	if is_instance_valid(anchor) and is_instance_valid(_resolver):
		anchor.bind_resolver(_resolver)


func _abort_active_run(reason: StringName) -> void:
	if not _run_active:
		return
	var aborted_id := _run_id
	_run_active = false
	_run_id = &""
	if is_instance_valid(_tether_controller):
		_tether_controller.set_context(&"", false)
	if is_instance_valid(_wind_cycle):
		_wind_cycle.end_run(aborted_id)
	if is_instance_valid(_root_bridge):
		_root_bridge.end_run()
	run_aborted.emit(aborted_id, reason)
