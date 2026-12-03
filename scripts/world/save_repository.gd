extends Node
class_name SaveRepository
## 版本化 JSON 存档；先写临时文件，再通过备份/重命名替换正式档。

signal save_failed(reason: StringName)
signal load_failed(reason: StringName)
signal backup_recovered

@export var save_file_path: String = "user://progress_v1.json"


func save_snapshot(snapshot: ProgressSnapshot) -> bool:
	if (
		not is_instance_valid(snapshot)
		or snapshot.schema_version != ProgressSnapshot.CURRENT_VERSION
	):
		save_failed.emit(&"invalid_snapshot")
		return false

	var temporary_path := save_file_path + ".tmp"
	var backup_path := save_file_path + ".bak"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		save_failed.emit(&"temporary_open_failed")
		return false

	file.store_string(JSON.stringify(snapshot.to_dictionary()))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		save_failed.emit(&"temporary_write_failed")
		return false

	var final_absolute := ProjectSettings.globalize_path(save_file_path)
	var temporary_absolute := ProjectSettings.globalize_path(temporary_path)
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	var moved_existing := false

	if FileAccess.file_exists(save_file_path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_absolute)
		var backup_error := DirAccess.rename_absolute(final_absolute, backup_absolute)
		if backup_error != OK:
			DirAccess.remove_absolute(temporary_absolute)
			save_failed.emit(&"backup_rename_failed")
			return false
		moved_existing = true

	var replace_error := DirAccess.rename_absolute(temporary_absolute, final_absolute)
	if replace_error != OK:
		if moved_existing:
			DirAccess.rename_absolute(backup_absolute, final_absolute)
		DirAccess.remove_absolute(temporary_absolute)
		save_failed.emit(&"atomic_replace_failed")
		return false

	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_absolute)
	return true


func load_snapshot() -> ProgressSnapshot:
	var primary := _read_snapshot(save_file_path)
	if is_instance_valid(primary):
		return primary

	if FileAccess.file_exists(save_file_path):
		var backup_path := save_file_path + ".bak"
		var backup := _read_snapshot(backup_path)
		if is_instance_valid(backup):
			backup_recovered.emit()
			return backup
		load_failed.emit(&"primary_and_backup_invalid")

	return ProgressSnapshot.new()


func delete_snapshot() -> bool:
	var paths := [
		save_file_path,
		save_file_path + ".tmp",
		save_file_path + ".bak",
	]
	var success := true
	for path in paths:
		if not FileAccess.file_exists(path):
			continue
		var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != OK:
			success = false
	return success


func _read_snapshot(path: String) -> ProgressSnapshot:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return null
	return ProgressSnapshot.from_dictionary(parsed)
