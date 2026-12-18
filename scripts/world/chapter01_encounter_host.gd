extends Node
class_name Chapter01EncounterHost
## Composes the Little Timid encounter with the chapter's single shared runtime.
## This host owns only encounter entry/exit and player-facing status presentation.

## Recovery confirmation policy: a fall entering the moss trigger only opens a
## pending contact; recovery is confirmed after N consecutive stable-grounding
## frames on the moss shelf, and an abandoned pending times out after T frames.
const RECOVERY_CONFIRM_FRAMES: int = 6
const RECOVERY_PENDING_TIMEOUT: int = 30
const RECOVERY_REGION_X: float = 4.0
const RECOVERY_REGION_Z_MIN: float = -36.5
const RECOVERY_REGION_Z_MAX: float = -26.5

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
@export var exit_trigger_path: NodePath
@export var root_bridge_path: NodePath
@export var companion_path: NodePath
@export var tether_presenter_path: NodePath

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
var _recovery_ground: StaticBody3D
var _exit_trigger: Area3D
var _root_bridge: RootBridgeController
var _companion: LittleTimidCompanion
var _tether_presenter: TetherConnectionPresenter
var _debug_challenge_observer: Node
var _debug_frame_time_overlay: Control
var _completed_this_session: bool = false
var _completion_locked_run_id: StringName = &""
var _initialized: bool = false
var _suppress_restore_reconcile_once: bool = false
var _entry_poll_suspended_frames: int = 0
## Moss recovery pending-contact state (host-private; not part of the motor snapshot).
var _recovery_pending: bool = false
var _recovery_pending_tick: int = -1
var _recovery_valid_run: int = 0
var _recovery_confirmed_this_run: bool = false


func _physics_process(_delta: float) -> void:
	if not _initialized or not is_instance_valid(_player):
		return
	if _entry_poll_suspended_frames > 0:
		_entry_poll_suspended_frames -= 1
		return
	# Recovery pending polling must run whether or not the encounter run is active;
	# the exit/bounds branches below early-return and must not skip it.
	_poll_recovery_pending()
	if _encounter.is_run_active():
		# The player may enter the exit volume while still airborne. Keep checking
		# until the motor confirms stable contact with EastLanding.
		var run_id := _encounter.get_run_id()
		if (
			_encounter.is_stable_passage_exit_pending(run_id)
			and is_instance_valid(_exit_trigger)
			and _exit_trigger.overlaps_body(_player)
			and _motor.get_snapshot().grounded
		):
			_encounter.confirm_east_exit_from_zone(run_id)
		return
	# Area3D body_entered can be missed after a teleport/reset. Poll the
	# authoritative overlap so re-entering the gorge always restores its controls.
	# The restore suspension window must not be skipped here: stale overlap caches
	# in the first ticks after teleport must not open a fresh run and reset the lock.
	if (
		_entry_poll_suspended_frames <= 0
		and not _completed_this_session
		and is_instance_valid(_bounds)
		and _bounds.overlaps_body(_player)
	):
		_start_encounter_run_if_needed()


func _ready() -> void:
	_resolve_runtime_nodes()
	if not _has_valid_runtime():
		push_error("Chapter01EncounterHost: required shared chapter runtime is missing.")
		return

	# TETHER is unavailable outside the encounter's explicit run context.
	_tether.set_context(&"", false)
	_touch_controls.set_tether_mode(false)

	_tether_presenter.bind_controller(_tether)

	if not _encounter.bind_runtime(_tether, _resolver, _player, _motor):
		push_error("Chapter01EncounterHost: encounter rejected shared runtime binding.")
		return

	_connect_runtime_hooks()

	_initialized = true


func _enter_tree() -> void:
	# _ready() is not called again when this host/scene is detached and re-added.
	# Rebind services and restore encounter presentation on every re-entry.
	if _initialized:
		call_deferred("_rebind_after_enter_tree")


func _rebind_after_enter_tree() -> void:
	if not is_inside_tree():
		return
	_resolve_runtime_nodes()
	if not _has_valid_runtime():
		push_error("Chapter01EncounterHost: runtime unavailable after scene re-entry.")
		return
	_tether.set_context(&"", false)
	_touch_controls.set_tether_mode(false)
	_touch_controls.set_tether_active(false)
	_tether_presenter.bind_controller(_tether)
	if not _encounter.bind_runtime(_tether, _resolver, _player, _motor):
		push_error("Chapter01EncounterHost: encounter runtime rebind failed.")
		return
	_connect_runtime_hooks()
	_set_instruction("阿笑正在看着你，种子似乎也在听。")
	# Area body_entered is not guaranteed to fire when an already-overlapping
	# player returns with a detached scene. Reconcile the overlap after physics.
	await get_tree().physics_frame
	if is_inside_tree() and is_instance_valid(_bounds) and _bounds.overlaps_body(_player):
		_on_encounter_bounds_body_entered(_player)


func _exit_tree() -> void:
	if is_instance_valid(_tether_presenter):
		_tether_presenter.end_run()
	if is_instance_valid(_touch_controls):
		_touch_controls.set_tether_mode(false)
		_touch_controls.set_tether_active(false)
	if _initialized and is_instance_valid(_encounter) and _encounter.is_run_active():
		_encounter.abort_run(&"chapter_scene_unloaded")


func _connect_runtime_hooks() -> void:
	# Subscribe before the host's completion handler ends the run and resets its context.
	_install_debug_challenge_observer()
	_install_debug_frame_time_overlay()
	if not _bounds.body_entered.is_connected(_on_encounter_bounds_body_entered):
		_bounds.body_entered.connect(_on_encounter_bounds_body_entered)
	if not _bounds.body_exited.is_connected(_on_encounter_bounds_body_exited):
		_bounds.body_exited.connect(_on_encounter_bounds_body_exited)
	if not _recovery_trigger.body_entered.is_connected(_on_moss_recovery_trigger_body_entered):
		_recovery_trigger.body_entered.connect(_on_moss_recovery_trigger_body_entered)
	if not _exit_trigger.body_entered.is_connected(_on_east_exit_trigger_body_entered):
		_exit_trigger.body_entered.connect(_on_east_exit_trigger_body_entered)
	if not _level_flow.respawn_started.is_connected(_on_respawn_started):
		_level_flow.respawn_started.connect(_on_respawn_started)
	if not _encounter.challenge_completed.is_connected(_on_challenge_completed):
		_encounter.challenge_completed.connect(_on_challenge_completed)
	if not _encounter.run_aborted.is_connected(_on_run_aborted):
		_encounter.run_aborted.connect(_on_run_aborted)
	if not _tether.session_rejected.is_connected(_on_tether_session_rejected):
		_tether.session_rejected.connect(_on_tether_session_rejected)
	if not _tether.session_state_changed.is_connected(_on_tether_session_state_changed):
		_tether.session_state_changed.connect(_on_tether_session_state_changed)
	if not _companion.state_changed.is_connected(_on_companion_state_changed):
		_companion.state_changed.connect(_on_companion_state_changed)
	if not _root_bridge.bridge_state_changed.is_connected(_on_bridge_state_changed):
		_root_bridge.bridge_state_changed.connect(_on_bridge_state_changed)
	if not _encounter.stable_passage_committed.is_connected(_on_stable_passage_committed):
		_encounter.stable_passage_committed.connect(_on_stable_passage_committed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)


func _install_debug_challenge_observer() -> void:
	if not OS.is_debug_build():
		return
	if not is_instance_valid(_debug_challenge_observer):
		# Keep the debug logger out of the static scene/resource dependency graph.
		var observer_script := load("res://scripts/debug/challenge_completed_observer.gd") as Script
		if not is_instance_valid(observer_script):
			return
		_debug_challenge_observer = observer_script.new() as Node
		if not is_instance_valid(_debug_challenge_observer):
			return
		_debug_challenge_observer.name = "DebugChallengeCompletedObserver"
		add_child(_debug_challenge_observer)
	var wind := _encounter.get_node_or_null(_encounter.wind_cycle_path) as WindCycleController
	if not bool(_debug_challenge_observer.call("bind", _encounter, _player, _motor, _root_bridge, _companion, _tether, wind)):
		_debug_challenge_observer.queue_free()
		_debug_challenge_observer = null


func _install_debug_frame_time_overlay() -> void:
	if not OS.is_debug_build() or is_instance_valid(_debug_frame_time_overlay):
		return
	# Dynamically load the diagnostics panel so Release has no static script dependency.
	var hud := get_node_or_null("../HUD") as CanvasLayer
	if not is_instance_valid(hud):
		return
	var overlay_script := load("res://scripts/debug/frame_time_debug_overlay.gd") as Script
	if not is_instance_valid(overlay_script):
		return
	_debug_frame_time_overlay = overlay_script.new() as Control
	if not is_instance_valid(_debug_frame_time_overlay):
		return
	_debug_frame_time_overlay.name = "FrameTimeDebugOverlay"
	hud.add_child(_debug_frame_time_overlay)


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
	_exit_trigger = get_node_or_null(exit_trigger_path) as Area3D
	if is_instance_valid(_recovery_trigger):
		_recovery_ground = _recovery_trigger.get_parent().get_node_or_null("../Geometry/MossRecoveryGround") as StaticBody3D
	_root_bridge = get_node_or_null(root_bridge_path) as RootBridgeController
	_companion = get_node_or_null(companion_path) as LittleTimidCompanion
	_tether_presenter = get_node_or_null(tether_presenter_path) as TetherConnectionPresenter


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
		and is_instance_valid(_exit_trigger)
		and is_instance_valid(_root_bridge)
		and is_instance_valid(_companion)
		and is_instance_valid(_tether_presenter)
	)


func _on_encounter_bounds_body_entered(body: Node3D) -> void:
	if body != _player:
		return
	_start_encounter_run_if_needed()


func _start_encounter_run_if_needed() -> void:
	if _completed_this_session or _encounter.is_run_active():
		return
	var run_id := _encounter.begin_run()
	if run_id.is_empty():
		push_error("Chapter01EncounterHost: encounter run could not start.")
		return
	_completion_locked_run_id = &""
	# A genuinely new encounter run earns an independent recovery qualification;
	# the previous run's recovery lock does not carry over.
	_recovery_confirmed_this_run = false
	_clear_recovery_pending()
	_touch_controls.set_tether_mode(true)
	_tether_presenter.begin_run(run_id)
	_set_instruction("前方的根桥断开了。观察风和藤蔓，点按「牵念」建立连接；连接后可以自由移动和跳跃。再点一次可主动断开。")


func _on_encounter_bounds_body_exited(body: Node3D) -> void:
	if body != _player or not _encounter.is_run_active():
		return
	_encounter.abort_run(&"player_left_encounter_bounds")


func _on_respawn_started() -> void:
	# Out-of-bounds respawns bypass the moss trigger. Normalize both paths before
	# LevelFlow teleports the player and emits progress_restored.
	if _encounter.is_run_active():
		_encounter.abort_run(&"player_out_of_bounds")
	_tether_presenter.end_run()
	_tether.cancel_input(InputIntent.CancelReason.INPUT_DISABLED)
	_touch_controls.set_tether_active(false)
	_touch_controls.set_tether_mode(false)
	_suppress_restore_reconcile_once = true
	# Drop any stale recovery pending contact before the teleport. This clears the
	# pending triple only; it does not reset the current run's confirmed lock.
	_clear_recovery_pending()


func _on_east_exit_trigger_body_entered(body: Node3D) -> void:
	if body != _player or not _encounter.is_run_active():
		return
	_encounter.confirm_east_exit_from_zone(_encounter.get_run_id())


func _on_moss_recovery_trigger_body_entered(body: Node3D) -> void:
	if body != _player:
		return
	# The moss shelf is a safe failure surface, not a second route. Entering the
	# volume only opens a pending contact; the encounter/respawn sequence waits
	# until the motor reports stable grounding on the moss (see _poll_recovery_pending).
	if _recovery_confirmed_this_run:
		return
	_begin_recovery_pending()


func _begin_recovery_pending() -> void:
	if _recovery_pending:
		return
	_recovery_pending = true
	_recovery_pending_tick = _motor.get_snapshot().physics_tick if is_instance_valid(_motor) else -1
	_recovery_valid_run = 0


func _clear_recovery_pending() -> void:
	_recovery_pending = false
	_recovery_pending_tick = -1
	_recovery_valid_run = 0


func _in_recovery_region(pos: Vector3) -> bool:
	return absf(pos.x) <= RECOVERY_REGION_X and pos.z >= RECOVERY_REGION_Z_MIN and pos.z <= RECOVERY_REGION_Z_MAX


func _poll_recovery_pending() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_motor):
		_clear_recovery_pending()
		return
	# body_entered can be missed after a teleport/reset; the authoritative overlap
	# starts a pending contact the same way the signal handler would.
	if not _recovery_pending and not _recovery_confirmed_this_run:
		if is_instance_valid(_recovery_trigger) and _recovery_trigger.overlaps_body(_player):
			_begin_recovery_pending()
		else:
			return

	var snap := _motor.get_snapshot()
	var pos := _player.global_position
	var inside := is_instance_valid(_recovery_trigger) and _recovery_trigger.overlaps_body(_player)
	var region := _in_recovery_region(pos)
	if not inside and not region:
		_clear_recovery_pending()
		return

	var valid: bool = snap.grounded and is_instance_valid(_recovery_ground) \
		and snap.floor_collider_id == _recovery_ground.get_instance_id() and region
	if valid:
		_recovery_valid_run += 1
	else:
		_recovery_valid_run = 0

	if _recovery_valid_run >= RECOVERY_CONFIRM_FRAMES:
		_confirm_recovery()
		return
	if _recovery_pending_tick >= 0 and snap.physics_tick - _recovery_pending_tick >= RECOVERY_PENDING_TIMEOUT:
		_clear_recovery_pending()


func _confirm_recovery() -> void:
	# Lock this run before ending the tether: the recovery lock survives the abort,
	# restore and respawn of this run; it only resets when a new run begins.
	_recovery_confirmed_this_run = true
	_clear_recovery_pending()
	# The moss shelf is a safe failure surface, not a second route. Close the
	# encounter explicitly before asking LevelFlow to move the player.
	if _encounter.is_run_active():
		_encounter.abort_run(&"player_motion_reset")
	_tether_presenter.end_run()
	_tether.cancel_input(InputIntent.CancelReason.INPUT_DISABLED)
	_touch_controls.set_tether_active(false)
	_touch_controls.set_tether_mode(false)
	# This restore has a known destination: the chapter checkpoint, which is
	# outside EncounterBounds. Do not run the generic overlap reconciliation
	# against a potentially stale physics overlap cache immediately after teleport.
	_suppress_restore_reconcile_once = true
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
	# Completion is terminal for this run's HUD. Lock before ending the tether,
	# because ending it can synchronously emit stale bridge/companion updates.
	_completion_locked_run_id = run_id
	_completed_this_session = true
	var route_label := "观察绕行" if route_id == &"observation_detour" else "直接跨越"
	_set_instruction("小怂主动帮你固定了藤桥。\n你们一起通过了断根风道（%s）。" % route_label)
	_tether_presenter.end_run(run_id)
	_encounter.finish_run()
	_touch_controls.set_tether_mode(false)



func _on_progress_restored(_snapshot: ProgressSnapshot) -> void:
	# PhysicsServer overlap lists can still describe the pre-teleport position
	# during the first ticks after reset. Let them settle before polling entry.
	_entry_poll_suspended_frames = 2
	if _suppress_restore_reconcile_once:
		_suppress_restore_reconcile_once = false
		return
	call_deferred("_reconcile_encounter_after_restore")


func _reconcile_encounter_after_restore() -> void:
	if not is_inside_tree() or not is_instance_valid(_bounds) or not is_instance_valid(_player):
		return
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(_bounds) or not is_instance_valid(_player):
		return
	if _bounds.overlaps_body(_player):
		_start_encounter_run_if_needed()
	else:
		_touch_controls.set_tether_active(false)
		_touch_controls.set_tether_mode(false)


func _on_stable_passage_committed(run_id: StringName) -> void:
	if _can_update_run_instruction(run_id):
		_set_instruction("你已经安全通过藤桥！继续前往东侧出口，完成这段路程。")


func _on_tether_session_rejected(reason: StringName, _input_sequence: int) -> void:
	if not is_instance_valid(_encounter) or not _encounter.is_run_active():
		return
	if _completion_locked_run_id == _encounter.get_run_id():
		return
	match reason:
		&"no_target":
			_set_instruction("先把镜头对准藤蔓锚点，再点按牵念建立连接。")
		&"out_of_range":
			_set_instruction("离藤蔓太远或角度偏了。靠近一些，再把镜头对准锚点并重新点按。")
		&"occluded":
			_set_instruction("藤蔓被遮住了。换个位置或角度，让它出现在视线里。")
		&"target_busy":
			_set_instruction("这段藤蔓暂时无法连接，试试另一处锚点。")
		&"unsupported":
			_set_instruction("这里还不能建立牵念。寻找带有藤蔓的连接点。")
		_:
			_set_instruction("牵念没有接上。重新对准藤蔓，再点按一次。")


func _on_tether_session_state_changed(state: int, _session_id: StringName) -> void:
	if is_instance_valid(_touch_controls):
		_touch_controls.set_tether_active(state == TetherSessionController.State.ACTIVE)


func _on_companion_state_changed(state: int, run_id: StringName) -> void:
	if not _can_update_run_instruction(run_id):
		return
	if _encounter.is_stable_passage_exit_pending(run_id):
		_set_instruction("你已经安全通过藤桥！继续前往东侧出口，完成这段路程。")
		return
	match state:
		LittleTimidCompanion.State.ALERTED:
			_set_instruction("小怂注意到了你的牵念。")
		LittleTimidCompanion.State.SIGNALING:
			_set_instruction("小怂正在回应牵念。连接已建立，你可以调整站位。")
		LittleTimidCompanion.State.APPROACHING_ANCHOR:
			_set_instruction("小怂正沿着根枝，去固定另一端。")
		LittleTimidCompanion.State.ANCHORING:
			_set_instruction("小怂正在固定藤蔓……")
		LittleTimidCompanion.State.FIXED_ANCHOR_ACTIVE:
			_set_instruction("小怂已经固定住另一端！留意风势，准备选择跨越时机。")
		LittleTimidCompanion.State.RECOVERING:
			_set_instruction("牵念中断了，小怂暂时停下。重新连接后，它会接着刚才的路线前进。")


func _on_bridge_state_changed(state: int, run_id: StringName) -> void:
	if not _can_update_run_instruction(run_id):
		return
	if _encounter.is_stable_passage_exit_pending(run_id):
		_set_instruction("你已经安全通过藤桥！继续前往东侧出口，完成这段路程。")
		return
	match state:
		RootBridgeController.State.UNSTABLE:
			_set_instruction("藤桥还没稳住。镜头对准藤端，点按牵念建立连接。")
		RootBridgeController.State.PLAYER_TENSIONED:
			_set_instruction("牵念已连接。让小怂靠近另一端；你可以移动、观察和跳跃。")
		RootBridgeController.State.COMPANION_ANCHORED:
			_set_instruction("小怂已经固定另一端，但你的牵念没有连接。重新点按牵念，桥才会稳定。")
		RootBridgeController.State.PASSAGE_STABLE:
			_set_instruction("风势减弱，藤桥稳定了！沿桥通过。牵念会保持连接，再点按可断开。")
		RootBridgeController.State.RECOVERING:
			_set_instruction("风势太强，藤桥暂时不稳定。观察风向，等待安全窗口或选择观察路线。")


func _can_update_run_instruction(run_id: StringName) -> bool:
	return _is_current_run(run_id) and _completion_locked_run_id != run_id


func _is_current_run(run_id: StringName) -> bool:
	return (
		not run_id.is_empty()
		and is_instance_valid(_encounter)
		and _encounter.is_run_active()
		and _encounter.get_run_id() == run_id
	)


func _on_run_aborted(run_id: StringName, reason: StringName) -> void:
	if is_instance_valid(_tether_presenter):
		_tether_presenter.end_run(run_id)
	if is_instance_valid(_touch_controls):
		_touch_controls.set_tether_active(false)
		_touch_controls.set_tether_mode(false)
	# An abort drops any pending contact, but must not reset the confirmed recovery
	# lock; the lock is cleared only when a fresh encounter run begins.
	_clear_recovery_pending()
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
