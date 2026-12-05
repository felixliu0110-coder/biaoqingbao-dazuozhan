extends RefCounted
class_name InputIntent
## 平台无关的输入消息。
## 本类只承载语义输入，不读取设备事件，也不修改任何游戏对象。

enum Action {
	MOVE,
	LOOK,
	JUMP,
	INTERACT,
	EXPRESSION,
	TETHER,
	CANCEL_ALL
}

enum Phase {
	BEGIN,
	UPDATE,
	END,
	CANCEL
}

enum Source {
	TOUCH,
	MOUSE,
	KEYBOARD,
	GAMEPAD,
	SYSTEM
}

enum CancelReason {
	NONE,
	FOCUS_LOST,
	APP_PAUSED,
	VIEWPORT_RESIZED,
	TOUCH_CANCELLED,
	SCENE_CHANGED,
	UI_MODAL_OPENED,
	INPUT_DISABLED,
	OWNER_REMOVED
}

const INVALID_POINTER_ID: int = -1

var action: int = Action.MOVE
var phase: int = Phase.UPDATE
var vector2: Vector2 = Vector2.ZERO
var sequence: int = 0
var source: int = Source.SYSTEM
var device_id: int = 0
var pointer_id: int = INVALID_POINTER_ID
var timestamp_usec: int = 0
var cancel_reason: int = CancelReason.NONE


func _init(
	p_action: int = Action.MOVE,
	p_phase: int = Phase.UPDATE,
	p_vector2: Vector2 = Vector2.ZERO,
	p_sequence: int = 0,
	p_source: int = Source.SYSTEM,
	p_device_id: int = 0,
	p_pointer_id: int = INVALID_POINTER_ID,
	p_timestamp_usec: int = 0,
	p_cancel_reason: int = CancelReason.NONE
) -> void:
	action = p_action
	phase = p_phase
	vector2 = p_vector2
	sequence = p_sequence
	source = p_source
	device_id = p_device_id
	pointer_id = p_pointer_id
	timestamp_usec = p_timestamp_usec
	cancel_reason = p_cancel_reason


func is_valid() -> bool:
	if action < Action.MOVE or action > Action.CANCEL_ALL:
		return false

	if phase < Phase.BEGIN or phase > Phase.CANCEL:
		return false

	if source < Source.TOUCH or source > Source.SYSTEM:
		return false

	if source == Source.TOUCH and pointer_id < 0:
		return false
	if source != Source.TOUCH and pointer_id != INVALID_POINTER_ID:
		return false

	if sequence <= 0:
		return false

	if action != Action.MOVE and action != Action.LOOK:
		if not vector2.is_zero_approx():
			return false
	elif (phase == Phase.END or phase == Phase.CANCEL) and not vector2.is_zero_approx():
		return false

	if cancel_reason < CancelReason.NONE or cancel_reason > CancelReason.OWNER_REMOVED:
		return false

	if phase == Phase.CANCEL and cancel_reason == CancelReason.NONE:
		return false

	if action == Action.CANCEL_ALL:
		if phase != Phase.CANCEL or source != Source.SYSTEM:
			return false

	return true


func is_discrete_action() -> bool:
	return (
		action == Action.JUMP
		or action == Action.INTERACT
		or action == Action.EXPRESSION
		or action == Action.TETHER
	)


func is_terminal_phase() -> bool:
	return phase == Phase.END or phase == Phase.CANCEL


func duplicate_intent() -> InputIntent:
	return InputIntent.new(
		action,
		phase,
		vector2,
		sequence,
		source,
		device_id,
		pointer_id,
		timestamp_usec,
		cancel_reason
	)
