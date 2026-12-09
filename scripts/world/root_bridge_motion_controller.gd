extends Node
class_name RootBridgeMotionController
## Drives the authored bridge as one deterministic kinematic platform.
## Rule authority stays in RootBridgeController; this node only translates
## the current run's wind/stability facts into a small physical pitch motion.

@export var bridge_body_path: NodePath = NodePath("../../Geometry/BridgeDeck")
@export var root_bridge_path: NodePath = NodePath("../RootBridge")
@export var wind_cycle_path: NodePath = NodePath("../WindCycle")
@export_range(0.1, 30.0, 0.1) var maximum_tilt_degrees: float = 3.0
@export_range(0.0, 10.0, 0.1) var unstable_minimum_tilt_degrees: float = 0.5
@export_range(0.0, 5.0, 0.1) var stable_sway_degrees: float = 0.2
@export_range(0.05, 2.0, 0.05) var sway_frequency_hz: float = 0.28
@export_range(0.0, 5.0, 0.1) var maximum_wind_lean_degrees: float = 1.2
@export_range(0.1, 30.0, 0.1) var response_speed: float = 8.0

var _bridge_body: AnimatableBody3D
var _root_bridge: RootBridgeController
var _wind_cycle: WindCycleController
var _rest_rotation: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _current_amplitude_degrees: float = 0.0
var _current_wind_lean_degrees: float = 0.0


func _ready() -> void:
	_bridge_body = get_node_or_null(bridge_body_path) as AnimatableBody3D
	_root_bridge = get_node_or_null(root_bridge_path) as RootBridgeController
	_wind_cycle = get_node_or_null(wind_cycle_path) as WindCycleController
	if is_instance_valid(_bridge_body):
		_rest_rotation = _bridge_body.rotation


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_bridge_body) or not is_instance_valid(_root_bridge) or not is_instance_valid(_wind_cycle):
		return
	var run_id := _root_bridge.get_run_id()
	if run_id.is_empty() or _wind_cycle.get_run_id() != run_id:
		_restore_rest_pose(delta)
		return
	_elapsed += maxf(0.0, delta)
	var pressure := _wind_cycle.get_normalized_pressure()
	if _root_bridge.is_passage_stable():
		_current_amplitude_degrees = stable_sway_degrees
	else:
		_current_amplitude_degrees = lerpf(
			unstable_minimum_tilt_degrees,
			maximum_tilt_degrees,
			clampf(pressure, 0.0, 1.0)
		)
	# The mean lean follows actual wind pressure; the smaller sway remains a
	# secondary motion. Players can read a building gust before crossing.
	_current_wind_lean_degrees = pressure * maximum_wind_lean_degrees
	var phase := _elapsed * TAU * sway_frequency_hz
	var target_pitch := (
		_rest_rotation.x
		+ deg_to_rad(_current_wind_lean_degrees)
		+ sin(phase) * deg_to_rad(_current_amplitude_degrees)
	)
	var blend := 1.0 - exp(-response_speed * maxf(0.0, delta))
	_bridge_body.rotation.x = lerp_angle(_bridge_body.rotation.x, target_pitch, blend)


func get_motion_amplitude_degrees() -> float:
	return _current_amplitude_degrees


func get_bridge_body() -> AnimatableBody3D:
	return _bridge_body


func get_wind_lean_degrees() -> float:
	return _current_wind_lean_degrees


func _restore_rest_pose(delta: float) -> void:
	_current_amplitude_degrees = 0.0
	_current_wind_lean_degrees = 0.0
	_elapsed = 0.0
	var blend := 1.0 - exp(-response_speed * maxf(0.0, delta))
	_bridge_body.rotation = _bridge_body.rotation.lerp(_rest_rotation, blend)
