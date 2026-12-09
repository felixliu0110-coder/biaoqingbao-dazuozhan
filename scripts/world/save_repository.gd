extends Node
class_name SaveRepository
## 版本化 JSON 存档：写入并校验临时档，再轮换上一份有效档为 .bak。

signal save_succeeded(revision: int)
signal save_failed(reason: StringName)
signal load_failed(reason: StringName)
signal backup_recovered

@export var save_file_path: String = "user://progress_v1.json"


func save_snapshot(snapshot: ProgressSnapshot) -> bool:
	if not is_instance_valid(snapshot) or not snapshot.is_valid():
		save_failed.emit(&"invalid_snapshot")
		return false

	# A stale scene/runtime instance must never overwrite newer confirmed progress.
	# Equal revisions are accepted only for an identical idempotent retry.
	var current := _read_snapshot(save_file_path)
	var primary_is_valid := is_instance_valid(current)
	if not primary_is_valid:
		current = _read_snapshot(save_file_path + ".bak")
	if is_instance_valid(current):
		if snapshot.revision < current.revision:
			save_failed.emit(&"stale_snapshot")
			return false
		if snapshot.revision == current.revision:
			if snapshot.to_dictionary() != current.to_dictionary():
				save_failed.emit(&"revision_conflict")
				return false
			# If the primary is valid, this is already durable and needs no write.
			# If only the backup is valid, continue below to repair the primary.
			if primary_is_valid:
				save_succeeded.emit(snapshot.revision)
				return true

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

	var verified := _read_snapshot(temporary_path)
	if not is_instance_valid(verified) or verified.revision != snapshot.revision:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		save_failed.emit(&"temporary_verify_failed")
		return false

	var final_absolute := ProjectSettings.globalize_path(save_file_path)
	var temporary_absolute := ProjectSettings.globalize_path(temporary_path)
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	var corrupt_path := save_file_path + ".corrupt"
	var corrupt_absolute := ProjectSettings.globalize_path(corrupt_path)
	var moved_existing := false
	var moved_corrupt := false

	if FileAccess.file_exists(save_file_path):
		var existing_primary := _read_snapshot(save_file_path)
		if is_instance_valid(existing_primary):
			# 只有确认主档有效时，才允许它覆盖上一份备份。
			if FileAccess.file_exists(backup_path):
				var remove_error := DirAccess.remove_absolute(backup_absolute)
				if remove_error != OK:
					DirAccess.remove_absolute(temporary_absolute)
					save_failed.emit(&"old_backup_remove_failed")
					return false
			var backup_error := DirAccess.rename_absolute(final_absolute, backup_absolute)
			if backup_error != OK:
				DirAccess.remove_absolute(temporary_absolute)
				save_failed.emit(&"backup_rename_failed")
				return false
			moved_existing = true
		else:
			# 损坏主档移到 .corrupt；绝不覆盖可能仍有效的 .bak。
			if FileAccess.file_exists(corrupt_path):
				DirAccess.remove_absolute(corrupt_absolute)
			var corrupt_error := DirAccess.rename_absolute(final_absolute, corrupt_absolute)
			if corrupt_error != OK:
				DirAccess.remove_absolute(temporary_absolute)
				save_failed.emit(&"corrupt_primary_archive_failed")
				return false
			moved_corrupt = true

	var replace_error := DirAccess.rename_absolute(temporary_absolute, final_absolute)
	if replace_error != OK:
		if moved_existing:
			DirAccess.rename_absolute(backup_absolute, final_absolute)
		elif moved_corrupt:
			DirAccess.rename_absolute(corrupt_absolute, final_absolute)
		DirAccess.remove_absolute(temporary_absolute)
		save_failed.emit(&"atomic_replace_failed")
		return false

	# 成功后保留 .bak，作为下一次写入前的最后有效版本。
	save_succeeded.emit(snapshot.revision)
	return true


func load_snapshot() -> ProgressSnapshot:
	var primary := _read_snapshot(save_file_path)
	if is_instance_valid(primary):
		return primary

	var backup_path := save_file_path + ".bak"
	var backup := _read_snapshot(backup_path)
	if is_instance_valid(backup):
		backup_recovered.emit()
		return backup

	if FileAccess.file_exists(save_file_path) or FileAccess.file_exists(backup_path):
		load_failed.emit(&"primary_and_backup_invalid")
	return null


func delete_snapshot() -> bool:
	var paths := [
		save_file_path,
		save_file_path + ".tmp",
		save_file_path + ".bak",
		save_file_path + ".corrupt",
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

	var parser := JSON.new()
	var parse_error := parser.parse(text)
	if parse_error != OK:
		return null
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		return null
	return ProgressSnapshot.from_dictionary(parsed)
