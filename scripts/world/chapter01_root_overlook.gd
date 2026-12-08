extends Node3D
class_name Chapter01RootOverlook
## Optional post-heart branch. Its platforms are real collision surfaces and
## remain absent until the root-heart answer is durably confirmed.

@export var level_flow_path: NodePath
@export var branch_path: NodePath

var _level_flow: LevelFlow
var _branch: Node3D


func _ready() -> void:
	_level_flow = get_node_or_null(level_flow_path) as LevelFlow
	_branch = get_node_or_null(branch_path) as Node3D
	if not is_instance_valid(_branch):
		push_error("Chapter01RootOverlook: branch path is missing.")
		return
	if not is_instance_valid(_level_flow):
		_sync(null)
		return
	if not _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
		_level_flow.milestone_confirmed.connect(_on_milestone_confirmed)
	if not _level_flow.progress_restored.is_connected(_on_progress_restored):
		_level_flow.progress_restored.connect(_on_progress_restored)
	call_deferred("_sync_current_progress")


func _exit_tree() -> void:
	if is_instance_valid(_level_flow):
		if _level_flow.milestone_confirmed.is_connected(_on_milestone_confirmed):
			_level_flow.milestone_confirmed.disconnect(_on_milestone_confirmed)
		if _level_flow.progress_restored.is_connected(_on_progress_restored):
			_level_flow.progress_restored.disconnect(_on_progress_restored)


func _sync_current_progress() -> void:
	if is_instance_valid(_level_flow):
		_sync(_level_flow.get_progress_snapshot())


func _on_milestone_confirmed(milestone_id: StringName, snapshot: ProgressSnapshot) -> void:
	if milestone_id in [
		LevelFlow.MILESTONE_ANSWERED_ROOT_HEART,
		LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY,
		LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED,
		LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED,
		LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED
	]:
		_sync(snapshot)


func _on_progress_restored(snapshot: ProgressSnapshot) -> void:
	_sync(snapshot)


func _sync(snapshot: ProgressSnapshot) -> void:
	if not is_instance_valid(_branch):
		return
	var ascent_unlocked := (
		is_instance_valid(snapshot)
		and snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	)
	var return_unlocked := (
		ascent_unlocked
		and snapshot.has_milestone(LevelFlow.MILESTONE_FOUND_ROOT_ECHO_SEED)
	)
	var canopy_unlocked := (
		ascent_unlocked
		and snapshot.has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_QUIET_ECHO_SEED)
		and snapshot.has_milestone(LevelFlow.MILESTONE_AXIAO_REFLECTED_ROOT_ECHO_SEED)
	)
	for platform in _branch.get_children():
		var platform_name := String(platform.name)
		var is_ascent_platform := platform_name in ["RootStep01", "RootStep02", "RootStep03", "RootLookout", "Lookout"]
		var is_return_platform := platform_name in ["RootReturnStep01", "RootReturnStep02", "RootReturnLanding"]
		var is_canopy_platform := platform_name in ["EchoCanopyStep01", "EchoCanopyLookout"]
		if not is_ascent_platform and not is_return_platform and not is_canopy_platform:
			continue
		var platform_unlocked := ascent_unlocked
		if is_return_platform:
			platform_unlocked = return_unlocked
		elif is_canopy_platform:
			platform_unlocked = canopy_unlocked
		var collision := platform.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var visual := platform.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", not platform_unlocked)
		if is_instance_valid(visual):
			visual.visible = platform_unlocked


func is_unlocked() -> bool:
	if not is_instance_valid(_level_flow):
		return false
	var snapshot := _level_flow.get_progress_snapshot()
	return (
		snapshot.has_milestone(LevelFlow.MILESTONE_ANSWERED_ROOT_HEART)
		and snapshot.has_milestone(LevelFlow.MILESTONE_INTERRUPTED_MIMIC_COPY)
	)
