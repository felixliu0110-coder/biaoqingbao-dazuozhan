extends Node
class_name Chapter01EncounterHost
## Composes the Little Timid encounter with the chapter's single shared runtime.
## This host owns only encounter entry/exit and player-facing status presentation.

@export var player_path: NodePath
@export var motor_path: NodePath
@export var tether_resolver_path: NodePath
@export var tether_controller_path: NodePath
@export var encounter_controller_path: NodePath
@export var encounter_bounds_path: NodePath
@export var touch_controls_path: NodePath
@export var instructions_label_path: NodePath
@export var level_flow_path: NodePath
@export var recovery_trigger_path: NodePath

var _player: CharacterBody3D
var _motor: CharacterMotor
var _resolver: TetherTargetResolver
var _tether: TetherSessionController
var _encounter: LittleTimidEncounterController
var _bounds: Area3D
var _touch_controls: TouchControls
var _instructions: Label
var _level_flow: LevelFlow
var _recovery_trigger: Area3D
var _completed_this_session: bool = false
var _initialized: bool = false


func _ready() -> void:
	_resolve_runtime_nodes()
	if not _has_valid_runtime():
		push_error("Chapter01EncounterHost: required shared chapter runtime is missing.")
		return

	# TETHER is unavailable outside the encounter's explicit run context.
	_tether.set_context(&"", false)
	_touch_controls.set_tether_mode(false)

	if not _encounter.bind_runtime(_tether, _resolver, _player, _motor):
		push_error("Chapter01EncounterHost: encounter rejected shared runtime binding.")
		return

	if not _bounds.body_entered.is_connected(_on_encounter_bounds_body_entered):
		_bounds.body_entered.connect(_on_encounter_bounds_body_entered)
	if not _bounds.body_exited.is_connected(_on_encounter_bounds_body_exited):
		_bounds.body_exited.connect(_on_encounter_bounds_body_exited)
	if not _recovery_trigger.body_entered.is_connected(_on_moss_recovery_trigger_body_entered):
		_recovery_trigger.body_entered.connect(_on_moss_recovery_trigger_body_entered)
	if not _encounter.challenge_completed.is_connected(_on_challenge_completed):
		_encounter.challenge_completed.connect(_on_challenge_completed)
	if not _encounter.run_aborted.is_connected(_on_run_aborted):
		_encounter.run_aborted.connect(_on_run_aborted)

	_initialized = true


func _exit_tree() -> void:
	if _initialized and is_instance_valid(_encounter) and _encounter.is_run_active():
		_encounter.abort_run(&"chapter_scene_unloaded")


func get_completed_this_session() -> bool:
	return _completed_this_session


func _resolve_runtime_nodes() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_resolver = get_node_or_null(tether_resolver_path) as TetherTargetResolver
	_tether = get_node_or_null(tether_controller_path) as TetherSessionController
	_encounter = get_node_or_null(encounter_controller_path) as LittleTimidEncounterController
	_bounds = get_node_or_null(encounter_bounds_path) as Area3D
	_touch_controls = get_node_or_null(touch_controls_path) as TouchControls
	_instructions = get_node_or_null(instructions_label_path) as Label
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_recovery_trigger = get_node_or_null(recovery_trigger_path) as Area3D


func _has_valid_runtime() -> bool:
	return (
		is_instance_valid(_player)
		and is_instance_valid(_motor)
		and is_instance_valid(_resolver)
		and is_instance_valid(_tether)
		and is_instance_valid(_encounter)
		and is_instance_valid(_bounds)
		and is_instance_valid(_touch_controls)
		and is_instance_valid(_instructions)
		and is_instance_valid(_level_flow)
		and is_instance_valid(_recovery_trigger)
	)


func _on_encounter_bounds_body_entered(body: Node3D) -> void:
	if body != _player or _completed_this_session or _encounter.is_run_active():
		return
	var run_id := _encounter.begin_run()
	if run_id.is_empty():
		push_error("Chapter01EncounterHost: encounter run could not start.")
		return
	_touch_controls.set_tether_mode(true)
	_set_instruction("前方的根桥断开了。观察风和藤蔓，按住「牵念」建立连接。")


func _on_encounter_bounds_body_exited(body: Node3D) -> void:
	if body != _player or not _encounter.is_run_active():
		return
	_encounter.abort_run(&"player_left_encounter_bounds")


func _on_moss_recovery_trigger_body_entered(body: Node3D) -> void:
	if body != _player:
		return
	# The moss shelf is a safe failure surface, not a second route. Return to the
	# one authored chapter checkpoint; LevelFlow's motion_reset aborts the run and
	# closes any held tether session before the player becomes controllable again.
	_level_flow.respawn()
	_set_instruction("你落在柔软的苔垫上，已安全返回起点。")


func _on_challenge_completed(
	route_id: StringName,
	run_id: StringName,
	contribution_ids: Array[StringName]
) -> void:
	if not _encounter.is_run_active() or _encounter.get_run_id() != run_id:
		return
	if contribution_ids.is_empty():
		push_warning("Chapter01EncounterHost: completed route has no companion contribution.")
	_completed_this_session = true
	var route_label := "观察绕行" if route_id == &"observation_detour" else "直接跨越"
	_set_instruction("小怂主动帮你固定了藤桥。\n你们一起通过了断根风道（%s）。" % route_label)
	_encounter.finish_run()
	_touch_controls.set_tether_mode(false)


func _on_run_aborted(_run_id: StringName, reason: StringName) -> void:
	if is_instance_valid(_touch_controls):
		_touch_controls.set_tether_mode(false)
	if reason == &"player_left_encounter_bounds":
		_set_instruction("你离开了断根风道。准备好后，可以重新走近尝试。")
	elif reason in [&"player_motion_reset", &"player_out_of_bounds"]:
		_set_instruction("刚才的尝试中断了。回到风道后，可以重新开始。")
	elif reason != &"chapter_scene_unloaded":
		_set_instruction("这次尝试没有完成。观察风的节奏，再试一次。")


func _set_instruction(message: String) -> void:
	if not is_instance_valid(_instructions):
		return
	_instructions.text = message
	_instructions.visible = true
