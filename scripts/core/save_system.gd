class_name SaveSystem
extends RefCounted
## Reads and writes one JSON object. Knows nothing about the campaign rules (see StoryState).

const TEMP_SUFFIX: String = ".tmp"
const CORRUPT_SUFFIX: String = ".corrupt"


## Writes next to the target first, so an interrupted write never destroys the previous save.
static func write(path: String, data: Dictionary) -> bool:
	var temp_path: String = path + TEMP_SUFFIX
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveSystem: cannot open '%s' (%s)." % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	var stored: bool = file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not stored:
		push_warning("SaveSystem: cannot write '%s'." % temp_path)
		return false
	var err: Error = DirAccess.rename_absolute(temp_path, path)
	if err != OK:
		push_warning("SaveSystem: cannot replace '%s' (%s)." % [path, error_string(err)])
		return false
	return true


## Returns an empty dictionary when there is no usable save. An unreadable file is kept as a copy.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		return json.data as Dictionary
	push_warning("SaveSystem: '%s' is damaged, a copy is kept with the suffix '%s'." % [path, CORRUPT_SUFFIX])
	DirAccess.copy_absolute(path, path + CORRUPT_SUFFIX)
	return {}


static func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
