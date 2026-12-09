extends Node3D

@onready var _router: InputRouter = $InputSystem/InputRouter
@onready var _player: InputLabPlayer = $Player
@onready var _debug_label: Label = $HUD/DebugLabel


func _ready() -> void:
	_router.move_intent_changed.connect(_player.set_move_intent)
	_router.look_delta_ready.connect(_player.add_look_delta)
	_router.jump_phase_received.connect(_player.handle_jump_phase)
	_router.expression_phase_received.connect(_player.handle_expression_phase)
	_router.interact_requested.connect(_on_interact_requested)
	_router.cancel_all_requested.connect(_player.cancel_input)
	_player.expression_feedback.connect(_on_expression_feedback)
	_debug_label.text = "输入测试：左侧移动 · 右侧观察 · 跳跃 · 欢笑"


func _on_expression_feedback(message: String) -> void:
	_debug_label.text = "表达输入：" + message


func _on_interact_requested(_intent: InputIntent) -> void:
	_debug_label.text = "收到交互请求（当前测试场景没有交互目标）"
