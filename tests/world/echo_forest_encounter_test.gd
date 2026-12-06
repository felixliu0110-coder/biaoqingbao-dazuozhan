extends SceneTree

var _passed := 0
var _failed := 0
var _real_events: Array[StringName] = []
var _echo_events: Array[StringName] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/echo_forest_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "echo forest graybox scene loads")
	if not is_instance_valid(packed):
		_finish()
		return

	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3.ZERO
	world.add_child(player)
	var expression := ExpressionSystem.new()
	expression.name = "ExpressionSystem"
	world.add_child(expression)
	var encounter := packed.instantiate() as EchoForestEncounter
	encounter.player_path = NodePath("../../Player")
	encounter.expression_system_path = NodePath("../../ExpressionSystem")
	world.add_child(encounter)
	encounter.real_event_triggered.connect(func(token: StringName): _real_events.append(token))
	encounter.echo_replayed.connect(func(token: StringName): _echo_events.append(token))
	await process_frame

	var real_branch := encounter.get_node("RealEvent/BranchPivot") as Node3D
	var echo_branch := encounter.get_node("EchoEvent/BranchPivot") as Node3D
	var token := StringName("laugh:1:1")
	expression.pulse_released.emit(token, &"laugh", 1)
	_expect(_real_events == [token], "a nearby laugh pulse triggers one immediate real event")
	_expect(encounter.is_echo_pending(), "the delayed echo is scheduled separately")
	_expect(not encounter.is_echo_active(), "the echo does not move at the same time as the real event")
	await create_timer(0.25).timeout
	_expect(absf(real_branch.rotation.z) > 0.08, "the real branch visibly responds before the echo")
	_expect(absf(echo_branch.rotation.z) < 0.02, "the echo branch remains still during the delay")
	await create_timer(encounter.echo_delay + 0.15).timeout
	_expect(_echo_events == [token], "the echo replays the original event token after a stable delay")
	_expect(encounter.is_echo_active(), "the delayed branch animation is active after replay begins")

	var accepted_before := encounter.get_accepted_event_count()
	player.position = Vector3(40, 0, 0)
	expression.pulse_released.emit(&"laugh:2:2", &"laugh", 2)
	_expect(encounter.get_accepted_event_count() == accepted_before,
		"laugh pulses outside the local experiment radius do not trigger the encounter")
	expression.pulse_released.emit(&"skeptic:3:3", &"skeptic", 3)
	_expect(encounter.get_accepted_event_count() == accepted_before,
		"unsupported expressions do not trigger a laugh echo")
	world.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: " + description)
	else:
		_failed += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("Echo forest encounter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
