extends Node
class_name Chapter01ExpressionEncounter
## Timing changes how the same laugh is understood; both outcomes change the world.
signal outcome_recorded(outcome: StringName, pulse_token: StringName)
enum Phase { WAITING, INTRO, WAITING_FOR_BELL, WAITING_FOR_PLAYER, OPEN, MISREAD, SHARED }
const START_RADIUS: float = 8.0
const OBSERVE_RADIUS: float = 8.0
const INTRO_BELL_DELAY: float = 0.85
const OBSERVE_SETTLE_SECONDS: float = 1.6
@export var player_path: NodePath
@export var world_interaction_path: NodePath
@export var axiao_path: NodePath
@export var companion_path: NodePath
@export var bell_path: NodePath
@export var bell_perch_path: NodePath
var _player: Node3D
var _world_interaction: WorldInteraction
var _axiao: AXiaoCompanion
var _companion: LittleTimidCompanion
var _bell: RollingBell
var _bell_perch: Node3D
var _phase: int = Phase.WAITING
var _intro_elapsed: float = 0.0
var _observe_elapsed: float = 0.0
var _seen_pulse_tokens: Dictionary = {}
var _event_record: Dictionary = {}
var _bell_placed: bool = false

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_world_interaction = get_node_or_null(world_interaction_path) as WorldInteraction
	_axiao = get_node_or_null(axiao_path) as AXiaoCompanion
	_companion = get_node_or_null(companion_path) as LittleTimidCompanion
	_bell = get_node_or_null(bell_path) as RollingBell
	_bell_perch = get_node_or_null(bell_perch_path) as Node3D
	if is_instance_valid(_world_interaction):
		if not _world_interaction.accepted_fact.is_connected(_on_accepted_fact):
			_world_interaction.accepted_fact.connect(_on_accepted_fact)
	else:
		set_process(false)

func _exit_tree() -> void:
	if is_instance_valid(_world_interaction) and _world_interaction.accepted_fact.is_connected(_on_accepted_fact):
		_world_interaction.accepted_fact.disconnect(_on_accepted_fact)

func _process(delta: float) -> void:
	if not _has_runtime():
		return
	if _phase == Phase.WAITING:
		if _player.global_position.distance_to(_companion.global_position) <= START_RADIUS:
			start_event()
		return
	match _phase:
		Phase.INTRO:
			_intro_elapsed += delta
			if _intro_elapsed >= INTRO_BELL_DELAY:
				_bell.kick_away_from(_companion.global_position, 1.55)
				_phase = Phase.WAITING_FOR_BELL
		Phase.WAITING_FOR_BELL:
			if _bell.is_settled():
				_phase = Phase.WAITING_FOR_PLAYER
				_observe_elapsed = 0.0
		Phase.WAITING_FOR_PLAYER:
			if _player_is_observing():
				_observe_elapsed += delta
			else:
				_observe_elapsed = 0.0
			if _observe_elapsed >= OBSERVE_SETTLE_SECONDS:
				_companion.set_social_open()
				_phase = Phase.OPEN
		Phase.SHARED:
			if not _bell_placed and _companion.is_social_movement_complete():
				_bell_placed = _bell.place_on_perch(_bell_perch)
				_companion.finish_social_shared_action()

func start_event() -> bool:
	if _phase != Phase.WAITING or not _has_runtime():
		return false
	if not _companion.begin_social_encounter():
		return false
	if is_instance_valid(_axiao):
		_axiao.perform_social_laugh_demo(_bell)
	_phase = Phase.INTRO
	_intro_elapsed = 0.0
	_observe_elapsed = 0.0
	return true

func get_phase() -> int:
	return _phase

func get_event_record() -> Dictionary:
	return _event_record.duplicate(true)

func get_outcome() -> StringName:
	return _event_record.get("outcome", &"")

func _has_runtime() -> bool:
	return is_instance_valid(_player) and is_instance_valid(_world_interaction) and is_instance_valid(_companion) and is_instance_valid(_bell) and is_instance_valid(_bell_perch)

func _player_is_observing() -> bool:
	if _player.global_position.distance_to(_companion.global_position) > OBSERVE_RADIUS:
		return false
	if _player is CharacterBody3D:
		var velocity := (_player as CharacterBody3D).velocity
		velocity.y = 0.0
		return velocity.length() <= 0.35
	return true

func _on_accepted_fact(pulse_token: StringName, expression_id: StringName, target: Node3D) -> void:
	if pulse_token.is_empty() or expression_id != ExpressionIds.LAUGH or target != _companion or _seen_pulse_tokens.has(pulse_token) or _phase in [Phase.WAITING, Phase.MISREAD, Phase.SHARED]:
		return
	_seen_pulse_tokens[pulse_token] = true
	match _companion.get_social_state():
		LittleTimidCompanion.SocialState.WITHDRAWN:
			_handle_misread(pulse_token)
		LittleTimidCompanion.SocialState.SHARED:
			_handle_shared(pulse_token)

func _handle_misread(pulse_token: StringName) -> void:
	_phase = Phase.MISREAD
	_companion.move_socially_away_from(_player.global_position)
	_bell.kick_away_from(_companion.global_position, 2.1)
	_event_record = {
		"event_id": "chapter01_once_misread_laugh",
		"target": "little_timid",
		"expression": "laugh",
		"context_state": "tense",
		"outcome": "misread",
		"world_fact": "bell_rolled_away_and_chimed",
		"pulse_token": String(pulse_token),
	}
	if is_instance_valid(_axiao):
		_axiao.remember_social_event(_event_record, _companion)
	outcome_recorded.emit(&"misread", pulse_token)

func _handle_shared(pulse_token: StringName) -> void:
	_phase = Phase.SHARED
	_companion.move_socially_to(_bell.global_position)
	_event_record = {
		"event_id": "chapter01_once_misread_laugh",
		"target": "little_timid",
		"expression": "laugh",
		"context_state": "open",
		"outcome": "shared",
		"world_fact": "little_timid_retrieved_and_hung_the_bell",
		"pulse_token": String(pulse_token),
	}
	if is_instance_valid(_axiao):
		_axiao.remember_social_event(_event_record, _companion)
	outcome_recorded.emit(&"shared", pulse_token)
