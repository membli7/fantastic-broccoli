extends RefCounted

const VERSION := 1
const JOB := "before_kickoff"
const CAR := "junction_hatchback"
var path: String
var locked := false
var recovered := false


func _init(slot: String) -> void:
	path = slot


func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		return {}
	return json.data


func _integer(value: Variant, minimum: int = 0) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= minimum and value == floor(value)


func _valid(data: Dictionary) -> bool:
	if data.get("schema") != VERSION or data.get("district") != "junction_estate":
		return false
	if data.get("job") != JOB or not _integer(data.get("step")) or data.step > 5:
		return false
	if not _integer(data.get("ksh")) or not _integer(data.get("reputation")):
		return false
	if not _integer(data.get("passing_best",0)) or data.get("passing_best",0) > 5 or not _integer(data.get("relay_ms",0)):
		return false
	if not data.get("event","") in ["","passing","relay"]:
		return false
	if not data.get("claimed") is Array or not data.get("completed") is Array:
		return false
	if data.claimed.has(JOB) != data.completed.has(JOB) or (data.step == 5 and not data.claimed.has(JOB)):
		return false
	if not data.get("items") is Array or data.items.has("match_ball") != (data.step >= 2 and data.step < 5):
		return false
	return data.get("mode") in ["foot","driving"] and _integer(data.get("best_ms")) and _integer(data.get("elapsed_ms"))


func load_slot() -> Dictionary:
	recovered = false
	for suffix in ["", ".bak"]:
		var data := _read(path + suffix)
		if data.has("schema") and _integer(data.schema) and data.schema > VERSION:
			locked = true
			return {}
		if _valid(data):
			recovered = suffix != ""
			return data
	# Preserve an unreadable save when no valid fallback exists.
	locked = FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
	return {}


func save(data: Dictionary) -> bool:
	if locked or not _valid(data):
		return false
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "", true, true))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or not _valid(_read(tmp)):
		return false
	var old := _read(path)
	if _integer(old.get("schema")) and old.schema > VERSION:
		locked = true
		return false
	if _valid(old) and DirAccess.rename_absolute(path, path + ".bak") != OK:
		return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		return false
	return true
