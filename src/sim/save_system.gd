extends RefCounted
## Speichern und Laden als JSON-Datei (lesbar, zwischen PC und iPad austauschbar).

const SAVE_DIR := "user://saves"


static func save(state, slot: String) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open("%s/%s.json" % [SAVE_DIR, slot], FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	return true


static func load_into(state, slot: String) -> bool:
	var path := "%s/%s.json" % [SAVE_DIR, slot]
	if not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	state.from_dict(d)
	return true
