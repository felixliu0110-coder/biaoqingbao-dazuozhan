extends Node
class_name ResonancePlaygroundFlow
## 独立试验场临时流程；不写章节存档，也不拥有玩家物理状态。

@export var player_path: NodePath
@export var motor_path: NodePath
@export var input_adapter_path: NodePath
@export var spawn_path: NodePath
@export var seed_path: NodePath
@export var resolver_path: NodePath
@export var world_interaction_path: NodePath
@export var completion_zone_path: NodePath
@export var status_label_path: NodePath
@export var replay_button_path: NodePath
@export_range(-20.0, 0.0, 0.5) var fall_reset_height: float = -8.0

var _player: CharacterBody3D
var _motor: CharacterMotor
var _input_adapter: InputAdapter
var _spawn: Node3D
var _seed: ResonanceSeed
var _resolver: TargetResolver
var _world_interaction: WorldInteraction
var _completion_zone: CompletionZone
var _status_label: Label
var _replay_button: Button
var _completed: bool = false
var _resetting: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	_motor = get_node_or_null(motor_path) as CharacterMotor
	_input_adapter = get_node_or_null(input_adapter_path) as InputAdapter
	_spawn = get_node_or_null(spawn_path) as Node3D
	_seed = get_node_or_null(seed_path) as ResonanceSeed
	_resolver = get_node_or_null(resolver_path) as TargetResolver
	_world_interaction = get_node_or_null(world_interaction_path) as WorldInteraction
	_completion_zone = get_node_or_null(completion_zone_path) as CompletionZone
	_status_label = get_node_or_null(status_label_path) as Label
	_replay_button = get_node_or_null(replay_button_path) as Button

	if not _runtime_is_valid():
		push_error("ResonancePlaygroundFlow: required scene binding is missing.")
		set_physics_process(false)
		return

	_completion_zone.player_reached_high_platform.connect(_on_player_completed)
	_replay_button.pressed.connect(restart_challenge)
	_replay_button.visible = false
	_status_label.text = "观察种子。对准它，按下「欢笑」。\n也可以沿右侧踏台绕行。"
	_status_label.visible = true


func _physics_process(_delta: float) -> void:
	if _completed or _resetting or not is_instance_valid(_player):
		return
	if _player.global_position.y < fall_reset_height:
		_restart_challenge("这一步没踩稳，掉下去了。回到起点，再试一条路线吧。")


func restart_challenge() -> void:
	_restart_challenge("重新开始。观察种子，选择你的路线。")


func _restart_challenge(feedback: String) -> void:
	if _resetting or not _runtime_is_valid():
		return
	_resetting = true
	_completed = false
	_input_adapter.cancel_all(InputIntent.CancelReason.INPUT_DISABLED)
	_motor.cancel_pending_input()
	_motor.reset_motion(_spawn.global_transform)
	_seed.force_reset()
	_completion_zone.reset_completion()
	_world_interaction.clear_session_ledger()
	_replay_button.visible = false
	_input_adapter.set_input_enabled(true)
	_status_label.text = feedback
	_resetting = false


func is_completed() -> bool:
	return _completed


func _on_player_completed(_player_body: CharacterBody3D) -> void:
	if _completed:
		return
	_completed = true
	_input_adapter.set_input_enabled(false)
	_motor.cancel_pending_input()
	_status_label.text = "抵达高台！\n你让世界发生了变化。"
	_replay_button.visible = true


func _runtime_is_valid() -> bool:
	return (
		is_instance_valid(_player)
		and is_instance_valid(_motor)
		and is_instance_valid(_input_adapter)
		and is_instance_valid(_spawn)
		and is_instance_valid(_seed)
		and is_instance_valid(_resolver)
		and is_instance_valid(_world_interaction)
		and is_instance_valid(_completion_zone)
		and is_instance_valid(_status_label)
		and is_instance_valid(_replay_button)
	)
