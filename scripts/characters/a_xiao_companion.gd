extends Node3D
class_name AXiaoCompanion
## 首次相遇版阿笑：自主待机、观察旅者、回应欢笑、接受普通交谈。
## 只改变自己的表现，不操作种子、不替玩家完成挑战。

signal spoke(line: String, interaction_count: int)
signal reacted_to_expression(expression_id: StringName)

# First-encounter companion FSM scaffold. Existing presentation reactions remain
# independent until the event-driven behavior batch wires authoritative inputs.
enum CompanionState {
	Observing,
	TryingToHelp,
	Curious,
	FollowingSeed,
	Reacting,
	Remembering,
}

@export var player_path: NodePath
@export var interaction_system_path: NodePath
@export var expression_system_path: NodePath
@export var level_flow_path: NodePath
@export var shy_shell_path: NodePath
@export var hollow_bell_fruit_path: NodePath
@export var resonance_seed_path: NodePath
@export var elastic_plant_path: NodePath
@export var visual_root_path: NodePath = NodePath("VisualRoot")
@export var speech_label_path: NodePath = NodePath("SpeechBubble")
@export_range(0.5, 8.0, 0.1) var interaction_range: float = 3.2
@export_range(0.5, 5.0, 0.1) var speech_duration: float = 2.4
@export_range(0.0, 20.0, 0.1) var seed_reacting_distance_threshold: float = 1.0
@export_range(0.0, 20.0, 0.1) var seed_reacting_speed_threshold: float = 2.5
@export_range(1.0, 12.0, 0.5) var reaction_range: float = 6.0
@export_range(0.5, 4.0, 0.1) var elastic_plant_observation_range: float = 1.8
@export_range(0.2, 2.0, 0.05) var wander_speed: float = 0.72
@export_range(0.5, 2.0, 0.05) var wander_radius: float = 0.95
@export_range(1.0, 4.0, 0.1) var social_pause_range: float = 3.0

var previous_state: CompanionState = CompanionState.Observing
var current_state: CompanionState = CompanionState.Observing
var transition_reason: StringName = &"initial"
var current_activation_token: StringName = &""

var _player: Node3D
var _interaction_system: InteractionSystem
var _expression_system: ExpressionSystem
var _level_flow: LevelFlow
var _shy_shell_pod: ShyShellPod
var _hollow_bell_fruit: HollowBellFruit
var _resonance_seed: ResonanceSeed
var _elastic_plant: ElasticPlant

# First-encounter plant event telemetry and one-shot attempt guards.
const AXIAO_INITIAL_PULL_ATTEMPT_ID: StringName = &"axiao_initial_pull"
var last_elastic_plant_event_name: StringName = &""
var last_elastic_plant_action_type: StringName = &""
var last_elastic_plant_result: StringName = &""
var last_elastic_plant_attempt_id: StringName = &""
var _elastic_plant_observation_requested: bool = false
var _handled_elastic_plant_attempt_ids: Dictionary = {}
var _handled_elastic_plant_action_types: Dictionary = {}

# Accepted seed-event telemetry only; this batch does not drive companion FSM transitions.
var last_seed_event_name: StringName = &""
var last_seed_event_activation_token: StringName = &""
var last_seed_event_detail_token: StringName = &""
var _handled_seed_event_keys: Dictionary = {}
var _handled_fsm_transition_keys: Dictionary = {}
var _seed_reacting_activation_token: StringName = &""
var _seed_launch_position: Vector3 = Vector3.ZERO
var _seed_launch_anchor_position: Vector3 = Vector3.ZERO
var _seed_launch_anchor_distance: float = 0.0
var _seed_last_sample_position: Vector3 = Vector3.ZERO
var _seed_recent_speeds: Array[float] = []
var _seed_reacting_presentation_pending: bool = false
var _visual_root: Node3D
var _speech_label: Label3D
var _head: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _idle_time: float = 0.0
var _speech_time_left: float = 0.0
var _social_memory_record: Dictionary = {}
var _social_memory_target: Node3D
var _social_memory_pose_time_left: float = 0.0
var _social_memory_replay_pending: bool = false
var _social_demo_target: Node3D
var _social_demo_time_left: float = 0.0
var _social_demo_count: int = 0
var _reaction_time_left: float = 0.0
var _listening_reaction_time_left: float = 0.0
var _sharing_reaction_time_left: float = 0.0
var _startle_reaction_time_left: float = 0.0
var _curiosity_reaction_time_left: float = 0.0
var _bell_curiosity_time_left: float = 0.0
var _bell_curiosity_direction: float = 0.0
var _shell_resonance_time_left: float = 0.0
var _shell_resonance_direction: float = 0.0
var _interaction_count: int = 0
var _laugh_reaction_count: int = 0
var _seen_laugh_pulse_tokens: Dictionary = {}
var _base_visual_position: Vector3
var _initialized: bool = false
var _wander_home_position: Vector3
var _wander_target: Vector3
var _wander_direction: Vector3 = Vector3.ZERO
var _wander_index: int = 0
var _wander_pause_left: float = 0.85
var _wander_moving: bool = false


const COMPANION_STATE_PRIORITY := {
	CompanionState.Observing: 0,
	CompanionState.TryingToHelp: 0,
	CompanionState.Curious: 1,
	CompanionState.FollowingSeed: 2,
	CompanionState.Reacting: 3,
	CompanionState.Remembering: 4,
}


# Accept only legal, non-regressive transitions. event_key makes a triggering
# event idempotent at the FSM boundary as well as at the seed-event recorder.
func transition_state(
	next_state: CompanionState,
	reason: StringName,
	activation_token: StringName = &"",
	event_key: StringName = &""
) -> bool:
	if int(next_state) < int(CompanionState.Observing) or int(next_state) > int(CompanionState.Remembering):
		return false
	if reason.is_empty() or next_state == current_state:
		return false
	if not _is_legal_companion_transition(current_state, next_state):
		return false
	var current_priority: int = COMPANION_STATE_PRIORITY[current_state]
	var next_priority: int = COMPANION_STATE_PRIORITY[next_state]
	if next_priority < current_priority:
		return false
	if next_state == CompanionState.FollowingSeed:
		if (
			activation_token.is_empty()
			or activation_token != current_activation_token
		):
			return false
	if not event_key.is_empty():
		if _handled_fsm_transition_keys.has(event_key):
			return false
		_handled_fsm_transition_keys[event_key] = true

	previous_state = current_state
	current_state = next_state
	transition_reason = reason
	if not activation_token.is_empty():
		current_activation_token = activation_token
	return true


func _is_legal_companion_transition(
	from_state: CompanionState,
	to_state: CompanionState
) -> bool:
	match from_state:
		CompanionState.Observing:
			return to_state in [
				CompanionState.TryingToHelp,
				CompanionState.Curious,
				CompanionState.FollowingSeed,
			]
		CompanionState.TryingToHelp:
			return to_state in [
				CompanionState.Curious,
				CompanionState.FollowingSeed,
			]
		CompanionState.Curious:
			return to_state in [
				CompanionState.FollowingSeed,
				CompanionState.Remembering,
			]
		CompanionState.FollowingSeed:
			return to_state in [
				CompanionState.Reacting,
				CompanionState.Remembering,
			]
		CompanionState.Reacting:
			return to_state == CompanionState.Remembering
			
		CompanionState.Remembering:
			return false
	return false


# Reset the encounter FSM and all event/transition de-duplication telemetry.
# Existing presentation reaction timers and chapter dialogue remain untouched.
func reset_companion_fsm() -> void:
	previous_state = current_state
	current_state = CompanionState.Observing
	transition_reason = &"encounter_reset"
	current_activation_token = &""
	_handled_seed_event_keys.clear()
	_handled_fsm_transition_keys.clear()
	_clear_seed_reacting_tracking()
	last_seed_event_name = &""
	last_seed_event_activation_token = &""
	last_seed_event_detail_token = &""
	last_elastic_plant_event_name = &""
	last_elastic_plant_action_type = &""
	last_elastic_plant_result = &""
	last_elastic_plant_attempt_id = &""
	_elastic_plant_observation_requested = false
	_handled_elastic_plant_attempt_ids.clear()
	_handled_elastic_plant_action_types.clear()


func _ready() -> void:
	_resolve_scene_references()
	if is_instance_valid(_visual_root):
		_base_visual_position = _visual_root.position
	if is_instance_valid(_speech_label):
		_speech_label.visible = false
	_wander_home_position = global_position
	_wander_target = _wander_home_position + _wander_offset(0)
	_initialized = true
	_register_scene_hooks()


func _enter_tree() -> void:
	# _ready() runs only once unless request_ready() is called. Re-resolve every
	# exported NodePath so a replacement player/service is never left stale.
	if _initialized:
		_resolve_scene_references()
		_register_scene_hooks()


func _resolve_scene_references() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_interaction_system = get_node_or_null(interaction_system_path) as InteractionSystem
	_expression_system = get_node_or_null(expression_system_path) as ExpressionSystem
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_shy_shell_pod = get_node_or_null(shy_shell_path) as ShyShellPod
	_hollow_bell_fruit = get_node_or_null(hollow_bell_fruit_path) as HollowBellFruit
	_resonance_seed = get_node_or_null(resonance_seed_path) as ResonanceSeed
	_elastic_plant = get_node_or_null(elastic_plant_path) as ElasticPlant
	_visual_root = get_node_or_null(visual_root_path) as Node3D
	_speech_label = get_node_or_null(speech_label_path) as Label3D
	_head = get_node_or_null(NodePath("VisualRoot/AxiaoModel/Head")) as Node3D
	_left_arm = get_node_or_null(NodePath("VisualRoot/AxiaoModel/LeftArm")) as Node3D
	_right_arm = get_node_or_null(NodePath("VisualRoot/AxiaoModel/RightArm")) as Node3D
	if is_instance_valid(_visual_root):
		_base_visual_position = _visual_root.position


func _register_scene_hooks() -> void:
	if is_instance_valid(_interaction_system):
		_interaction_system.register_interactable(self, 20, &"交谈")
	elif is_node_ready():
		push_error("AXiaoCompanion requires an InteractionSystem.")

	if is_instance_valid(_expression_system):
		if not _expression_system.pulse_released.is_connected(_on_player_expression):
			_expression_system.pulse_released.connect(_on_player_expression)
	if is_instance_valid(_shy_shell_pod):
		if not _shy_shell_pod.startled.is_connected(_on_shy_shell_startled):
			_shy_shell_pod.startled.connect(_on_shy_shell_startled)
		if not _shy_shell_pod.peeked_for_companion.is_connected(_on_shy_shell_peeked_for_companion):
			_shy_shell_pod.peeked_for_companion.connect(_on_shy_shell_peeked_for_companion)
		if not _shy_shell_pod.bell_resonated.is_connected(_on_shy_shell_bell_resonated):
			_shy_shell_pod.bell_resonated.connect(_on_shy_shell_bell_resonated)
	if is_instance_valid(_hollow_bell_fruit):
		if not _hollow_bell_fruit.chimed.is_connected(_on_hollow_bell_chimed):
			_hollow_bell_fruit.chimed.connect(_on_hollow_bell_chimed)
	if is_instance_valid(_level_flow):
		if not _level_flow.milestone_confirmed.is_connected(_on_level_flow_milestone_confirmed):
			_level_flow.milestone_confirmed.connect(_on_level_flow_milestone_confirmed)

	if is_instance_valid(_elastic_plant):
		if not _elastic_plant.observed.is_connected(_on_elastic_plant_observed):
			_elastic_plant.observed.connect(_on_elastic_plant_observed)
		if not _elastic_plant.attempt_resolved.is_connected(_on_elastic_plant_attempt_resolved):
			_elastic_plant.attempt_resolved.connect(_on_elastic_plant_attempt_resolved)

	if is_instance_valid(_resonance_seed):
		# LevelFlow restores the seed before AXiao's _ready() in this scene.
		# Adopt only the seed's live authoritative token; this is not an event record.
		if _resonance_seed.get_state() == ResonanceSeed.State.DORMANT:
			current_activation_token = &""
		else:
			current_activation_token = _resonance_seed.get_activation_token()
		if not _resonance_seed.state_changed.is_connected(_on_seed_state_changed):
			_resonance_seed.state_changed.connect(_on_seed_state_changed)
		if not _resonance_seed.seed_landed_valid.is_connected(_on_seed_landed_valid):
			_resonance_seed.seed_landed_valid.connect(_on_seed_landed_valid)
		if not _resonance_seed.bounce_ready.is_connected(_on_seed_bounce_ready):
			_resonance_seed.bounce_ready.connect(_on_seed_bounce_ready)
		if not _resonance_seed.bounce_consumed.is_connected(_on_seed_bounce_consumed):
			_resonance_seed.bounce_consumed.connect(_on_seed_bounce_consumed)
		if not _resonance_seed.return_started.is_connected(_on_seed_return_started):
			_resonance_seed.return_started.connect(_on_seed_return_started)
		if not _resonance_seed.seed_returned.is_connected(_on_seed_returned):
			_resonance_seed.seed_returned.connect(_on_seed_returned)


func _exit_tree() -> void:
	if is_instance_valid(_interaction_system):
		_interaction_system.unregister_interactable(self)
	if is_instance_valid(_expression_system):
		if _expression_system.pulse_released.is_connected(_on_player_expression):
			_expression_system.pulse_released.disconnect(_on_player_expression)
	if is_instance_valid(_shy_shell_pod):
		if _shy_shell_pod.startled.is_connected(_on_shy_shell_startled):
			_shy_shell_pod.startled.disconnect(_on_shy_shell_startled)
		if _shy_shell_pod.peeked_for_companion.is_connected(_on_shy_shell_peeked_for_companion):
			_shy_shell_pod.peeked_for_companion.disconnect(_on_shy_shell_peeked_for_companion)
		if _shy_shell_pod.bell_resonated.is_connected(_on_shy_shell_bell_resonated):
			_shy_shell_pod.bell_resonated.disconnect(_on_shy_shell_bell_resonated)
	if is_instance_valid(_hollow_bell_fruit):
		if _hollow_bell_fruit.chimed.is_connected(_on_hollow_bell_chimed):
			_hollow_bell_fruit.chimed.disconnect(_on_hollow_bell_chimed)
	if is_instance_valid(_level_flow):
		if _level_flow.milestone_confirmed.is_connected(_on_level_flow_milestone_confirmed):
			_level_flow.milestone_confirmed.disconnect(_on_level_flow_milestone_confirmed)
	if is_instance_valid(_elastic_plant):
		if _elastic_plant.observed.is_connected(_on_elastic_plant_observed):
			_elastic_plant.observed.disconnect(_on_elastic_plant_observed)
		if _elastic_plant.attempt_resolved.is_connected(_on_elastic_plant_attempt_resolved):
			_elastic_plant.attempt_resolved.disconnect(_on_elastic_plant_attempt_resolved)
	if is_instance_valid(_resonance_seed):
		if _resonance_seed.state_changed.is_connected(_on_seed_state_changed):
			_resonance_seed.state_changed.disconnect(_on_seed_state_changed)
		if _resonance_seed.seed_landed_valid.is_connected(_on_seed_landed_valid):
			_resonance_seed.seed_landed_valid.disconnect(_on_seed_landed_valid)
		if _resonance_seed.bounce_ready.is_connected(_on_seed_bounce_ready):
			_resonance_seed.bounce_ready.disconnect(_on_seed_bounce_ready)
		if _resonance_seed.bounce_consumed.is_connected(_on_seed_bounce_consumed):
			_resonance_seed.bounce_consumed.disconnect(_on_seed_bounce_consumed)
		if _resonance_seed.return_started.is_connected(_on_seed_return_started):
			_resonance_seed.return_started.disconnect(_on_seed_return_started)
		if _resonance_seed.seed_returned.is_connected(_on_seed_returned):
			_resonance_seed.seed_returned.disconnect(_on_seed_returned)



# The companion owns proximity detection; the plant emits the authoritative
# observed event synchronously, and that event owns the FSM transition.
func _update_elastic_plant_observation() -> void:
	if (
		current_state != CompanionState.Observing
		or _elastic_plant_observation_requested
		or not is_instance_valid(_elastic_plant)
	):
		return
	var offset := _elastic_plant.global_position - global_position
	offset.y = 0.0
	if offset.length() > elastic_plant_observation_range:
		return
	_elastic_plant_observation_requested = true
	_elastic_plant.begin_observation()


func _on_elastic_plant_observed() -> void:
	last_elastic_plant_event_name = &"observed"
	last_elastic_plant_action_type = &""
	last_elastic_plant_result = &""
	last_elastic_plant_attempt_id = &""
	if not transition_state(
		CompanionState.TryingToHelp,
		&"elastic_plant_observed",
		&"",
		&"elastic_plant:observed"
	):
		return
	if is_instance_valid(_elastic_plant):
		_elastic_plant.attempt(
			ElasticPlant.ACTION_PULL,
			AXIAO_INITIAL_PULL_ATTEMPT_ID
		)


func _on_elastic_plant_attempt_resolved(
	action_type: StringName,
	result: StringName,
	attempt_id: StringName
) -> void:
	if (
		current_state != CompanionState.TryingToHelp
		or action_type != ElasticPlant.ACTION_PULL
		or result != ElasticPlant.RESULT_FAILED_STILL_COMPRESSED
		or attempt_id.is_empty()
		or _handled_elastic_plant_attempt_ids.has(attempt_id)
		or _handled_elastic_plant_action_types.has(action_type)
	):
		return
	_handled_elastic_plant_attempt_ids[attempt_id] = true
	_handled_elastic_plant_action_types[action_type] = true
	last_elastic_plant_event_name = &"attempt_resolved"
	last_elastic_plant_action_type = action_type
	last_elastic_plant_result = result
	last_elastic_plant_attempt_id = attempt_id
	transition_state(
		CompanionState.Curious,
		&"elastic_plant_failed_still_compressed",
		&"",
		StringName("elastic_plant:attempt_resolved:%s" % String(attempt_id))
	)


# Only LevelFlow's confirmed high-platform milestone may enter the terminal state.
# The snapshot is the event payload, not a polled progress source.
func _on_level_flow_milestone_confirmed(
	milestone_id: StringName,
	snapshot: ProgressSnapshot
) -> void:
	if (
		milestone_id != LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM
		or not is_instance_valid(snapshot)
		or not snapshot.has_milestone(LevelFlow.MILESTONE_PLAYER_REACHED_HIGH_PLATFORM)
	):
		return
	transition_state(
		CompanionState.Remembering,
		&"player_reached_high_platform",
		&"",
		&"milestone:player_reached_high_platform"
	)


# These callbacks validate and record authoritative seed facts. The launch event
# is the only seed event currently wired to a companion FSM transition.
func _on_seed_state_changed(
	previous_seed_state: int,
	current_seed_state: int,
	activation_token: StringName
) -> void:
	if not is_instance_valid(_resonance_seed):
		return
	if (
		current_seed_state == ResonanceSeed.State.DORMANT
		and activation_token.is_empty()
		and _resonance_seed.get_state() == ResonanceSeed.State.DORMANT
		and _resonance_seed.get_activation_token().is_empty()
	):
		# A reset's empty-token DORMANT event is not recorded, but it closes
		# the previous lifecycle so a subsequent restored token can be adopted.
		current_activation_token = &""
		_handled_seed_event_keys.clear()
		_clear_seed_reacting_tracking()
		return
	if (
		activation_token.is_empty()
		or _resonance_seed.get_state() != current_seed_state
		or _resonance_seed.get_activation_token() != activation_token
	):
		return

	# A fresh token may enter through normal launch or authoritative checkpoint
	# restoration. Neither path causes an FSM transition in this batch.
	if current_activation_token.is_empty():
		if (
			previous_seed_state != ResonanceSeed.State.DORMANT
			or current_seed_state not in [
				ResonanceSeed.State.LAUNCHED,
				ResonanceSeed.State.BOUNCE_READY,
			]
		):
			return
		current_activation_token = activation_token
	elif current_activation_token != activation_token:
		return

	var state_event_key := _seed_event_key(&"state_changed", activation_token)
	if not _record_seed_event(&"state_changed", activation_token):
		return
	if (
		previous_seed_state == ResonanceSeed.State.DORMANT
		and current_seed_state == ResonanceSeed.State.LAUNCHED
	):
		_begin_seed_reacting_tracking(activation_token)
		transition_state(
			CompanionState.FollowingSeed,
			&"seed_launched",
			activation_token,
			state_event_key
		)


func _on_seed_landed_valid(activation_token: StringName) -> void:
	if not _matches_current_seed_token(activation_token):
		return
	_clear_seed_reacting_tracking()
	_record_seed_event(&"seed_landed_valid", activation_token)


func _on_seed_bounce_ready(activation_token: StringName) -> void:
	if not _matches_current_seed_token(activation_token):
		return
	_record_seed_event(&"bounce_ready", activation_token)


func _on_seed_bounce_consumed(
	contact_token: StringName,
	activation_token: StringName
) -> void:
	if contact_token.is_empty() or not _matches_current_seed_token(activation_token):
		return
	_record_seed_event(&"bounce_consumed", activation_token, contact_token)


func _on_seed_return_started(_reason: StringName) -> void:
	_clear_seed_reacting_tracking()
	if not is_instance_valid(_resonance_seed) or current_activation_token.is_empty():
		return
	# This signal has no token. Correlate it only through the seed's current
	# authoritative token; do not invent or synthesize a signal token.
	if (
		_resonance_seed.get_state() != ResonanceSeed.State.RETURNING
		or _resonance_seed.get_activation_token() != current_activation_token
	):
		return
	_record_seed_event(&"return_started", current_activation_token)


func _on_seed_returned(activation_token: StringName) -> void:
	_clear_seed_reacting_tracking()
	if (
		activation_token.is_empty()
		or activation_token != current_activation_token
		or not is_instance_valid(_resonance_seed)
		or _resonance_seed.get_state() != ResonanceSeed.State.DORMANT
		or not _resonance_seed.get_activation_token().is_empty()
	):
		return
	_record_seed_event(&"seed_returned", activation_token)
	# The seed clears its own token before emitting this signal. Keep the
	# accepted record, then close the cached lifecycle token.
	current_activation_token = &""


func _matches_current_seed_token(activation_token: StringName) -> bool:
	return (
		not activation_token.is_empty()
		and not current_activation_token.is_empty()
		and activation_token == current_activation_token
		and is_instance_valid(_resonance_seed)
		and _resonance_seed.get_activation_token() == activation_token
	)


func _seed_event_key(
	event_name: StringName,
	associated_activation_token: StringName,
	detail_token: StringName = &""
) -> StringName:
	return StringName("%s|%s|%s" % [
		String(event_name),
		String(associated_activation_token),
		String(detail_token),
	])


func _record_seed_event(
	event_name: StringName,
	associated_activation_token: StringName,
	detail_token: StringName = &""
) -> bool:
	if associated_activation_token.is_empty():
		return false
	var event_key := String(_seed_event_key(
		event_name,
		associated_activation_token,
		detail_token
	))
	if _handled_seed_event_keys.has(event_key):
		return false
	_handled_seed_event_keys[event_key] = true
	last_seed_event_name = event_name
	# For return_started this is lifecycle context, not a token carried by the signal.
	last_seed_event_activation_token = associated_activation_token
	last_seed_event_detail_token = detail_token
	return true


func _physics_process(delta: float) -> void:
	_update_seed_reacting_sampling(delta)


func _begin_seed_reacting_tracking(activation_token: StringName) -> void:
	_clear_seed_reacting_tracking()
	if activation_token.is_empty() or not is_instance_valid(_resonance_seed):
		return
	_seed_reacting_activation_token = activation_token
	_seed_launch_position = _resonance_seed.global_position
	_seed_launch_anchor_position = global_position
	_seed_launch_anchor_distance = _seed_launch_position.distance_to(_seed_launch_anchor_position)
	_seed_last_sample_position = _seed_launch_position


func _clear_seed_reacting_tracking() -> void:
	_seed_reacting_activation_token = &""
	_seed_launch_position = Vector3.ZERO
	_seed_launch_anchor_position = Vector3.ZERO
	_seed_launch_anchor_distance = 0.0
	_seed_last_sample_position = Vector3.ZERO
	_seed_recent_speeds.clear()
	_seed_reacting_presentation_pending = false


func _update_seed_reacting_sampling(delta: float) -> void:
	if (
		current_state != CompanionState.FollowingSeed
		or delta <= 0.0
		or not is_instance_valid(_resonance_seed)
		or _seed_reacting_activation_token.is_empty()
		or _resonance_seed.get_state() != ResonanceSeed.State.LAUNCHED
		or _resonance_seed.get_activation_token() != _seed_reacting_activation_token
	):
		# In particular, never carry LAUNCHED momentum into SETTLING or recovery.
		_seed_recent_speeds.clear()
		return

	var sample_position := _resonance_seed.global_position
	var position_delta := sample_position - _seed_last_sample_position
	_seed_last_sample_position = sample_position
	_seed_recent_speeds.append(position_delta.length() / delta)
	while _seed_recent_speeds.size() > 3:
		_seed_recent_speeds.pop_front()

	if _seed_recent_speeds.size() < 3:
		return

	var smoothed_speed := 0.0
	for frame_speed in _seed_recent_speeds:
		smoothed_speed += frame_speed
	smoothed_speed /= float(_seed_recent_speeds.size())
	var anchor_distance_gain := (
		sample_position.distance_to(_seed_launch_anchor_position)
		- _seed_launch_anchor_distance
	)
	if (
		anchor_distance_gain > seed_reacting_distance_threshold
		and smoothed_speed > seed_reacting_speed_threshold
	):
		_try_enter_seed_reacting(_seed_reacting_activation_token)


func _try_enter_seed_reacting(activation_token: StringName) -> bool:
	if (
		current_state != CompanionState.FollowingSeed
		or activation_token.is_empty()
		or activation_token != current_activation_token
		or activation_token != _seed_reacting_activation_token
	):
		return false
	var event_key := StringName("seed_reacting|%s" % String(activation_token))
	if not transition_state(
		CompanionState.Reacting,
		&"seed_spatial_reaction",
		activation_token,
		event_key
	):
		return false
	_seed_reacting_presentation_pending = true
	return true


func _consume_seed_reacting_presentation() -> void:
	if not _seed_reacting_presentation_pending:
		return
	_seed_reacting_presentation_pending = false
	_startle_reaction_time_left = maxf(_startle_reaction_time_left, 0.55)


func _process(delta: float) -> void:
	_update_elastic_plant_observation()
	_idle_time += delta
	_reaction_time_left = maxf(0.0, _reaction_time_left - delta)
	_listening_reaction_time_left = maxf(0.0, _listening_reaction_time_left - delta)
	_sharing_reaction_time_left = maxf(0.0, _sharing_reaction_time_left - delta)
	_startle_reaction_time_left = maxf(0.0, _startle_reaction_time_left - delta)
	_curiosity_reaction_time_left = maxf(0.0, _curiosity_reaction_time_left - delta)
	_bell_curiosity_time_left = maxf(0.0, _bell_curiosity_time_left - delta)
	_shell_resonance_time_left = maxf(0.0, _shell_resonance_time_left - delta)
	_consume_seed_reacting_presentation()
	_speech_time_left = maxf(0.0, _speech_time_left - delta)
	_social_memory_pose_time_left = maxf(0.0, _social_memory_pose_time_left - delta)
	_social_demo_time_left = maxf(0.0, _social_demo_time_left - delta)
	_update_wander(delta)

	if is_instance_valid(_visual_root):
		var bob_amount := 0.075 if _reaction_time_left > 0.0 else 0.035
		var bob_speed := 8.0 if _reaction_time_left > 0.0 else 2.1
		_visual_root.position = _base_visual_position
		_visual_root.position.y += sin(_idle_time * bob_speed) * bob_amount
		_visual_root.rotation.z = sin(_idle_time * 1.4) * 0.035
		if _sharing_reaction_time_left > 0.0:
			# A small, deliberate bow distinguishes receiving a shared discovery
			# from the ordinary laugh reaction or the learned listening pose.
			_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, 0.16, 1.0 - exp(-delta * 8.0))
		elif _startle_reaction_time_left > 0.0:
			_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, -0.13, 1.0 - exp(-delta * 11.0))
		elif _curiosity_reaction_time_left > 0.0:
			_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, 0.075, 1.0 - exp(-delta * 7.0))
		elif _reaction_time_left > 0.0:
			_visual_root.rotation.x = sin(_idle_time * 13.0) * 0.08
		else:
			_visual_root.rotation.x = move_toward(_visual_root.rotation.x, 0.0, delta * 2.0)
	if is_instance_valid(_head):
		var head_tilt := 0.0
		if _shell_resonance_time_left > 0.0:
			head_tilt = _shell_resonance_direction * 0.19
		elif _bell_curiosity_time_left > 0.0:
			head_tilt = _bell_curiosity_direction * 0.14
		_head.rotation.z = lerp_angle(_head.rotation.z, head_tilt, 1.0 - exp(-delta * 8.0))

	# The companion's hands are part of the primary player-facing model, not
	# only the separate village-observer graybox. Keep a readable idle sway and
	# give the laugh reaction a clear two-arm gesture.
	var reaction_blend := 1.0 if _reaction_time_left > 0.0 else 0.0
	var listening_blend := 1.0 if _should_hold_listening_pose() else 0.0
	var left_target_z := lerpf(-0.07, -0.62, reaction_blend)
	var right_target_z := lerpf(0.07, 0.62, reaction_blend)
	var target_x := 0.32 * reaction_blend
	# Once A-Xiao learns not to assume what laughter means, he stops
	# celebrating in sync with every laugh and shifts into a quieter,
	# attentive hand-to-chest pose.
	left_target_z = lerpf(left_target_z, 0.24, listening_blend)
	right_target_z = lerpf(right_target_z, -0.24, listening_blend)
	target_x = lerpf(target_x, -0.12, listening_blend)
	# Receiving a shared discovery is not another laugh: A-Xiao lowers his
	# hands toward the chest and gathers them briefly, matching the small bow.
	var curiosity_blend := clampf(_curiosity_reaction_time_left / 0.7, 0.0, 1.0)
	left_target_z = lerpf(left_target_z, 0.12, curiosity_blend)
	right_target_z = lerpf(right_target_z, -0.12, curiosity_blend)
	target_x = lerpf(target_x, -0.06, curiosity_blend)
	var startle_blend := clampf(_startle_reaction_time_left / 0.55, 0.0, 1.0)
	left_target_z = lerpf(left_target_z, 0.42, startle_blend)
	right_target_z = lerpf(right_target_z, -0.42, startle_blend)
	target_x = lerpf(target_x, -0.18, startle_blend)
	var demo_reach_blend := clampf((_social_demo_time_left - 0.82) / 0.48, 0.0, 1.0)
	left_target_z = lerpf(left_target_z, -0.96, demo_reach_blend)
	right_target_z = lerpf(right_target_z, 0.08, demo_reach_blend)
	target_x = lerpf(target_x, -0.32, demo_reach_blend)
	var sharing_blend := clampf(_sharing_reaction_time_left / 0.9, 0.0, 1.0)
	# The laugh blend can still be active during the first receiving frame.
	# Use a stronger inward target so the short share gesture visibly wins that blend.
	left_target_z = lerpf(left_target_z, 0.28, sharing_blend)
	right_target_z = lerpf(right_target_z, -0.28, sharing_blend)
	target_x = lerpf(target_x, -0.22, sharing_blend)
	var arm_follow := 1.0 - exp(-delta * (13.0 if reaction_blend > 0.0 or sharing_blend > 0.0 or startle_blend > 0.0 or curiosity_blend > 0.0 or demo_reach_blend > 0.0 else 5.0))
	if is_instance_valid(_left_arm):
		_left_arm.rotation.z = lerp_angle(_left_arm.rotation.z, left_target_z, arm_follow)
		_left_arm.rotation.x = lerp_angle(_left_arm.rotation.x, target_x, arm_follow)
	if is_instance_valid(_right_arm):
		_right_arm.rotation.z = lerp_angle(_right_arm.rotation.z, right_target_z, arm_follow)
		_right_arm.rotation.x = lerp_angle(_right_arm.rotation.x, target_x, arm_follow)

	var facing_direction := _wander_direction
	if _social_demo_time_left > 0.0 and is_instance_valid(_social_demo_target):
		facing_direction = _social_demo_target.global_position - global_position
		facing_direction.y = 0.0
	elif _social_memory_pose_time_left > 0.0 and is_instance_valid(_social_memory_target):
		facing_direction = _social_memory_target.global_position - global_position
		facing_direction.y = 0.0
	elif _should_wait_with_shy_shell() and not _is_player_within_reaction_range():
		facing_direction = _shy_shell_pod.global_position - global_position
		facing_direction.y = 0.0
	elif _shell_resonance_time_left > 0.0 and is_instance_valid(_shy_shell_pod) and not _is_player_within_reaction_range():
		# When nobody nearby needs a social response, A-Xiao follows the living
		# reply rather than continuing to face his patrol direction.
		facing_direction = _shy_shell_pod.global_position - global_position
		facing_direction.y = 0.0
	elif _bell_curiosity_time_left > 0.0 and is_instance_valid(_hollow_bell_fruit) and not _is_player_within_reaction_range():
		facing_direction = _hollow_bell_fruit.global_position - global_position
		facing_direction.y = 0.0
	elif not _wander_moving and is_instance_valid(_player):
		facing_direction = _player.global_position - global_position
		facing_direction.y = 0.0
	if facing_direction.length_squared() > 0.01:
		var target_yaw := atan2(-facing_direction.x, -facing_direction.z)
		global_rotation.y = lerp_angle(global_rotation.y, target_yaw, 1.0 - exp(-5.0 * delta))

	if is_instance_valid(_speech_label):
		_speech_label.visible = _speech_time_left > 0.0


func _update_wander(delta: float) -> void:
	if delta <= 0.0:
		return
	if _should_wait_with_shy_shell():
		# After learning to listen, A-Xiao makes room for the shell's own timing.
		# He waits at a respectful distance while the player watches, allowing
		# the pod's existing stillness rule to decide whether it peeks.
		_wander_direction = Vector3.ZERO
		_wander_moving = false
		_wander_pause_left = maxf(_wander_pause_left, 0.25)
		return
	if is_instance_valid(_player):
		# Compare on the ground plane: the player capsule origin is elevated
		# above A-Xiao's floor-level root, so full 3D distance shortens the
		# intended social radius and makes the pause inconsistent on slopes.
		var player_offset := _player.global_position - global_position
		player_offset.y = 0.0
		if player_offset.length() <= social_pause_range:
			_wander_direction = Vector3.ZERO
			_wander_moving = false
			_wander_pause_left = maxf(_wander_pause_left, 0.25)
			return
	if _wander_pause_left > 0.0:
		_wander_pause_left = maxf(0.0, _wander_pause_left - delta)
		if _wander_pause_left > 0.0:
			_wander_direction = Vector3.ZERO
			_wander_moving = false
			return
	if not _wander_moving:
		_wander_target = _wander_home_position + _wander_offset(_wander_index)
		_wander_moving = true
	var direction := _wander_target - global_position
	direction.y = 0.0
	var distance := direction.length()
	if distance <= 0.06:
		global_position = Vector3(_wander_target.x, _wander_home_position.y, _wander_target.z)
		_wander_direction = Vector3.ZERO
		_wander_moving = false
		_wander_index = (_wander_index + 1) % 4
		_wander_pause_left = 1.15
		return
	_wander_direction = direction / distance
	var step := minf(distance, wander_speed * delta)
	global_position += _wander_direction * step
	global_position.y = _wander_home_position.y


func _should_wait_with_shy_shell() -> bool:
	if not _has_learned_not_to_assume() or not is_instance_valid(_player) or not is_instance_valid(_shy_shell_pod):
		return false
	var player_offset := _player.global_position - _shy_shell_pod.global_position
	player_offset.y = 0.0
	var companion_offset := global_position - _shy_shell_pod.global_position
	companion_offset.y = 0.0
	return (
		player_offset.length() <= _shy_shell_pod.activation_radius
		and player_offset.length() > _shy_shell_pod.startle_radius + 0.45
		and companion_offset.length() <= _shy_shell_pod.companion_peek_radius
	)


func _wander_offset(index: int) -> Vector3:
	# Once the player connects two separate encounter experiences, A-Xiao
	# becomes more willing to explore instead of pacing only around his home.
	# The larger loop is still local, pauses for nearby social contact, and
	# never moves the player or changes any encounter collision.
	var radius_scale := 1.0
	if is_instance_valid(_level_flow):
		var progress := _level_flow.get_progress_snapshot()
		if (
			progress.has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
			or progress.has_milestone(LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN)
		):
			radius_scale = 1.55
	var radius := wander_radius * radius_scale
	match posmod(index, 4):
		0:
			return Vector3(radius * 0.85, 0.0, radius * 0.3)
		1:
			return Vector3(-radius * 0.65, 0.0, radius * 0.75)
		2:
			return Vector3(-radius * 0.85, 0.0, -radius * 0.3)
		_:
			return Vector3(radius * 0.65, 0.0, -radius * 0.75)


func get_wander_home_position() -> Vector3:
	return _wander_home_position


func can_interact(actor: Node3D) -> bool:
	return (
		is_instance_valid(actor)
		and actor.global_position.distance_to(get_interaction_point()) <= interaction_range
	)


func get_interaction_point() -> Vector3:
	return global_position + Vector3.UP * 1.15


func get_interaction_label() -> StringName:
	return &"交谈"


func request_interaction(actor: Node3D, _sequence: int) -> bool:
	if not can_interact(actor):
		return false

	# Any accepted first conversation establishes the relationship, including
	# special discovery/reflection branches that return before ordinary dialogue.
	var has_met_before := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_MET_A_XIAO)
	)
	if not has_met_before and is_instance_valid(_level_flow):
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_MET_A_XIAO)

	var has_shared_quiet_echo_seed := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED
		)
	)
	var has_shared_root_echo_seed := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_SHARED_ROOT_ECHO_SEED
		)
	)
	var has_reflected_root_echo_seed := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED
		)
	)

	var has_observed_shared_correction := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION
		)
	)
	var has_reflected_shared_correction := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_REFLECTED_SHARED_CORRECTION
		)
	)
	if has_observed_shared_correction and not has_reflected_shared_correction:
		_interaction_count += 1
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_SHARED_CORRECTION)
		_show_speech("你改变了种荚的路线，他们没有继续照着旧节拍争着接。\n一个人发现了新的位置，另一个人也愿意停下来确认。原来不一样，也可以一起弄明白。")
		return true
	var has_observed_reciprocal_echo := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO
		)
	)
	var has_reflected_reciprocal_echo := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_REFLECTED_RECIPROCAL_ECHO
		)
	)
	if has_observed_reciprocal_echo and not has_reflected_reciprocal_echo:
		_interaction_count += 1
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_RECIPROCAL_ECHO)
		_show_speech("森林里的远枝没有再照着近枝的方向重复。\n它像是在回应，却没有照搬。你在村里见过这样的事：先看清对方正在做什么，再决定自己怎么回应。")
		return true
	if has_shared_root_echo_seed and not has_reflected_root_echo_seed:
		_interaction_count += 1
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED)
		_show_speech("你在高处等到它显现，又亲自走过去把它带了回来。\n远处的枝条只会重复声音，这颗种子却像是在等一个真正来到这里的人。")
		return true
	var has_reflected_quiet_echo_seed := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED
		)
	)
	if has_shared_quiet_echo_seed and not has_reflected_quiet_echo_seed:
		_interaction_count += 1
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED)
		_show_speech("你愿意把它带回来告诉我……\n我也会记住这次不是我先猜出来的，是你愿意和我分享。")
		return true
	_interaction_count += 1
	var line := ""
	var has_learned_not_to_assume := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME
		)
	)
	if _interaction_count == 1 and has_observed_reciprocal_echo and has_reflected_reciprocal_echo:
		line = "你说过森林里的远枝学会了换个方向回应。\n我想起村里的两个人：回应不一定要和对方做得一模一样。"
	elif _interaction_count == 1 and has_shared_quiet_echo_seed and has_reflected_quiet_echo_seed:
		line = "我还记得你带回来的那颗静息回声种。\n有些发现，要等别人愿意分享，才真正属于我们。"
	elif _interaction_count == 1 and has_learned_not_to_assume:
		line = "我还记得上次我把你的笑理解成开心。\n这次我先听你说，不急着猜。"
	elif _interaction_count == 1 and has_met_before:
		line = "你又来了！\n上次我好像接得太快了，这次我先听你说。"
	elif _interaction_count == 1:
		line = "嘿！你来了！\n你为什么笑？"
	elif _interaction_count == 2:
		line = "我刚才是不是接得太快了？"
	elif _interaction_count == 3:
		line = "等等……笑起来一定代表开心吗？"
	else:
		line = "这次我先不乱猜。"

	_show_speech(line)
	return true


func get_interaction_count() -> int:
	return _interaction_count


func perform_social_laugh_demo(target: Node3D) -> bool:
	if not is_instance_valid(target):
		return false
	_social_demo_target = target
	_social_demo_time_left = 1.35
	_social_demo_count += 1
	_reaction_time_left = 1.05
	_listening_reaction_time_left = 0.0
	_sharing_reaction_time_left = 0.0
	_startle_reaction_time_left = 0.0
	return true


func get_social_demo_count() -> int:
	return _social_demo_count


func get_social_demo_time_left() -> float:
	return _social_demo_time_left


func remember_social_event(record: Dictionary, target: Node3D) -> bool:
	if record.is_empty() or not is_instance_valid(target):
		return false
	var outcome := StringName(record.get("outcome", ""))
	if outcome != &"misread" and outcome != &"shared":
		return false
	_social_memory_record = record.duplicate(true)
	_social_memory_target = target
	_social_demo_time_left = 0.0
	_social_demo_target = null
	_social_memory_pose_time_left = 1.25
	_social_memory_replay_pending = true
	_reaction_time_left = 0.0
	if outcome == &"misread":
		_listening_reaction_time_left = maxf(_listening_reaction_time_left, 1.0)
		_startle_reaction_time_left = maxf(_startle_reaction_time_left, 0.45)
	else:
		_sharing_reaction_time_left = maxf(_sharing_reaction_time_left, 1.0)
	return true


func get_social_memory_record() -> Dictionary:
	return _social_memory_record.duplicate(true)


func get_social_memory_replay_pending() -> bool:
	return _social_memory_replay_pending


func _on_player_expression(pulse_token: StringName, expression_id: StringName, _sequence: int, _actor_id: String) -> void:
	if expression_id != &"laugh" or pulse_token.is_empty() or not is_instance_valid(_player):
		return
	if _player.global_position.distance_to(global_position) > reaction_range:
		return
	if _seen_laugh_pulse_tokens.has(pulse_token):
		return

	_seen_laugh_pulse_tokens[pulse_token] = true

	if _social_memory_replay_pending:
		_social_memory_replay_pending = false
		_reaction_time_left = 0.0
		reacted_to_expression.emit(expression_id)
		if _social_memory_record.get("outcome", "") == "misread":
			_listening_reaction_time_left = maxf(_listening_reaction_time_left, 1.15)
			_startle_reaction_time_left = maxf(_startle_reaction_time_left, 0.42)
		else:
			_sharing_reaction_time_left = maxf(_sharing_reaction_time_left, 1.15)
		return

	_reaction_time_left = 0.72
	if _has_learned_not_to_assume():
		_listening_reaction_time_left = 0.72
	reacted_to_expression.emit(expression_id)
	if (
		is_instance_valid(_level_flow)
		and _is_player_within_social_range()
		and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED)
		and not _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_ROOT_ECHO_SEED)
	):
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_SHARED_ROOT_ECHO_SEED)
		_sharing_reaction_time_left = 0.9
		_show_speech("你真的走到树根高处，把那颗种子带回来了。\n它没有因为远处的笑声就出现，是你先找到地方，再让它回应。")
		return
	if (
		is_instance_valid(_level_flow)
		and _is_player_within_social_range()
		and _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_FOUND_QUIET_ECHO_SEED)
		and not _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED)
	):
		_level_flow.confirm_milestone(LevelFlow.MILESTONE_SHARED_QUIET_ECHO_SEED)
		_sharing_reaction_time_left = 0.9
		_show_speech("你在树林里等到了那颗静息回声种。\n它没有追着声音跑，是等到自己的节奏停下来才醒的。")
		return
	var has_connected_mimic_pattern := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_CONNECTED_MIMIC_PATTERN
		)
	)
	if has_connected_mimic_pattern:
		_show_speech("它记住了你之前站的地方，却没记住你为什么能站在那里。\n你后来自己找到了真正能站稳的地方。")
		return
	var has_found_true_root_landing := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_FOUND_TRUE_ROOT_LANDING
		)
	)
	if has_found_true_root_landing:
		_show_speech("这次你没有跟着它走向旧位置。\n你自己确认了，真正能站稳的地方在哪里。")
		return
	var has_observed_mimic_stale_copy := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_MIMIC_STALE_COPY
		)
	)
	if has_observed_mimic_stale_copy:
		_show_speech("它记住了你刚才走过的位置，可根板已经挪开了。\n它复制了动作，却没看见动作成立的条件。")
		return
	var has_connected_misread_pattern := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN
		)
	)
	if has_connected_misread_pattern:
		_show_speech("树林里的树洞重复旧方向，营地的人却把你的笑当成喝彩。\n你已经把树林和营地的事联系起来了。")
		return
	var has_observed_applause_misread := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD
		)
	)
	if has_observed_applause_misread:
		var has_observed_stale_echo := _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_STALE_ECHO
		)
		if has_observed_stale_echo:
			if _level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN):
				_show_speech("你已经把树林和营地的事联系起来了。\n动作可以照着做，声音也可以听见，但理解不能只靠照搬。")
			else:
				_level_flow.confirm_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN)
				_show_speech("树林里的树洞重复了旧方向，营地的人却把你的笑当成喝彩。\n同一个动作或声音，别人可能会理解成完全不同的事。")
		else:
			_show_speech("营地的人把你的笑当成喝彩，还认真谢了幕。\n他们理解了你的声音，却未必理解你为什么笑。")
		return
	var has_observed_stale_echo := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_OBSERVED_STALE_ECHO
		)
	)
	if has_observed_stale_echo:
		_show_speech("你在树林里发现了它只会重复旧方向。\n原来看到动作，还要看它有没有理解现在发生的事。")
		return
	var has_learned_not_to_assume := (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME
		)
	)
	if has_learned_not_to_assume:
		_show_speech("我记住了。\n笑也可能有很多意思，我先听你说。")
		return

	_laugh_reaction_count += 1
	match _laugh_reaction_count:
		1:
			_show_speech("哈哈！\n你看起来心情不错！")
		2:
			_show_speech("你又笑了……\n我是不是把事情想得太简单了？")
		3:
			if is_instance_valid(_level_flow):
				_level_flow.confirm_milestone(LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME)
			_listening_reaction_time_left = 0.72
			_show_speech("原来笑也可能有很多意思。\n刚才是我猜得太快了。")
		_:
			_show_speech("好，我先不乱猜了。")


func _on_hollow_bell_chimed(pulse_token: StringName) -> void:
	if pulse_token.is_empty() or not is_instance_valid(_hollow_bell_fruit):
		return
	var sound_offset := _hollow_bell_fruit.global_position - global_position
	sound_offset.y = 0.0
	# A-Xiao can hear the small chime beyond his normal social-reaction radius.
	if sound_offset.length() > 10.0:
		return
	_bell_curiosity_time_left = 0.9
	_bell_curiosity_direction = signf(sound_offset.x)
	# When the player is close, A-Xiao is already responding to their laugh;
	# keep that social response and let the head turn carry the ambient reaction.
	# A distant chime can receive its own line when no nearby laugh needs answering.
	var player_is_nearby := (
		is_instance_valid(_player)
		and _player.global_position.distance_to(global_position) <= reaction_range
	)
	if not player_is_nearby and _speech_time_left <= 0.0:
		_show_speech("咦？刚才那声……\n像是从树那边传来的。")


func _on_shy_shell_bell_resonated(_sound_origin: Vector3) -> void:
	if not is_instance_valid(_shy_shell_pod):
		return
	var shell_offset := _shy_shell_pod.global_position - global_position
	shell_offset.y = 0.0
	if shell_offset.length() > reaction_range:
		return
	# He notices the second life answering the bell, not just the sound itself.
	# The shell's direction briefly takes priority over the bell's direction.
	_shell_resonance_time_left = 0.68
	_shell_resonance_direction = signf(shell_offset.x)
	var player_is_nearby := (
		is_instance_valid(_player)
		and _player.global_position.distance_to(global_position) <= reaction_range
	)
	if not player_is_nearby and _speech_time_left <= 0.0 and _bell_curiosity_time_left <= 0.0:
		_curiosity_reaction_time_left = maxf(_curiosity_reaction_time_left, 0.55)
		_show_speech("咦……不是树在响。\n是它也听见了，轻轻回应了一下。")


func _on_shy_shell_startled() -> void:
	if not is_instance_valid(_shy_shell_pod):
		return
	if global_position.distance_to(_shy_shell_pod.global_position) > reaction_range:
		return
	# A-Xiao reacts to the shell's actual retreat, not to the player's approach
	# intent. His brief recoil is independent of the shell's own closing motion.
	_startle_reaction_time_left = 0.55
	_show_speech("它刚才明明探出头了……\n你一靠近，它又把自己藏起来了。嗯，我也有点想躲。")


func _on_shy_shell_peeked_for_companion() -> void:
	if not is_instance_valid(_shy_shell_pod):
		return
	if global_position.distance_to(_shy_shell_pod.global_position) > reaction_range:
		return
	# The shell chooses to peek when A-Xiao waits nearby without approaching.
	_curiosity_reaction_time_left = 0.7
	_show_speech("我没有碰它……\n它好像只是发现我没有急着过去。")


func is_wandering() -> bool:
	return _wander_moving


func _is_player_within_social_range() -> bool:
	if not is_instance_valid(_player):
		return false
	var player_offset := _player.global_position - global_position
	player_offset.y = 0.0
	return player_offset.length() <= interaction_range


func _is_player_within_reaction_range() -> bool:
	return (
		is_instance_valid(_player)
		and _player.global_position.distance_to(global_position) <= reaction_range
	)


func _should_hold_listening_pose() -> bool:
	if _listening_reaction_time_left > 0.0:
		return true
	if not _has_learned_not_to_assume() or not is_instance_valid(_player):
		return false
	var player_offset := _player.global_position - global_position
	player_offset.y = 0.0
	return player_offset.length() <= interaction_range


func _has_learned_not_to_assume() -> bool:
	return (
		is_instance_valid(_level_flow)
		and _level_flow.get_progress_snapshot().has_milestone(
			LevelFlow.MILESTONE_AXIAO_LEARNED_NOT_TO_ASSUME
		)
	)


func _show_speech(line: String) -> void:
	spoke.emit(line, _interaction_count)
	if not is_instance_valid(_speech_label):
		return
	_speech_label.text = line
	_speech_time_left = speech_duration
	_speech_label.visible = true
