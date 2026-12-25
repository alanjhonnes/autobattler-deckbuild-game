extends RefCounted

static func read(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func write(path: String, data: Dictionary, rotate := true) -> bool:
	if path.is_empty():
		return true
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var json := JSON.stringify(data, "", true, true)
	file.store_string(json)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or FileAccess.get_file_as_string(temp) != json or read(temp).is_empty():
		return false
	var target := ProjectSettings.globalize_path(path)
	if rotate and FileAccess.file_exists(path) and not read(path).is_empty():
		if DirAccess.copy_absolute(target, target + ".bak") != OK:
			return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), target) == OK
