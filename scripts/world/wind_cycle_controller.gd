extends Node
class_name WindCycleController
## Encounter-local four-phase wind signal. It never applies forces to world bodies.

signal wind_state_updated(phase_id: StringName, normalized_pressure: float, run_id: StringName)

enum Phase {
	WEAK,
	BUILDING,
	GUST,
	EASING
}

@export_range(0.1, 60.0, 0.1) var weak_duration: float = 5.0
@export_range(0.1, 60.0, 0.1) var building_duration: float = 3.0
@export_range(0.1, 60.0, 0.1) var gust_duration: float = 2.0
@export_range(0.1, 60.0, 0.1) var easing_duration: float = 3.0

var _run_id: StringName = &""
var _active: bool = false
var _phase: int = Phase.WEAK
var _phase_elapsed: float = 0.0
var _normalized_pressure: float = 0.12


func _process(delta: float) -> void:
	advance_cycle(delta)


func begin_run(run_id: StringName) -> void:
	if run_id.is_empty():
		end_run()
		return
	_run_id = run_id
	_active = true
	_phase = Phase.WEAK
	_phase_elapsed = 0.0
	_normalized_pressure = 0.12
	_publish()


func end_run(run_id: StringName = &"") -> void:
	if not _active:
		return
	if not run_id.is_empty() and run_id != _run_id:
		return
	_active = false
	_run_id = &""
	_phase = Phase.WEAK
	_phase_elapsed = 0.0
	_normalized_pressure = 0.12


func advance_cycle(delta: float) -> void:
	if not _active or not is_finite(delta) or delta <= 0.0:
		return
	var remaining := delta
	var transitions := 0
	while remaining > 0.000001 and transitions < 16:
		var duration := _phase_duration(_phase)
		var available := maxf(0.0, duration - _phase_elapsed)
		var step := minf(remaining, available)
		_phase_elapsed += step
		remaining -= step
		_normalized_pressure = _pressure_for_phase(_phase, clampf(_phase_elapsed / duration, 0.0, 1.0))
		_publish()
		if _phase_elapsed + 0.000001 >= duration:
			_phase = (_phase + 1) % 4
			_phase_elapsed = 0.0
			_normalized_pressure = _pressure_for_phase(_phase, 0.0)
			_publish()
			transitions += 1
		if step <= 0.000001 and available > 0.000001:
			break


func get_phase_id() -> StringName:
	return _phase_name(_phase)


func get_normalized_pressure() -> float:
	return _normalized_pressure


func get_run_id() -> StringName:
	return _run_id


func is_active() -> bool:
	return _active


func _phase_duration(phase: int) -> float:
	match phase:
		Phase.WEAK:
			return maxf(0.1, weak_duration)
		Phase.BUILDING:
			return maxf(0.1, building_duration)
		Phase.GUST:
			return maxf(0.1, gust_duration)
		Phase.EASING:
			return maxf(0.1, easing_duration)
	return 1.0


func _pressure_for_phase(phase: int, progress: float) -> float:
	match phase:
		Phase.WEAK:
			return lerpf(0.12, 0.18, progress)
		Phase.BUILDING:
			return lerpf(0.18, 0.82, progress)
		Phase.GUST:
			return lerpf(0.82, 1.0, progress)
		Phase.EASING:
			return lerpf(1.0, 0.12, progress)
	return 0.12


func _phase_name(phase: int) -> StringName:
	match phase:
		Phase.WEAK:
			return &"WEAK"
		Phase.BUILDING:
			return &"BUILDING"
		Phase.GUST:
			return &"GUST"
		Phase.EASING:
			return &"EASING"
	return &"WEAK"


func _publish() -> void:
	wind_state_updated.emit(_phase_name(_phase), _normalized_pressure, _run_id)
