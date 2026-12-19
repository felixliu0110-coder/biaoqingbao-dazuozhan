extends RigidBody3D
class_name RollingBell
## A small physical bell. Movement and contact, not a UI event, carry the result.
signal chimed(chime_count: int)
var _audio: AudioStreamPlayer3D
var _settled_elapsed: float = 0.0
var _last_chime_usec: int = 0
var _placing_on_perch: bool = false
var _placed_on_perch: bool = false
var _perch_target: Vector3 = Vector3.ZERO

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_audio = get_node_or_null("ChimeAudio") as AudioStreamPlayer3D
	if is_instance_valid(_audio):
		_audio.stream = _build_chime_stream()

func _physics_process(delta: float) -> void:
	if linear_velocity.length() <= 0.08 and angular_velocity.length() <= 0.14:
		_settled_elapsed += delta
	else:
		_settled_elapsed = 0.0

func _process(delta: float) -> void:
	if not _placing_on_perch:
		return
	global_position = global_position.move_toward(_perch_target, delta * 1.8)
	rotation.z = lerp_angle(rotation.z, PI * 0.5, clampf(delta * 4.0, 0.0, 1.0))
	if global_position.distance_to(_perch_target) <= 0.035:
		global_position = _perch_target
		_placing_on_perch = false
		_placed_on_perch = true

func kick_away_from(source_position: Vector3, impulse_strength: float = 1.8) -> void:
	if not is_finite(impulse_strength) or impulse_strength <= 0.0:
		return
	freeze = false
	sleeping = false
	_placing_on_perch = false
	_placed_on_perch = false
	var direction := global_position - source_position
	direction.y = 0.0
	if direction.length_squared() <= 0.0001:
		direction = Vector3.RIGHT
	direction = direction.normalized()
	apply_central_impulse(direction * impulse_strength + Vector3.UP * 0.12)
	apply_torque_impulse(Vector3(0.0, 0.0, 0.28))
	_settled_elapsed = 0.0
	_play_chime()

func is_settled() -> bool:
	return not _placing_on_perch and _settled_elapsed >= 0.28

func place_on_perch(perch: Node3D) -> bool:
	if not is_instance_valid(perch):
		return false
	freeze = true
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_perch_target = perch.global_position
	_placing_on_perch = true
	_placed_on_perch = false
	return true

func is_placed_on_perch() -> bool:
	return _placed_on_perch

func get_chime_count() -> int:
	return int(get_meta("chime_count", 0))

func _on_body_entered(_body: Node) -> void:
	if linear_velocity.length() >= 0.42:
		_play_chime()

func _play_chime() -> void:
	var now := Time.get_ticks_usec()
	if now - _last_chime_usec < 110000:
		return
	_last_chime_usec = now
	var next_count := get_chime_count() + 1
	set_meta("chime_count", next_count)
	if is_instance_valid(_audio):
		_audio.play()
	chimed.emit(next_count)

func _build_chime_stream() -> AudioStreamWAV:
	const sample_rate := 22050
	const duration := 0.34
	var sample_count := int(sample_rate * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var phase := 0.0
	for index in range(sample_count):
		var elapsed := float(index) / float(sample_rate)
		var progress := elapsed / duration
		var frequency := lerpf(760.0, 520.0, progress)
		phase += TAU * frequency / float(sample_rate)
		var envelope := pow(1.0 - progress, 2.0)
		var sample := int(clampf(sin(phase) * envelope * 0.52, -1.0, 1.0) * 32767.0)
		samples.encode_s16(index * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = samples
	return stream
