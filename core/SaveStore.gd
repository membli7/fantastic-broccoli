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
	if not _integer(data.get("crew_trust",0)) or data.get("crew_trust",0)>2:
		return false
	var fleet = data.get("fleet",1)
	var ride = data.get("ride",0)
	if not _integer(fleet,1) or fleet>15 or not _integer(ride) or ride>3:
		return false
	if not (int(fleet)&(1<<int(ride))):
		return false
	var times = data.get("street_times",[0,0,0])
	for field in ["roster","territory"]:
		if not _integer(data.get(field,0)) or data.get(field,0)>7:
			return false
	var partner = data.get("partner",-1)
	if not _integer(partner,-1) or partner>2:
		return false
	if partner>=0 and not (int(data.get("roster",0)) & (1<<int(partner))):
		return false
	if data.has("turf") and not _valid_turf(data.turf,int(data.get("territory",0)),int(data.get("roster",0))):
		return false
	if not times is Array or times.size()!=3:
		return false
	for ms in times:
		if not _integer(ms):
			return false
	var getaway = data.get("getaway",0)
	if not _integer(getaway) or getaway>3 or not (int(fleet)&(1<<int(getaway))):
		return false
	if data.has("crew_ops") and not _valid_ops(data):
		return false
	if data.has("builds") and not preload("res://vehicles/Workshop.gd").valid(data.builds):
		return false
	if data.has("kits") or data.has("kit_rights"):
		for key in ["kits","kit_rights"]:
			if not data.get(key) is Array or data[key].size()!=4:
				return false
		for i in 4:
			var kit = data.kits[i]
			var rights = data.kit_rights[i]
			if not _integer(kit) or kit>3 or not _integer(rights) or rights>15:
				return false
			if kit and not (int(rights) & (1<<int(kit))):
				return false
	var raids = data.get("heist_scores",[0,0])
	if not raids is Array or raids.size()!=2 or not _integer(raids[0]) or not _integer(raids[1]):
		return false
	if data.has("frontier"):
		var f = data.frontier
		if not f is Dictionary or not _integer(f.get("crown_ms",0)):
			return false
		if not _integer(f.get("held")) or f.held>15:
			return false
		if not _integer(f.get("clears")) or not _integer(f.get("dispute"),-1) or f.dispute>3:
			return false
		if not _integer(f.get("remaining")) or f.remaining>2 or (f.dispute<0)!=(f.remaining==0):
			return false
		if f.dispute>=0 and not (int(f.held) & (1<<int(f.dispute))):
			return false
		if not f.get("scores") is Array or f.scores.size()!=4:
			return false
		for score in f.scores:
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


func _valid_ops(data: Dictionary) -> bool:
	var ops = data.crew_ops
	if not ops is Dictionary:
		return false
	for field in ["level","loan","route","left","results","reports"]:
		if not ops.get(field) is Array or ops[field].size()!=3:
			return false
	var reserved := (1<<int(data.get("ride",0))) | (1<<int(data.get("getaway",0)))
	var zones := int(data.get("territory",0))
	for i in 3:
		if not _integer(ops.level[i]) or ops.level[i]>3 or not _integer(ops.loan[i],-1) or ops.loan[i]>3:
			return false
		if not _integer(ops.route[i],-1) or ops.route[i]>2 or not _bounded(ops.left[i],48):
			return false
		if not _integer(ops.results[i]) or ops.results[i]>7 or not ops.reports[i] is String or ops.reports[i].length()>64:
			return false
		if not (int(data.get("roster",0)) & (1<<i)) and (ops.level[i]>0 or ops.loan[i]>=0 or ops.route[i]>=0):
			return false
		if ops.loan[i]>=0:
			var car := 1<<int(ops.loan[i])
			if reserved & car or not (int(data.get("fleet",1)) & car):
				return false
			reserved |= car
		if ops.route[i]>=0:
			var zone := 1<<int(ops.route[i])
			if zones & zone or data.get("partner",-1)==i or data.get("turf",{}).get("sent",-1)==i:
				return false
			zones |= zone
	return true

func _bounded(value: Variant, ceiling: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=0 and value<=ceiling

func _valid_turf(turf: Variant, territory: int, roster: int) -> bool:
	if not turf is Dictionary or not _integer(turf.get("zone"),-1) or not _integer(turf.get("sent"),-1):
		return false
	if turf.zone>2 or turf.sent>2 or not _bounded(turf.get("next"),190):
		return false
	if turf.zone>=0 and not (territory & (1<<int(turf.zone))):
		return false
	if turf.sent>=0 and (turf.zone<0 or not (roster & (1<<int(turf.sent)))):
		return false
	if not _bounded(turf.get("remaining"),24 if turf.sent>=0 else 90):
		return false
	for field in ["clocks","rolls"]:
		if not turf.get(field) is Array or turf[field].size()!=3:
			return false
	for i in 3:
		if not _bounded(turf.clocks[i],60) or not _integer(turf.rolls[i]) or turf.rolls[i]>99:
			return false
	return true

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
