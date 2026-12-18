extends RefCounted

const VERSION := 2
const NIGHT := "last_light"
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


func _valid(data: Dictionary, version := VERSION) -> bool:
	if data.get("schema") != version or data.get("district") != "junction_estate":
		return false
	if data.get("job") != JOB or not _integer(data.get("step")) or data.step > 5:
		return false
	if not _integer(data.get("ksh")) or not _integer(data.get("reputation")) or not _integer(data.get("fines_due",0)):
		return false
	if not _integer(data.get("passing_best",0)) or data.get("passing_best",0) > 5 or not _integer(data.get("relay_ms",0)):
		return false
	if not data.get("event","") in ["","passing","relay"]:
		return false
	if not data.get("claimed") is Array or not data.get("completed") is Array:
		return false
	var scores = data.get("wire_scores",[0,0,0,0])
	if not scores is Array or scores.size()!=4:
		return false
	for score in scores:
		if not _integer(score):
			return false
	var contracts = data.get("contract_scores",[])
	if data.has("contract_scores"):
		if not contracts is Array or contracts.size()!=4:
			return false
		for score in contracts:
			if not _integer(score):
				return false
	if version == 2:
		for field in ["damage","parts","night_stage","race_ms","crew"]:
			if not _integer(data.get(field)):
				return false
		if not _integer(data.get("race_rank",3),1) or data.get("race_rank",3)>3:
			return false
		if data.damage>100 or data.parts>15 or data.night_stage>4 or data.crew>2:
			return false
		if data.claimed.has(NIGHT) != data.completed.has(NIGHT):
			return false
		if data.night_stage and (data.get("event","")!="" or data.step in [1,2,3,4]):
			return false
	if data.claimed.has(JOB) != data.completed.has(JOB) or (data.step == 5 and not data.claimed.has(JOB)):
		return false
	if not data.get("items") is Array or data.items.has("match_ball") != (data.step >= 2 and data.step < 5):
		return false
	return data.get("mode") in ["foot","driving"] and _integer(data.get("best_ms")) and _integer(data.get("elapsed_ms"))


func load_slot() -> Dictionary:
	recovered = false
	var source := path
	if path=="user://midnight-slot1.json" and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"):
		source = "user://junction-slot1.json"
	for suffix in ["", ".bak"]:
		var data := _read(source + suffix)
		if data.has("schema") and _integer(data.schema) and data.schema > VERSION:
			locked = true
			return {}
		if _valid(data,1):
			var upgraded := data.duplicate(true)
			upgraded.schema = VERSION
			upgraded.merge({"damage":0,"parts":0,"night_stage":0,"race_ms":0,"crew":0},true)
			if not _valid(upgraded):
				locked = true
				return {}
			if source==path and not FileAccess.file_exists(path+".v1") and DirAccess.copy_absolute(source+suffix,path+".v1")!=OK:
				locked = true
				return {}
			data = upgraded
		if _valid(data):
			recovered = suffix != ""
			return data
	# Preserve an unreadable save when no valid fallback exists.
	locked = FileAccess.file_exists(source) or FileAccess.file_exists(source + ".bak")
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
