extends RefCounted
# Versioned, checksummed single transaction: learning history and run checkpoint cannot diverge.
const VERSION = 2
var folder: String
var error = ""
var recovered = false
var blocked = false
var observed = ""

func signature() -> String:
	var a = FileAccess.get_sha256(path("archive.json")) if FileAccess.file_exists(path("archive.json")) else "-"
	var b = FileAccess.get_sha256(path("archive.bak")) if FileAccess.file_exists(path("archive.bak")) else "-"
	return a + ":" + b

func _init(path: String = "user://learning_v1") -> void:
	folder = path

func empty() -> Dictionary:
	return {"settings": {"schema": 1, "adaptive": true}, "profile": {"grade": 1, "subject_grades": {}}, "learning_records": {"records": {}, "progress": {}}, "run_checkpoint": {}}

func path(name: String) -> String:
	return ProjectSettings.globalize_path(folder.path_join(name))

func read(name: String) -> Dictionary:
	var p = path(name)
	if not FileAccess.file_exists(p):
		return {}
	var f = FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > 32000000:
		return {}
	var parser = JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var envelope = parser.data
	if not envelope is Dictionary or (envelope.get("version") != 1 and envelope.get("version") != VERSION) or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	if payload.sha256_text() != envelope.get("sha256"):
		return {}
	var d = Marshalls.base64_to_variant(payload, false)
	if not d is Dictionary:
		return {}
	for key in ["settings", "profile", "learning_records", "run_checkpoint"]:
		if not d.get(key) is Dictionary:
			return {}
	if not d.learning_records.get("records") is Dictionary or not d.learning_records.get("progress") is Dictionary:
		return {}
	if d.has("run_checkpoints"):
		if not d.run_checkpoints is Dictionary or not d.get("last_run_key") is String or d.run_checkpoints.size() > 18:
			return {}
	return d

func load_data() -> Dictionary:
	error = ""
	recovered = false
	blocked = false
	observed = signature()
	var main = read("archive.json")
	if not main.is_empty():
		return main
	# Do not roll back an archive written by a newer version.
	if FileAccess.file_exists(path("archive.json")):
		var parser = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path("archive.json"))) == OK and parser.data is Dictionary:
			var version = parser.data.get("version")
			if (version is int or version is float) and version > VERSION:
				blocked = true
				error = "记录来自更新的游戏版本，请用新版打开。"
				return empty()
	var backup = read("archive.bak")
	if not backup.is_empty():
		recovered = true
		error = "已找回上次的记录。"
		return backup
	if FileAccess.file_exists(path("archive.json")) or FileAccess.file_exists(path("archive.bak")):
		blocked = true
		error = "记录打不开。请先保留旧文件，或清除记录后重来。"
	return empty()

func save(d: Dictionary, clearing: bool = false) -> bool:
	if blocked and not clearing:
		return false
	error = ""
	if not observed.is_empty() and observed != signature():
		error = "记录已被另一个游戏窗口更新，请关闭后重开。"
		return false
	if DirAccess.make_dir_recursive_absolute(path("")) != OK:
		error = "保存失败，请检查存储空间。"
		return false
	var payload = Marshalls.variant_to_base64(d, false)
	var tmp = FileAccess.open(path("archive.tmp"), FileAccess.WRITE)
	if tmp == null:
		error = "保存失败，请检查存储空间。"
		return false
	tmp.store_string(JSON.stringify({"version": VERSION, "payload": payload, "sha256": payload.sha256_text()}))
	tmp.flush()
	tmp.close()
	if read("archive.tmp").is_empty():
		error = "保存检查失败，旧记录没有改动。"
		return false
	# Only rotate a valid main; leave a good backup intact when recovering a corrupt main.
	if not read("archive.json").is_empty():
		if DirAccess.rename_absolute(path("archive.json"), path("archive.bak")) != OK:
			error = "无法备份旧记录。"
			return false
	if DirAccess.rename_absolute(path("archive.tmp"), path("archive.json")) != OK:
		observed = signature()
		error = "保存失败，旧记录仍可恢复。"
		return false
	if clearing and FileAccess.file_exists(path("archive.bak")):
		if DirAccess.remove_absolute(path("archive.bak")) != OK:
			observed = signature()
			error = "旧备份未能清除，请重试。"
			return false
	blocked = false
	observed = signature()
	return true
