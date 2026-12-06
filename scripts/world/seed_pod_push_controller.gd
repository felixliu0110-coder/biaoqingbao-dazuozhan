extends Node
class_name SeedPodPushController
## 专用于轻量种荚的接触推拨；不改变通用 CharacterMotor 的职责。

signal pod_pushed(pod: RigidBody3D, impulse: Vector3)

@export var body_path: NodePath = NodePath("..")
@export var motor_path: NodePath = NodePath("../CharacterMotor")
@export_range(0.0, 5.0, 0.05) var minimum_push_speed: float = 0.25
@export_range(0.0, 8.0, 0.1) var maximum_impulse: float = 1.8
@export_range(0.0, 2.0, 0.05) var impulse_scale: float = 0.45

var _body: CharacterBody3D
var _motor: CharacterMotor


func _ready() -> void:
	_body = get_node_or_null(body_path) as CharacterBody3D
	_motor = get_node_or_null(motor_path) as CharacterMotor
	if not is_instance_valid(_body) or not is_instance_valid(_motor):
		push_error("SeedPodPushController requires a CharacterBody3D and CharacterMotor.")
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_body) or not is_instance_valid(_motor):
		return
	# Read intent from the motor, not body.velocity: move_and_slide() may project
	# velocity to zero after a head-on collision, even though contact just occurred.
	var intended_velocity := _motor.get_requested_horizontal_velocity()
	var speed := intended_velocity.length()
	if speed < minimum_push_speed:
		return

	for index in range(_body.get_slide_collision_count()):
		var collision := _body.get_slide_collision(index)
		var pod := collision.get_collider() as RigidBody3D
		if not is_instance_valid(pod) or pod.freeze:
			continue
		var push_direction := Vector3(-collision.get_normal().x, 0.0, -collision.get_normal().z)
		if push_direction.length_squared() < 0.0001:
			continue
		push_direction = push_direction.normalized()
		var alignment := intended_velocity.normalized().dot(push_direction)
		if alignment <= 0.15:
			continue
		var impulse_strength := minf(maximum_impulse, speed * pod.mass * impulse_scale * alignment)
		if impulse_strength > 0.0:
			var impulse := push_direction * impulse_strength
			pod.apply_central_impulse(impulse)
			pod_pushed.emit(pod, impulse)
			return
