extends Node3D
class_name HollowBellFruit
## Optional, reversible environmental feedback. A laugh makes the hollow fruit
## swing and sends a soft visible ring through the air; it never blocks a route.

signal chimed(pulse_token: StringName)

@export var player_path: NodePath = NodePath("../../Player")
@export var expression_system_path: NodePath = NodePath("../../ExpressionSystem")
@export_range(2.0, 10.0, 0.1) var activation_radius: float = 5.5
@export_range(0.2, 1.5, 0.05) var sway_impulse: float = 0.72
@export_range(0.4, 2.0, 0.05) var ring_duration: float = 0.9

var _player: Node3D
var _expression_system: ExpressionSystem
var _fruit_pivot: Node3D
var _fruit_mesh: MeshInstance3D
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D
var _audio: AudioStreamPlayer3D
var _sway_angle := 0.0
var _sway_velocity := 0.0
var _ring_elapsed := -1.0
var _idle_elapsed := 0.0
var _last_pulse_token: StringName = &""
var _chime_count := 0


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_fruit_pivot = get_node_or_null("FruitPivot") as Node3D
	_fruit_mesh = get_node_or_null("FruitPivot/Fruit") as MeshInstance3D
	_ring = get_node_or_null("ResonanceRing") as MeshInstance3D
	_audio = get_node_or_null("ChimeAudio") as AudioStreamPlayer3D
	if is_instance_valid(_ring):
		_ring_material = _ring.material_override as StandardMaterial3D
		_ring.visible = false
	if is_instance_valid(_audio):
		_audio.stream = _build_chime_stream()
	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_pulse_released):
			_expression_system.pulse_released.connect(_on_pulse_released)
	else:
		push_warning("HollowBellFruit: ExpressionSystem is not bound.")


func _exit_tree() -> void:
	if (
		is_instance_valid(_expression_system)
		and _expression_system.pulse_released.is_connected(_on_pulse_released)
	):
		_expression_system.pulse_released.disconnect(_on_pulse_released)
	if is_instance_valid(_audio):
		# Stop any still-playing one-shot before the encounter scene is freed.
		_audio.stop()
		_audio.stream = null


func _process(delta: float) -> void:
	_idle_elapsed += delta
	# A damped spring gives the fruit a physical-feeling swing without adding
	# a rigid body, collision, force, or any effect on the player's movement.
	var acceleration := -_sway_angle * 13.0 - _sway_velocity * 4.6
	_sway_velocity += acceleration * delta
	_sway_angle += _sway_velocity * delta
	_sway_angle = clampf(_sway_angle, -0.85, 0.85)
	if is_instance_valid(_fruit_pivot):
		_fruit_pivot.rotation.z = _sway_angle + sin(_idle_elapsed * 1.15) * 0.018
	if is_instance_valid(_fruit_mesh):
		var pulse_scale := 1.0 + absf(_sway_angle) * 0.09
		_fruit_mesh.scale = Vector3.ONE * pulse_scale
	if _ring_elapsed >= 0.0:
		_ring_elapsed += delta
		var progress := clampf(_ring_elapsed / maxf(ring_duration, 0.01), 0.0, 1.0)
		if is_instance_valid(_ring):
			_ring.visible = progress < 1.0
			var ring_scale := lerpf(0.18, 1.35, progress)
			_ring.scale = Vector3.ONE * ring_scale
		if is_instance_valid(_ring_material):
			var color := _ring_material.albedo_color
			color.a = 0.62 * (1.0 - progress)
			_ring_material.albedo_color = color
		if progress >= 1.0:
			_ring_elapsed = -1.0


func _on_pulse_released(
	pulse_token: StringName,
	expression_id: StringName,
	_input_sequence: int,
	_actor_id: String
) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty() or pulse_token == _last_pulse_token:
		return
	if not is_instance_valid(_player):
		return
	var player_offset := _player.global_position - global_position
	player_offset.y = 0.0
	if player_offset.length() > activation_radius:
		return
	_last_pulse_token = pulse_token
	_chime_count += 1
	var swing_direction := 1.0 if player_offset.x <= 0.0 else -1.0
	_sway_velocity += swing_direction * sway_impulse
	_sway_velocity = clampf(_sway_velocity, -1.4, 1.4)
	_ring_elapsed = 0.0
	if is_instance_valid(_ring):
		_ring.visible = true
		_ring.scale = Vector3.ONE * 0.18
	if is_instance_valid(_ring_material):
		var color := _ring_material.albedo_color
		color.a = 0.62
		_ring_material.albedo_color = color
	if is_instance_valid(_audio):
		_audio.play()
	chimed.emit(pulse_token)


func _build_chime_stream() -> AudioStreamWAV:
	# A short, original two-part hollow chime generated locally; no asset or
	# network dependency is required, and the sound naturally decays.
	const sample_rate := 22050
	const duration := 0.48
	var sample_count := int(sample_rate * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var phase := 0.0
	for index in range(sample_count):
		var elapsed := float(index) / float(sample_rate)
		var progress := elapsed / duration
		var frequency := lerpf(930.0, 590.0, progress)
		phase += TAU * frequency / float(sample_rate)
		var envelope := pow(1.0 - progress, 2.35)
		var tone := sin(phase) + 0.24 * sin(phase * 2.03)
		var sample := int(clampf(tone * envelope * 0.42, -1.0, 1.0) * 32767.0)
		samples.encode_s16(index * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = samples
	return stream


func get_sway_amount() -> float:
	return absf(_sway_angle)


func get_ring_progress() -> float:
	if _ring_elapsed < 0.0:
		return -1.0
	return clampf(_ring_elapsed / maxf(ring_duration, 0.01), 0.0, 1.0)


func get_chime_count() -> int:
	return _chime_count


func is_chime_playing() -> bool:
	return is_instance_valid(_audio) and _audio.playing
