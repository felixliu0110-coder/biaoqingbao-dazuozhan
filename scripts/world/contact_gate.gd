extends Area3D
class_name ContactGate
## 将一次 Area 接触生命周期转换成一个稳定 ContactToken，并等待新的 Motor 落地事实。

signal contact_accepted(contact_token: StringName, body: Node3D)
signal contact_rejected(contact_token: StringName, body: Node3D, reason: StringName)

@export var bounce_surface_path: NodePath
@export var gate_id: StringName = &"seed_top_gate"

var _bounce_surface: BounceSurface
var _active_contacts: Dictionary = {}
var _suppressed_until_exit: Dictionary = {}
var _contact_serial: int = 0


func _ready() -> void:
	_bounce_surface = get_node_or_null(bounce_surface_path) as BounceSurface
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_bounce_surface):
		return

	for body_id in _active_contacts.keys():
		var entry: Dictionary = _active_contacts[body_id]
		var body: Node3D = entry.get("body") as Node3D
		if not is_instance_valid(body):
			_active_contacts.erase(body_id)
			continue
		if bool(entry.get("accepted", false)):
			continue

		var contact_token: StringName = entry["token"]
		var baseline_event_id: int = int(entry["baseline_event_id"])
		if _bounce_surface.try_contact(body, contact_token, baseline_event_id):
			entry["accepted"] = true
			_active_contacts[body_id] = entry
			contact_accepted.emit(contact_token, body)


func _on_body_entered(body: Node3D) -> void:
	if not is_instance_valid(_bounce_surface) or not _bounce_surface.is_player_body(body):
		return
	var body_id := body.get_instance_id()
	if _suppressed_until_exit.has(body_id):
		return
	if _active_contacts.has(body_id):
		return

	_contact_serial += 1
	var contact_token := StringName(
		"%s:%d:%d" % [String(gate_id), body_id, _contact_serial]
	)
	_active_contacts[body_id] = {
		"body": body,
		"token": contact_token,
		"baseline_event_id": _bounce_surface.get_landed_event_id(),
		"accepted": false,
	}


func _on_body_exited(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var body_id := body.get_instance_id()
	_active_contacts.erase(body_id)
	_suppressed_until_exit.erase(body_id)


func invalidate_body_contact(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var body_id := body.get_instance_id()
	_active_contacts.erase(body_id)
	# Monitoring-off areas cannot query overlap state. With the gate disabled,
	# there is no live contact lifecycle to suppress; a later re-enable may mint
	# a fresh token from the next real overlap notification.
	if not monitoring:
		_suppressed_until_exit.erase(body_id)
		return
	# If the body is still inside this Area, do not mint a replacement token
	# until a real exit followed by a new enter has occurred.
	if get_overlapping_bodies().has(body):
		_suppressed_until_exit[body_id] = true
