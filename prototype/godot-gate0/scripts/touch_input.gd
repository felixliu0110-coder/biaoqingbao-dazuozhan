extends Control

@export var player_path: NodePath
@export var joystick_radius: float = 76.0
@export var look_sensitivity_scale: float = 1.0

var player: CharacterBody3D
var move_touch_id: int = -1
var look_touch_id: int = -1
var joystick_origin: Vector2 = Vector2.ZERO
var joystick_vector: Vector2 = Vector2.ZERO
var last_look_position: Vector2 = Vector2.ZERO
var joystick_visible: bool = false

func _ready() -> void:
	player = get_node_or_null(player_path) as CharacterBody3D
	set_process_input(true)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if player == null:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_touch(event.index, event.position)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		_move_touch(event.index, event.position, event.relative)

func _begin_touch(index: int, position: Vector2) -> void:
	var split_left := size.x * 0.45
	var split_right := size.x * 0.55

	if position.x <= split_left and move_touch_id == -1:
		move_touch_id = index
		joystick_origin = position
		joystick_vector = Vector2.ZERO
		joystick_visible = true
		queue_redraw()
	elif position.x >= split_right and look_touch_id == -1:
		look_touch_id = index
		last_look_position = position

func _move_touch(index: int, position: Vector2, relative: Vector2) -> void:
	if index == move_touch_id:
		joystick_vector = ((position - joystick_origin) / joystick_radius).limit_length(1.0)
		player.set_move_input(joystick_vector)
		queue_redraw()
	elif index == look_touch_id:
		player.add_look_delta(relative * look_sensitivity_scale)

func _end_touch(index: int) -> void:
	if index == move_touch_id:
		move_touch_id = -1
		joystick_vector = Vector2.ZERO
		joystick_visible = false
		player.set_move_input(Vector2.ZERO)
		queue_redraw()
	if index == look_touch_id:
		look_touch_id = -1

func _draw() -> void:
	if not joystick_visible:
		return
	draw_circle(joystick_origin, joystick_radius, Color(0.1, 0.1, 0.1, 0.28))
	draw_circle(
		joystick_origin + joystick_vector * joystick_radius,
		joystick_radius * 0.34,
		Color(0.9, 0.9, 0.9, 0.55)
	)
