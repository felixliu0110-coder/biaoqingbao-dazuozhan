extends RefCounted
class_name EncounterRouteSequence
## Validates ordered route evidence for one encounter run.
## Geometry and physical eligibility remain the responsibility of the encounter authority.

signal route_selected(route_id: StringName, run_id: StringName)
signal gate_advanced(gate_id: StringName, route_id: StringName, run_id: StringName)
signal route_completed(route_id: StringName, run_id: StringName)

var _definitions: Dictionary = {}
var _run_id: StringName = &""
var _selected_route_id: StringName = &""
var _next_gate_index: int = 0
var _completed_route_id: StringName = &""


func configure_routes(routes: Dictionary) -> bool:
	if not _run_id.is_empty() or routes.is_empty():
		return false
	var candidate: Dictionary = {}
	var unique_starts: Dictionary = {}
	for raw_route_id in routes:
		var route_id := StringName(raw_route_id)
		var raw_gates: Variant = routes[raw_route_id]
		if route_id.is_empty() or not raw_gates is Array or raw_gates.size() < 2:
			return false
		var gates: Array[StringName] = []
		var seen: Dictionary = {}
		for raw_gate_id in raw_gates:
			var gate_id := StringName(raw_gate_id)
			if gate_id.is_empty() or seen.has(gate_id):
				return false
			seen[gate_id] = true
			gates.append(gate_id)
		var first_gate: StringName = gates[0]
		if unique_starts.has(first_gate):
			return false
		unique_starts[first_gate] = route_id
		candidate[route_id] = gates
	if candidate.is_empty():
		return false
	_definitions = candidate
	return true


func begin_run(run_id: StringName) -> bool:
	if run_id.is_empty() or _definitions.is_empty():
		return false
	if _run_id == run_id:
		return true
	_run_id = run_id
	_selected_route_id = &""
	_next_gate_index = 0
	_completed_route_id = &""
	return true


func consume_gate(gate_id: StringName, run_id: StringName) -> bool:
	if _run_id.is_empty() or run_id != _run_id or gate_id.is_empty():
		return false
	if not _completed_route_id.is_empty():
		return false
	if _selected_route_id.is_empty():
		var matching_route: StringName = &""
		for route_id in _definitions:
			var gates: Array = _definitions[route_id]
			if gates[0] == gate_id:
				if not matching_route.is_empty():
					return false
				matching_route = route_id
		if matching_route.is_empty():
			return false
		_selected_route_id = matching_route
		_next_gate_index = 1
		gate_advanced.emit(gate_id, _selected_route_id, _run_id)
		route_selected.emit(_selected_route_id, _run_id)
		return true

	var selected_gates: Array = _definitions[_selected_route_id]
	if _next_gate_index >= selected_gates.size() or selected_gates[_next_gate_index] != gate_id:
		return false
	_next_gate_index += 1
	gate_advanced.emit(gate_id, _selected_route_id, _run_id)
	if _next_gate_index == selected_gates.size():
		_completed_route_id = _selected_route_id
		route_completed.emit(_completed_route_id, _run_id)
	return true


func end_run(run_id: StringName = &"") -> void:
	if not run_id.is_empty() and run_id != _run_id:
		return
	_run_id = &""
	_selected_route_id = &""
	_next_gate_index = 0
	_completed_route_id = &""


func get_selected_route_id() -> StringName:
	return _selected_route_id


func get_completed_route_id() -> StringName:
	return _completed_route_id


func get_next_gate_id() -> StringName:
	if _selected_route_id.is_empty():
		return &""
	var gates: Array = _definitions[_selected_route_id]
	if _next_gate_index >= gates.size():
		return &""
	return gates[_next_gate_index]


func is_run_active() -> bool:
	return not _run_id.is_empty()


func get_start_gate_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	if not _selected_route_id.is_empty():
		return result
	for route_id in _definitions:
		var gates: Array = _definitions[route_id]
		if not gates.is_empty():
			result.append(gates[0])
	return result
