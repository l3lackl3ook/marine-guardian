class_name SaveFile

## One saved game in user://. Written whole to a second file first, so a crash
## in the middle of writing cannot eat the last good save.

const PATH := "user://save.json"
const VERSION := 1

## Tests point this somewhere else.
static var path := PATH


static func exists() -> bool:
	return FileAccess.file_exists(path)


static func write(data: Dictionary) -> void:
	data["version"] = VERSION
	var draft := path + ".new"
	var file := FileAccess.open(draft, FileAccess.WRITE)
	if file == null:
		push_error("Cannot save the game: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(draft), ProjectSettings.globalize_path(path))


## The saved game, or an empty dictionary when there is none this build can read.
static func read() -> Dictionary:
	if not exists():
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary and int(data.get("version", 0)) == VERSION else {}


static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
