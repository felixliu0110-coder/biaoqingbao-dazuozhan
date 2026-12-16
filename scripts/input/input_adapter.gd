extends Node
class_name InputAdapter
## 将设备输入转换为平台无关的 InputIntent。
## 本节点只负责设备事件、触点捕获、区域归属和输入生命周期；
## 不得直接修改玩家、相机、NPC、种子或任何世界状态。

signal intent_emitted(intent: InputIntent)
signal input_diagnostic(code: StringName, details: Dictionary)
signal move_pointer_visual_changed(phase: int, center: Vector2, direction: Vector2, pointer_id: int)
signal expression_selection_requested(expression_id: StringName)

const MOUSE_POINTER_ID: int = InputIntent.INVALID_POINTER_ID
const CAPTURE_ONLY_ACTION: int = -1
@export_range(0.0, 0.5, 0.01) var move_deadzone: float = 0.12
@export var consume_captured_events: bool = true
@export var cancel_on_viewport_resize: bool = true

var _regions: Array[Dictionary] = []
var _pointers: Dictionary = {}
var _action_owners: Dictionary = {}
var _next_region_id: int = 1
var _next_sequence: int = 1
var _input_enabled: bool = true
var _viewport_size: Vector2 = Vector2.ZERO
var _viewport: Viewport
var _has_completed_ready: bool = false


## GUI 层转交的装备选择请求；只 emit 选择信号，不校验 ID、不携带身份、不构造 InputIntent。
func request_expression_selection(expression_id: StringName) -> void:
	expression_selection_requested.emit(expression_id)


func _ready() -> void:
	_has_completed_ready = true
	_connect_viewport_size_changed()


func _enter_tree() -> void:
	if _has_completed_ready:
		call_deferred("_connect_viewport_after_enter_tree")


func _exit_tree() -> void:
	cancel_all(InputIntent.CancelReason.INPUT_DISABLED)
	if is_instance_valid(_viewport):
		if _viewport.size_changed.is_connected(_on_viewport_size_changed):
			_viewport.size_changed.disconnect(_on_viewport_size_changed)


func _connect_viewport_after_enter_tree() -> void:
	if is_inside_tree():
		_connect_viewport_size_changed()


func _connect_viewport_size_changed() -> void:
	_viewport = get_viewport()
	if not is_instance_valid(_viewport):
		return
	_viewport_size = _viewport.get_visible_rect().size
	if not _viewport.size_changed.is_connected(_on_viewport_size_changed):
		_viewport.size_changed.connect(_on_viewport_size_changed)


## 注册一个触控命中区域。
## priority 越高越先命中；相同优先级按注册顺序命中。
## capture_only=true 用于暂停层/模态 UI：阻断玩法路由，但保留事件给 GUI 控件处理。
## MOVE 区域应传入摇杆 Control；LOOK 区域可使用覆盖右侧观察区域的 Control。
func register_region(
	action: int,
	control: Control,
	priority: int = 0,
	capture_only: bool = false,
	dynamic_origin: bool = false,
	dynamic_radius: float = 0.0,
	begin_guard: Callable = Callable()
) -> int:
	if not is_instance_valid(control):
		push_warning("InputAdapter.register_region: control is invalid.")
		return 0

	if not capture_only and not _is_supported_action(action):
		push_warning("InputAdapter.register_region: unsupported action.")
		return 0

	var region_id := _next_region_id
	_next_region_id += 1

	for existing_region in _regions:
		var existing_ref: WeakRef = existing_region.get("control_ref")
		if is_instance_valid(existing_ref.get_ref()) and existing_ref.get_ref() == control:
			push_warning("InputAdapter.register_region: control is already registered.")
			return 0

	var exit_callable := Callable(self, "_on_region_control_exiting").bind(region_id)
	_regions.append({
		"id": region_id,
		"action": CAPTURE_ONLY_ACTION if capture_only else action,
		"control_ref": weakref(control),
		"priority": priority,
		"order": region_id,
		"capture_only": capture_only,
		"dynamic_origin": dynamic_origin,
		"dynamic_radius": maxf(dynamic_radius, 0.0),
		"begin_guard": begin_guard,
		"exit_callable": exit_callable,
	})
	control.tree_exiting.connect(exit_callable, CONNECT_ONE_SHOT)

	return region_id


func unregister_region(region_id: int) -> void:
	if region_id <= 0:
		return

	for pointer_key in _pointers.keys():
		var record: Dictionary = _pointers[pointer_key]
		if int(record.get("region_id", 0)) == region_id:
			_finish_pointer(
				pointer_key,
				InputIntent.Phase.CANCEL,
				InputIntent.CancelReason.OWNER_REMOVED
			)

	for index in range(_regions.size() - 1, -1, -1):
		if int(_regions[index].get("id", 0)) != region_id:
			continue
		var entry: Dictionary = _regions[index]
		var control_ref: WeakRef = entry.get("control_ref")
		var control: Control = null
		if is_instance_valid(control_ref):
			control = control_ref.get_ref() as Control
		var exit_callable: Callable = entry.get("exit_callable", Callable())
		if is_instance_valid(control) and control.tree_exiting.is_connected(exit_callable):
			control.tree_exiting.disconnect(exit_callable)
		_regions.remove_at(index)
		return


func update_region_dynamic_radius(control: Control, radius: float) -> void:
	if not is_instance_valid(control):
		return
	var resolved_radius := maxf(radius, 0.0)
	for index in range(_regions.size()):
		var control_ref: WeakRef = _regions[index].get("control_ref")
		if control_ref != null and control_ref.get_ref() == control:
			_regions[index]["dynamic_radius"] = resolved_radius
	for pointer_key in _pointers.keys():
		var record: Dictionary = _pointers[pointer_key]
		var control_ref: WeakRef = record.get("control_ref")
		if control_ref != null and control_ref.get_ref() == control:
			record["dynamic_radius"] = resolved_radius
			_pointers[pointer_key] = record


func set_input_enabled(enabled: bool) -> void:
	if _input_enabled == enabled:
		return

	_input_enabled = enabled
	if not enabled:
		cancel_all(InputIntent.CancelReason.INPUT_DISABLED)


## 暂停、场景切换、模态 UI 等由上层明确调用。
## 失焦和 Viewport 尺寸变化也会在本节点内部触发。
func cancel_all(reason: int) -> void:
	if reason <= InputIntent.CancelReason.NONE or reason > InputIntent.CancelReason.OWNER_REMOVED:
		reason = InputIntent.CancelReason.INPUT_DISABLED

	var pointer_keys: Array = _pointers.keys()
	for pointer_key in pointer_keys:
		_finish_pointer(pointer_key, InputIntent.Phase.CANCEL, reason)

	_pointers.clear()
	_action_owners.clear()

	_emit_intent(
		InputIntent.Action.CANCEL_ALL,
		InputIntent.Phase.CANCEL,
		Vector2.ZERO,
		InputIntent.INVALID_POINTER_ID,
		InputIntent.Source.SYSTEM,
		0,
		reason
	)


func _input(event: InputEvent) -> void:
	if not _input_enabled:
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_all(InputIntent.CancelReason.FOCUS_LOST)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		cancel_all(InputIntent.CancelReason.APP_PAUSED)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	var pointer_key := _make_pointer_key(
		InputIntent.Source.TOUCH,
		event.device,
		event.index
	)

	var was_captured := _pointers.has(pointer_key)
	var pass_to_gui := _pointer_passes_to_gui(pointer_key)
	if event.pressed:
		_begin_pointer(
			pointer_key,
			event.index,
			InputIntent.Source.TOUCH,
			event.device,
			event.position
		)
		was_captured = _pointers.has(pointer_key)
		pass_to_gui = _pointer_passes_to_gui(pointer_key)
	else:
		var terminal_phase := (
			InputIntent.Phase.CANCEL
			if event.canceled
			else InputIntent.Phase.END
		)
		var cancel_reason := (
			InputIntent.CancelReason.TOUCH_CANCELLED
			if event.canceled
			else InputIntent.CancelReason.NONE
		)
		_finish_pointer(pointer_key, terminal_phase, cancel_reason)

	if was_captured and not pass_to_gui and consume_captured_events:
		get_viewport().set_input_as_handled()


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	var pointer_key := _make_pointer_key(
		InputIntent.Source.TOUCH,
		event.device,
		event.index
	)

	if not _pointers.has(pointer_key):
		_diagnostic(&"unknown_touch_drag", {
			"device_id": event.device,
			"pointer_id": event.index,
		})
		return

	var record: Dictionary = _pointers[pointer_key]
	var action := int(record.get("action", CAPTURE_ONLY_ACTION))
	record["last_position"] = event.position
	_pointers[pointer_key] = record

	if action == CAPTURE_ONLY_ACTION:
		if not bool(record.get("pass_to_gui", false)):
			get_viewport().set_input_as_handled()
		return

	if action == InputIntent.Action.MOVE:
		var move_vector := _calculate_move_vector(record, event.position)
		_emit_from_record(record, InputIntent.Phase.UPDATE, move_vector)
		if bool(record.get("dynamic_origin", false)):
			move_pointer_visual_changed.emit(InputIntent.Phase.UPDATE, (record.get("start_position", Vector2.ZERO) as Vector2), move_vector, int(record.get("pointer_id", InputIntent.INVALID_POINTER_ID)))
	elif action == InputIntent.Action.LOOK:
		var look_delta := _normalize_screen_delta(event.screen_relative)
		_emit_from_record(record, InputIntent.Phase.UPDATE, look_delta)

	if consume_captured_events:
		get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	var pointer_key := _make_pointer_key(
		InputIntent.Source.MOUSE,
		event.device,
		MOUSE_POINTER_ID
	)

	var was_captured := _pointers.has(pointer_key)
	var pass_to_gui := _pointer_passes_to_gui(pointer_key)
	if event.pressed:
		_begin_pointer(
			pointer_key,
			MOUSE_POINTER_ID,
			InputIntent.Source.MOUSE,
			event.device,
			event.position
		)
		was_captured = _pointers.has(pointer_key)
		pass_to_gui = _pointer_passes_to_gui(pointer_key)
	else:
		_finish_pointer(pointer_key, InputIntent.Phase.END)

	if was_captured and not pass_to_gui and consume_captured_events:
		get_viewport().set_input_as_handled()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	var pointer_key := _make_pointer_key(
		InputIntent.Source.MOUSE,
		event.device,
		MOUSE_POINTER_ID
	)

	if not _pointers.has(pointer_key):
		return

	var record: Dictionary = _pointers[pointer_key]
	var action := int(record.get("action", CAPTURE_ONLY_ACTION))
	record["last_position"] = event.position
	_pointers[pointer_key] = record

	if action == CAPTURE_ONLY_ACTION:
		if not bool(record.get("pass_to_gui", false)):
			get_viewport().set_input_as_handled()
		return

	if action == InputIntent.Action.MOVE:
		var move_vector := _calculate_move_vector(record, event.position)
		_emit_from_record(record, InputIntent.Phase.UPDATE, move_vector)
	elif action == InputIntent.Action.LOOK:
		var look_delta := _normalize_screen_delta(event.screen_relative)
		_emit_from_record(record, InputIntent.Phase.UPDATE, look_delta)

	if consume_captured_events:
		get_viewport().set_input_as_handled()


func _begin_pointer(
	pointer_key: String,
	pointer_id: int,
	source: int,
	device_id: int,
	position: Vector2
) -> void:
	if _pointers.has(pointer_key):
		_diagnostic(&"duplicate_pointer_begin", {"pointer_key": pointer_key})
		_finish_pointer(
			pointer_key,
			InputIntent.Phase.CANCEL,
			InputIntent.CancelReason.TOUCH_CANCELLED
		)

	var region := _find_region(position)
	if region.is_empty():
		return

	var action := int(region.get("action", CAPTURE_ONLY_ACTION))
	var region_id := int(region.get("id", 0))
	var capture_only := bool(region.get("capture_only", false))
	var control: Control = _get_region_control(region)

	if not is_instance_valid(control):
		_diagnostic(&"region_control_invalid", {"region_id": region_id})
		return

	if not capture_only and _action_owners.has(action):
		_diagnostic(&"action_owner_busy", {
			"action": action,
			"pointer_key": pointer_key,
			"current_owner": _action_owners[action],
		})
		_store_pointer(
			pointer_key,
			pointer_id,
			source,
			device_id,
			position,
			CAPTURE_ONLY_ACTION,
			region_id,
			control,
			false,
			false,
			0.0
		)
		return

	# Validate a semantic action before pointer ownership or BEGIN emission.
	# Rejected presses remain capture-only until their matching terminal event.
	var begin_guard: Callable = region.get("begin_guard", Callable())
	if not capture_only and begin_guard.is_valid() and not bool(begin_guard.call()):
		_store_pointer(
			pointer_key, pointer_id, source, device_id, position,
			CAPTURE_ONLY_ACTION, region_id, control, false, false, 0.0
		)
		return

	var dynamic_origin := bool(region.get("dynamic_origin", false))
	var dynamic_radius := float(region.get("dynamic_radius", 0.0))
	_store_pointer(
		pointer_key,
		pointer_id,
		source,
		device_id,
		position,
		action,
		region_id,
		control,
		capture_only,
		dynamic_origin,
		dynamic_radius
	)

	if capture_only:
		return

	_action_owners[action] = pointer_key

	if action == InputIntent.Action.MOVE:
		var move_vector := _calculate_move_vector(_pointers[pointer_key], position)
		_emit_from_record(_pointers[pointer_key], InputIntent.Phase.BEGIN, move_vector)
		if dynamic_origin:
			move_pointer_visual_changed.emit(InputIntent.Phase.BEGIN, (_pointers[pointer_key].get("start_position", Vector2.ZERO) as Vector2), move_vector, pointer_id)
	elif action == InputIntent.Action.LOOK:
		_emit_from_record(
			_pointers[pointer_key],
			InputIntent.Phase.BEGIN,
			Vector2.ZERO
		)
	else:
		_emit_from_record(
			_pointers[pointer_key],
			InputIntent.Phase.BEGIN,
			Vector2.ZERO
		)


func _store_pointer(
	pointer_key: String,
	pointer_id: int,
	source: int,
	device_id: int,
	position: Vector2,
	action: int,
	region_id: int,
	control: Control,
	pass_to_gui: bool = false,
	dynamic_origin: bool = false,
	dynamic_radius: float = 0.0
) -> void:
	_pointers[pointer_key] = {
		"pointer_id": pointer_id,
		"source": source,
		"device_id": device_id,
		"action": action,
		"region_id": region_id,
		"control_ref": weakref(control),
		"pass_to_gui": pass_to_gui,
		"dynamic_origin": dynamic_origin,
		"dynamic_radius": dynamic_radius,
		"start_position": position,
		"last_position": position,
		"sequence": _next_sequence,
	}
	_next_sequence += 1


func _finish_pointer(
	pointer_key: String,
	phase: int,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> void:
	if not _pointers.has(pointer_key):
		_diagnostic(&"unknown_pointer_terminal", {"pointer_key": pointer_key})
		return

	var record: Dictionary = _pointers[pointer_key]
	var action := int(record.get("action", CAPTURE_ONLY_ACTION))

	if action != CAPTURE_ONLY_ACTION:
		var vector := Vector2.ZERO
		if action != InputIntent.Action.INTERACT:
			_emit_from_record(record, phase, vector, cancel_reason)
		if action == InputIntent.Action.MOVE and bool(record.get("dynamic_origin", false)):
			move_pointer_visual_changed.emit(phase, (record.get("start_position", Vector2.ZERO) as Vector2), Vector2.ZERO, int(record.get("pointer_id", InputIntent.INVALID_POINTER_ID)))

		if _action_owners.get(action, "") == pointer_key:
			_action_owners.erase(action)

	_pointers.erase(pointer_key)


func _emit_from_record(
	record: Dictionary,
	phase: int,
	vector: Vector2,
	cancel_reason: int = InputIntent.CancelReason.NONE
) -> void:
	var action := int(record.get("action", CAPTURE_ONLY_ACTION))
	if action == CAPTURE_ONLY_ACTION:
		return

	_emit_intent(
		action,
		phase,
		vector,
		int(record.get("pointer_id", InputIntent.INVALID_POINTER_ID)),
		int(record.get("source", InputIntent.Source.SYSTEM)),
		int(record.get("device_id", 0)),
		cancel_reason
	)


func _emit_intent(
	action: int,
	phase: int,
	vector: Vector2,
	pointer_id: int,
	source: int,
	device_id: int,
	cancel_reason: int
) -> void:
	var intent := InputIntent.new(
		action,
		phase,
		vector,
		_next_sequence,
		source,
		device_id,
		pointer_id,
		Time.get_ticks_usec(),
		cancel_reason
	)
	_next_sequence += 1
	intent_emitted.emit(intent)


func _find_region(position: Vector2) -> Dictionary:
	var best_region: Dictionary = {}
	var best_priority := -2147483648
	var best_order := 2147483647

	for region in _regions:
		var control := _get_region_control(region)
		if not is_instance_valid(control):
			continue
		if not control.is_visible_in_tree() or control.size.x <= 0.0 or control.size.y <= 0.0:
			continue

		var local_position := (
			control.get_global_transform_with_canvas().affine_inverse() * position
		)
		var local_rect := Rect2(Vector2.ZERO, control.size)
		if not local_rect.has_point(local_position):
			continue

		var priority := int(region.get("priority", 0))
		var order := int(region.get("order", 0))
		if priority > best_priority or (
			priority == best_priority and order < best_order
		):
			best_region = region
			best_priority = priority
			best_order = order

	return best_region


func _get_region_control(region: Dictionary) -> Control:
	var control_ref: WeakRef = region.get("control_ref")
	if control_ref == null:
		return null
	return control_ref.get_ref() as Control


func _calculate_move_vector(record: Dictionary, position: Vector2) -> Vector2:
	var control_ref: WeakRef = record.get("control_ref")
	if control_ref == null:
		return Vector2.ZERO

	var control := control_ref.get_ref() as Control
	if not is_instance_valid(control):
		return Vector2.ZERO

	var local_position := (
		control.get_global_transform_with_canvas().affine_inverse() * position
	)
	var center := control.size * 0.5
	if bool(record.get("dynamic_origin", false)):
		center = _get_record_local_start(record)
	var radius := float(record.get("dynamic_radius", 0.0)) if bool(record.get("dynamic_origin", false)) else minf(control.size.x, control.size.y) * 0.5
	if radius <= 0.0:
		return Vector2.ZERO

	var offset := local_position - center
	var normalized := Vector2(offset.x / radius, -offset.y / radius)
	if normalized.length() < move_deadzone:
		return Vector2.ZERO

	return normalized.limit_length(1.0)


func _get_record_local_start(record: Dictionary) -> Vector2:
	var control_ref: WeakRef = record.get("control_ref")
	if control_ref == null:
		return Vector2.ZERO
	var control := control_ref.get_ref() as Control
	if not is_instance_valid(control):
		return Vector2.ZERO
	var start_position: Vector2 = record.get("start_position", Vector2.ZERO)
	return control.get_global_transform_with_canvas().affine_inverse() * start_position


func _normalize_screen_delta(delta: Vector2) -> Vector2:
	var reference_size := Vector2(DisplayServer.window_get_size())
	if reference_size.x <= 0.0 or reference_size.y <= 0.0:
		# Headless validation and embedded SubViewports may not expose a native
		# window size. Touch coordinates are still expressed in viewport space.
		var viewport := get_viewport()
		if is_instance_valid(viewport):
			reference_size = viewport.get_visible_rect().size
	if reference_size.x <= 0.0 or reference_size.y <= 0.0:
		return Vector2.ZERO

	return Vector2(
		delta.x / reference_size.x,
		delta.y / reference_size.y
	)


func _pointer_passes_to_gui(pointer_key: String) -> bool:
	if not _pointers.has(pointer_key):
		return false
	return bool(_pointers[pointer_key].get("pass_to_gui", false))


func _make_pointer_key(source: int, device_id: int, pointer_id: int) -> String:
	return "%d:%d:%d" % [source, device_id, pointer_id]


func _is_supported_action(action: int) -> bool:
	return (
		action == InputIntent.Action.MOVE
		or action == InputIntent.Action.LOOK
		or action == InputIntent.Action.JUMP
		or action == InputIntent.Action.INTERACT
		or action == InputIntent.Action.EXPRESSION
		or action == InputIntent.Action.TETHER
	)


func _diagnostic(code: StringName, details: Dictionary) -> void:
	input_diagnostic.emit(code, details)


func _on_region_control_exiting(region_id: int) -> void:
	unregister_region(region_id)


func _on_viewport_size_changed() -> void:
	var new_size := get_viewport().get_visible_rect().size
	if new_size.is_equal_approx(_viewport_size):
		return

	_viewport_size = new_size
	if cancel_on_viewport_resize:
		cancel_all(InputIntent.CancelReason.VIEWPORT_RESIZED)
