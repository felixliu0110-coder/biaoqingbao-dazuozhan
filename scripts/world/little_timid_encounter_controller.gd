extends Node
class_name LittleTimidEncounterController
## Owns one temporary run context for the root-gorge encounter.
## It does not own player motion, input routing, route proof, or persistence.

signal run_started(run_id: StringName)
signal run_aborted(run_id: StringName, reason: StringName)
signal run_finished(run_id: StringName)
signal route_evidence_completed(route_id: StringName, run_id: StringName)
signal stable_passage_committed(run_id: StringName)
signal challenge_completed(route_id: StringName, run_id: StringName, contribution_ids: Array[StringName])
signal challenge_completion_rejected(route_id: StringName, run_id: StringName, reason: StringName)

@export var tether_resolver_path: NodePath = NodePath("../Mechanisms/TetherTargetResolver")
@export var near_anchor_path: NodePath = NodePath("../Mechanisms/VineConnectionTargets/NearVineTarget")
@export var far_anchor_path: NodePath = NodePath("../Mechanisms/VineConnectionTargets/FarVineTarget")
@export var root_bridge_path: NodePath = NodePath("../Mechanisms/RootBridge")
@export var wind_cycle_path: NodePath = NodePath("../Mechanisms/WindCycle")
@export var companion_path: NodePath = NodePath("../../Characters/LittleTimid")
@export var route_gate_root_path: NodePath = NodePath("../Gates")
@export_range(1, 10, 1) var required_grounded_ticks: int = 2

var _tether_controller: TetherSessionController
var _resolver: TetherTargetResolver
var _player: Node3D
var _motor: CharacterMotor
var _root_bridge: RootBridgeController
var _wind_cycle: WindCycleController
var _companion: LittleTimidCompanion
var _run_sequence: int = 0
var _run_id: StringName = &""
var _run_active: bool = false
var _ready_once: bool = false
var _route_sequence := EncounterRouteSequence.new()
var _route_gates: Dictionary = {}
var _route_floor_collider_ids: Dictionary = {}
var _route_configuration_valid: bool = false
var _last_motor_tick: int = -1
var _previous_player_position: Vector3 = Vector3.ZERO
var _previous_grounded: bool = false
var _previous_floor_normal: Vector3 = Vector3.UP
var _previous_floor_collider_id: int = 0
var _grounded_stable_ticks: int = 0
var _observation_classification: String = "UNKNOWN"
# A valid stable passage is proven at bridge_commit and remains valid through east_exit.
# The live tether may naturally end after the player has safely crossed the bridge.
var _stable_passage_proven_run_id: StringName = &""


func _ready() -> void:
	_ready_once = true
	_resolve_local_targets()


func _enter_tree() -> void:
	if _ready_once:
		call_deferred("_resolve_local_targets")


func _exit_tree() -> void:
	_abort_active_run(&"scene_unloaded")
	_disconnect_motor_signals()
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
	_disconnect_motor_signals()
	_tether_controller = tether_controller
	_resolver = resolver
	if is_instance_valid(_root_bridge):
		_root_bridge.bind_tether_controller(_tether_controller)
	_player = player
	_motor = motor
	_connect_motor_signals()
	_resolve_local_targets()
	return true


func begin_run() -> StringName:
	if not is_instance_valid(_tether_controller) or not is_instance_valid(_resolver):
		return &""
	if not is_instance_valid(_player) or not is_instance_valid(_motor):
		return &""
	if _run_active:
		return _run_id
	if not _route_configuration_valid:
		return &""
	_run_sequence += 1
	_run_id = StringName("little_timid_root_gorge:%d:%d" % [Time.get_ticks_usec(), _run_sequence])
	_run_active = true
	_stable_passage_proven_run_id = &""
	_observation_classification = "UNKNOWN"
	_reset_route_sampling()
	_route_sequence.begin_run(_run_id)
	for gate in _route_gates.values():
		(gate as DirectedRouteGate).begin_run(_run_id)
	_tether_controller.set_context(_run_id, true)
	if is_instance_valid(_root_bridge):
		_root_bridge.begin_run(_run_id)
	if is_instance_valid(_wind_cycle):
		# Wind timing begins with the player's first successful connection, not
		# when the player merely enters the area and starts looking around.
		_wind_cycle.end_run()
	if is_instance_valid(_companion):
		_companion.begin_run(_run_id)
	run_started.emit(_run_id)
	return _run_id


func abort_run(reason: StringName = &"aborted") -> void:
	_abort_active_run(reason)


func finish_run() -> void:
	if not _run_active:
		return
	var finished_id := _run_id
	if is_instance_valid(_companion):
		_companion.end_run(finished_id)
	_end_route_evidence(finished_id)
	_run_active = false
	_stable_passage_proven_run_id = &""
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


func get_current_gate_id() -> StringName:
	return _route_sequence.get_next_gate_id()


func get_active_gate_id() -> StringName:
	return get_current_gate_id()


func get_observation_classification() -> String:
	return _observation_classification


func _set_observation_classification(candidate: String) -> void:
	const priority := ["WINDOW_MISS", "GROUND_TICKS_SHORT", "FLOOR_COLLIDER_MISMATCH", "ROUTE_ORDER_MISMATCH", "GATE_DIRECTION_OR_RANGE", "UNKNOWN"]
	if candidate not in priority:
		return
	var current_rank: int = priority.find(_observation_classification)
	var candidate_rank: int = priority.find(candidate)
	if candidate_rank >= 0 and (current_rank < 0 or candidate_rank < current_rank):
		_observation_classification = candidate


func _resolve_local_targets() -> void:
	_root_bridge = get_node_or_null(root_bridge_path) as RootBridgeController
	_wind_cycle = get_node_or_null(wind_cycle_path) as WindCycleController
	if is_instance_valid(_wind_cycle) and not _wind_cycle.wind_state_updated.is_connected(_on_wind_state_updated):
		_wind_cycle.wind_state_updated.connect(_on_wind_state_updated)
	if is_instance_valid(_root_bridge) and is_instance_valid(_tether_controller):
		_root_bridge.bind_tether_controller(_tether_controller)
	_resolve_route_gates()
	var companion := get_node_or_null(companion_path) as LittleTimidCompanion
	if is_instance_valid(companion):
		_companion = companion
		if not _companion.anchor_fact_changed.is_connected(_on_companion_anchor_fact_changed):
			_companion.anchor_fact_changed.connect(_on_companion_anchor_fact_changed)
		if is_instance_valid(_root_bridge):
			_root_bridge.bind_companion_authority(_companion)
	if is_instance_valid(_tether_controller) and not _tether_controller.tether_snapshot_updated.is_connected(_on_tether_snapshot_updated):
		_tether_controller.tether_snapshot_updated.connect(_on_tether_snapshot_updated)
	var resolver := get_node_or_null(tether_resolver_path) as TetherTargetResolver
	if is_instance_valid(resolver):
		_resolver = resolver
	_bind_anchor(near_anchor_path)
	_bind_anchor(far_anchor_path)


func _on_tether_snapshot_updated(snapshot: TetherSnapshot) -> void:
	if not _run_active or not is_instance_valid(snapshot) or snapshot.context_id != _run_id:
		return
	if is_instance_valid(_companion):
		var valid_tether := (
			snapshot.active
			and snapshot.validity == &"valid"
			and snapshot.target_id in [&"little_timid_near_vine", &"little_timid_far_vine"]
			and is_finite(snapshot.normalized_tension)
		)
		if valid_tether and is_instance_valid(_wind_cycle) and not _wind_cycle.is_active():
			_wind_cycle.begin_run(_run_id)
		_companion.set_player_tether_active(valid_tether, _run_id)
		_companion.set_tether_tension(snapshot.normalized_tension if valid_tether else 0.0, _run_id)


func _on_companion_anchor_fact_changed(active: bool, run_id: StringName) -> void:
	if not _run_active or run_id != _run_id or not is_instance_valid(_companion):
		return
	if is_instance_valid(_root_bridge):
		_root_bridge.set_companion_anchor_active(active, run_id, _companion)


func _on_wind_state_updated(phase_id: StringName, normalized_pressure: float, run_id: StringName) -> void:
	if is_instance_valid(_root_bridge):
		_root_bridge.set_wind_state(phase_id, normalized_pressure, run_id)
	if is_instance_valid(_companion):
		_companion.set_wind_state(phase_id, normalized_pressure, run_id)


func _bind_anchor(path: NodePath) -> void:
	var anchor := get_node_or_null(path) as TetherableAnchor
	if is_instance_valid(anchor) and is_instance_valid(_resolver):
		anchor.bind_resolver(_resolver)


func _abort_active_run(reason: StringName) -> void:
	if not _run_active:
		return
	var aborted_id := _run_id
	if is_instance_valid(_companion):
		_companion.end_run(aborted_id)
	_end_route_evidence(aborted_id)
	_run_active = false
	_run_id = &""
	if is_instance_valid(_tether_controller):
		_tether_controller.set_context(&"", false)
	if is_instance_valid(_wind_cycle):
		_wind_cycle.end_run(aborted_id)
	if is_instance_valid(_root_bridge):
		_root_bridge.end_run()
	run_aborted.emit(aborted_id, reason)


func _connect_motor_signals() -> void:
	if not is_instance_valid(_motor):
		return
	if not _motor.motion_reset.is_connected(_on_motor_motion_reset):
		_motor.motion_reset.connect(_on_motor_motion_reset)
	if not _motor.snapshot_updated.is_connected(_on_motor_snapshot_updated):
		_motor.snapshot_updated.connect(_on_motor_snapshot_updated)
	if not _motor.out_of_bounds.is_connected(_on_motor_out_of_bounds):
		_motor.out_of_bounds.connect(_on_motor_out_of_bounds)


func _disconnect_motor_signals() -> void:
	if not is_instance_valid(_motor):
		return
	if _motor.motion_reset.is_connected(_on_motor_motion_reset):
		_motor.motion_reset.disconnect(_on_motor_motion_reset)
	if _motor.snapshot_updated.is_connected(_on_motor_snapshot_updated):
		_motor.snapshot_updated.disconnect(_on_motor_snapshot_updated)
	if _motor.out_of_bounds.is_connected(_on_motor_out_of_bounds):
		_motor.out_of_bounds.disconnect(_on_motor_out_of_bounds)


func _on_motor_snapshot_updated(snapshot: MotorSnapshot) -> void:
	if not _run_active or not is_instance_valid(snapshot) or not is_instance_valid(_player):
		return
	if snapshot.falling_out_of_bounds:
		_abort_active_run(&"player_out_of_bounds")
		return
	if snapshot.physics_tick <= 0 or snapshot.physics_tick <= _last_motor_tick:
		return
	var current_position := _player.global_position
	var current_grounded := snapshot.grounded and not snapshot.motion_locked and snapshot.floor_normal.y >= cos(deg_to_rad(50.0)) and snapshot.floor_collider_id > 0
	if _last_motor_tick < 0:
		_set_route_sampling_baseline(snapshot.physics_tick, current_position, current_grounded, snapshot.floor_normal, snapshot.floor_collider_id)
		return
	if snapshot.physics_tick != _last_motor_tick + 1:
		if _previous_grounded and current_grounded and _segment_crosses_expected_gate_plane(_previous_player_position, current_position):
			_set_observation_classification("GROUND_TICKS_SHORT")
		_grounded_stable_ticks = 0
		_set_route_sampling_baseline(snapshot.physics_tick, current_position, current_grounded, snapshot.floor_normal, snapshot.floor_collider_id)
		return
	if _previous_floor_collider_id != snapshot.floor_collider_id:
		if _segment_crosses_expected_gate_plane(_previous_player_position, current_position):
			_set_observation_classification("FLOOR_COLLIDER_MISMATCH")
		_grounded_stable_ticks = 0
	var stable_before_tick := _grounded_stable_ticks
	if _previous_grounded and current_grounded and stable_before_tick < required_grounded_ticks and _segment_crosses_expected_gate_plane(_previous_player_position, current_position):
		_set_observation_classification("GROUND_TICKS_SHORT")
	if current_grounded:
		_grounded_stable_ticks += 1
	else:
		_grounded_stable_ticks = 0
	var can_prove_crossing := _previous_grounded and current_grounded and stable_before_tick >= required_grounded_ticks and _previous_floor_normal.y >= cos(deg_to_rad(50.0)) and _previous_floor_collider_id == snapshot.floor_collider_id
	if can_prove_crossing:
		_sample_expected_route_gate(_previous_player_position, current_position, snapshot.physics_tick, snapshot.floor_collider_id)
	_set_route_sampling_baseline(snapshot.physics_tick, current_position, current_grounded, snapshot.floor_normal, snapshot.floor_collider_id)


func _sample_expected_route_gate(previous_position: Vector3, current_position: Vector3, physics_tick: int, floor_collider_id: int) -> void:
	var candidates: Array[StringName] = _route_sequence.get_start_gate_ids()
	if not _route_sequence.get_selected_route_id().is_empty():
		var next_gate := _route_sequence.get_next_gate_id()
		if not next_gate.is_empty():
			candidates.append(next_gate)
	var crossed: Array[StringName] = []
	for gate_value in _route_gates.values():
		var other_gate := gate_value as DirectedRouteGate
		if not is_instance_valid(other_gate) or other_gate.stable_gate_id in candidates:
			continue
		if _segment_crosses_gate_plane(previous_position, current_position, other_gate):
			_set_observation_classification("ROUTE_ORDER_MISMATCH")
	for gate_id in candidates:
		# bridge_commit requires live same-run contributions and safe wind.
		# Once physically crossed, that proof is latched for this run: the tether
		# can legitimately end after the bridge without invalidating the exit gate.
		if gate_id == &"bridge_commit" and not _has_valid_challenge_completion_facts(_run_id):
			var bridge_gate := _route_gates.get(gate_id) as DirectedRouteGate
			if is_instance_valid(bridge_gate) and _segment_crosses_gate_plane(_previous_player_position, current_position, bridge_gate):
				_set_observation_classification("WINDOW_MISS")
			continue
		if gate_id == &"east_exit" and _stable_passage_proven_run_id != _run_id:
			continue
		var gate: DirectedRouteGate = _route_gates.get(gate_id)
		var expected_floor_id: int = _route_floor_collider_ids.get(gate_id, 0)
		if not is_instance_valid(gate):
			continue
		var plane_crossed := _segment_crosses_gate_plane(previous_position, current_position, gate)
		if plane_crossed and expected_floor_id > 0 and floor_collider_id != expected_floor_id:
			_set_observation_classification("FLOOR_COLLIDER_MISMATCH")
			continue
		if expected_floor_id > 0 and floor_collider_id == expected_floor_id:
			if gate.sample_segment(previous_position, current_position, _run_id, physics_tick):
				crossed.append(gate_id)
			elif plane_crossed:
				_set_observation_classification("GATE_DIRECTION_OR_RANGE")
	# A single physics tick may prove at most one gate; large jumps cannot chain a route.
	if crossed.size() == 1:
		if crossed[0] == &"bridge_commit":
			_stable_passage_proven_run_id = _run_id
			if is_instance_valid(_companion):
				_companion.acknowledge_player_crossing(_run_id, _player.global_position)
			stable_passage_committed.emit(_run_id)
		_route_sequence.consume_gate(crossed[0], _run_id)


func _segment_crosses_expected_gate_plane(previous_position: Vector3, current_position: Vector3) -> bool:
	var candidates: Array[StringName] = _route_sequence.get_start_gate_ids()
	var next_gate := _route_sequence.get_next_gate_id()
	if not next_gate.is_empty():
		candidates.append(next_gate)
	for gate_id in candidates:
		var gate := _route_gates.get(gate_id) as DirectedRouteGate
		if is_instance_valid(gate) and _segment_crosses_gate_plane(previous_position, current_position, gate):
			return true
	return false


func _segment_crosses_gate_plane(previous_position: Vector3, current_position: Vector3, gate: DirectedRouteGate) -> bool:
	var previous_local := gate.to_local(previous_position)
	var current_local := gate.to_local(current_position)
	return (
		(previous_local.z < -gate.plane_epsilon and current_local.z >= 0.0)
		or (previous_local.z > gate.plane_epsilon and current_local.z <= 0.0)
	)


func _set_route_sampling_baseline(physics_tick: int, position: Vector3, grounded: bool, floor_normal: Vector3, floor_collider_id: int) -> void:
	_last_motor_tick = physics_tick
	_previous_player_position = position
	_previous_grounded = grounded
	_previous_floor_normal = floor_normal
	_previous_floor_collider_id = floor_collider_id


func _reset_route_sampling() -> void:
	_last_motor_tick = -1
	_previous_player_position = Vector3.ZERO
	_previous_grounded = false
	_previous_floor_normal = Vector3.UP
	_previous_floor_collider_id = 0
	_grounded_stable_ticks = 0


func _end_route_evidence(run_id: StringName) -> void:
	if _stable_passage_proven_run_id == run_id:
		_stable_passage_proven_run_id = &""
	_route_sequence.end_run(run_id)
	for gate in _route_gates.values():
		(gate as DirectedRouteGate).end_run(run_id)
	_reset_route_sampling()


func _resolve_route_gates() -> void:
	_route_gates.clear()
	_route_floor_collider_ids.clear()
	_route_configuration_valid = false
	var gate_root := get_node_or_null(route_gate_root_path)
	if not is_instance_valid(gate_root):
		return
	for child in gate_root.get_children():
		if child is DirectedRouteGate:
			var gate := child as DirectedRouteGate
			if gate.stable_gate_id.is_empty() or _route_gates.has(gate.stable_gate_id):
				return
			_route_gates[gate.stable_gate_id] = gate
	var routes := {
		&"direct_bridge": [&"direct_entry", &"bridge_commit", &"east_exit"],
		&"observation_detour": [&"observation_entry", &"observation_stand", &"root_branch_pass", &"anchor_side_arrival", &"bridge_commit", &"east_exit"]
	}
	if not _route_sequence.configure_routes(routes):
		return
	if not _route_sequence.route_selected.is_connected(_on_route_sequence_selected):
		_route_sequence.route_selected.connect(_on_route_sequence_selected)
	if not _route_sequence.gate_advanced.is_connected(_on_route_gate_advanced):
		_route_sequence.gate_advanced.connect(_on_route_gate_advanced)
	if not _route_sequence.route_completed.is_connected(_on_route_sequence_completed):
		_route_sequence.route_completed.connect(_on_route_sequence_completed)
	var floor_paths := {
		&"direct_entry": NodePath("../../Geometry/GorgeApproachGround"),
		&"observation_entry": NodePath("../../Geometry/ObservationSlope"),
		&"observation_stand": NodePath("../../Geometry/ObservationSlope"),
		&"root_branch_pass": NodePath("../../Geometry/LowRootBranch"),
		&"anchor_side_arrival": NodePath("../../Geometry/AnchorSidePlatform"),
		&"bridge_commit": NodePath("../../Geometry/BridgeDeck"),
		&"east_exit": NodePath("../../Geometry/EastLanding")
	}
	for route_id in routes:
		for gate_id in routes[route_id]:
			if not _route_gates.has(gate_id) or not floor_paths.has(gate_id):
				return
			var floor_body := get_node_or_null(floor_paths[gate_id]) as CollisionObject3D
			if not is_instance_valid(floor_body):
				return
			_route_floor_collider_ids[gate_id] = floor_body.get_instance_id()
	_route_configuration_valid = true


func _on_route_sequence_selected(route_id: StringName, run_id: StringName) -> void:
	if not _run_active or run_id != _run_id or route_id != &"observation_detour":
		return
	if is_instance_valid(_companion) and is_instance_valid(_player):
		_companion.acknowledge_observation_route(run_id, _player.global_position)


func _on_route_gate_advanced(gate_id: StringName, route_id: StringName, run_id: StringName) -> void:
	if not _run_active or run_id != _run_id or route_id != &"observation_detour":
		return
	if gate_id != &"observation_stand" or not is_instance_valid(_companion) or not is_instance_valid(_player):
		return
	var next_feature := get_node_or_null("../../Geometry/LowRootBranch") as Node3D
	if is_instance_valid(next_feature):
		_companion.acknowledge_observation_stand(run_id, _player.global_position, next_feature.global_position)


func _on_route_sequence_completed(route_id: StringName, run_id: StringName) -> void:
	if not _run_active or run_id != _run_id:
		return
	if _stable_passage_proven_run_id != run_id:
		challenge_completion_rejected.emit(route_id, run_id, &"bridge_passage_not_stable")
		_abort_active_run(&"route_completed_without_stable_passage")
		return
	var contribution_ids: Array[StringName] = [&"little_timid_fixed_anchor"]
	route_evidence_completed.emit(route_id, run_id)
	challenge_completed.emit(route_id, run_id, contribution_ids)


func _has_valid_challenge_completion_facts(run_id: StringName) -> bool:
	if not is_instance_valid(_root_bridge) or not is_instance_valid(_companion):
		return false
	if _root_bridge.get_run_id() != run_id or not _root_bridge.is_passage_stable():
		return false
	if _companion.get_run_id() != run_id or not _companion.is_anchor_fact_active():
		return false
	return true


func confirm_east_exit_from_zone(run_id: StringName) -> bool:
	if not is_stable_passage_exit_pending(run_id) or not is_instance_valid(_motor):
		return false
	var snapshot := _motor.get_snapshot()
	var expected_floor_id: int = _route_floor_collider_ids.get(&"east_exit", 0)
	if (
		not snapshot.grounded
		or snapshot.motion_locked
		or snapshot.floor_collider_id <= 0
		or snapshot.floor_collider_id != expected_floor_id
		or snapshot.floor_normal.y < cos(deg_to_rad(50.0))
	):
		return false
	# The exit trigger is an authored, physical region on the landing platform.
	# It supplements the directed plane so reaching the far end cannot leave the
	# player stuck on an invisible crossing condition.
	return _route_sequence.consume_gate(&"east_exit", run_id)


func is_stable_passage_exit_pending(run_id: StringName) -> bool:
	return (
		_run_active
		and not run_id.is_empty()
		and run_id == _run_id
		and _stable_passage_proven_run_id == run_id
		and _route_sequence.get_next_gate_id() == &"east_exit"
	)


func get_selected_route_id() -> StringName:
	return _route_sequence.get_selected_route_id()


func get_completed_route_id() -> StringName:
	return _route_sequence.get_completed_route_id()


func _on_motor_motion_reset(_snapshot: MotorSnapshot) -> void:
	if _run_active:
		_abort_active_run(&"player_motion_reset")


func _on_motor_out_of_bounds(_snapshot: MotorSnapshot) -> void:
	if _run_active:
		_abort_active_run(&"player_out_of_bounds")
