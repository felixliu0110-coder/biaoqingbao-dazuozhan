extends Node3D
class_name LittleTimidEncounterPlayground
## Runnable host scene for on-device graybox checks of the Little Timid encounter.
## Owns service composition only; encounter rules and player motion remain in their modules.

@onready var _player: CharacterBody3D = $Player
@onready var _motor: CharacterMotor = $Player/CharacterMotor
@onready var _resolver: TetherTargetResolver = $TetherTargetResolver
@onready var _tether: TetherSessionController = $TetherSessionController
@onready var _encounter: LittleTimidEncounterController = $LittleTimidRootGorge/RouteEvidence/EncounterController
@onready var _touch_controls: TouchControls = $HUD/TouchControls


func _ready() -> void:
	_touch_controls.set_tether_mode(true)
	if not _tether.session_state_changed.is_connected(_on_tether_session_state_changed):
		_tether.session_state_changed.connect(_on_tether_session_state_changed)
	if not _encounter.bind_runtime(_tether, _resolver, _player, _motor):
		push_error("LittleTimidEncounterPlayground: failed to bind encounter runtime services.")
		return
	if _encounter.begin_run().is_empty():
		push_error("LittleTimidEncounterPlayground: failed to begin encounter run.")
		return
	_touch_controls.set_tether_active(_tether.get_state() == TetherSessionController.State.ACTIVE)


func _on_tether_session_state_changed(state: int, _session_id: StringName) -> void:
	_touch_controls.set_tether_active(state == TetherSessionController.State.ACTIVE)
