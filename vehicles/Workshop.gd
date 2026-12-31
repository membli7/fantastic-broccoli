extends RefCounted

const COLORS := ["","ff334f","39db9d","1c79ff","f3f2de","222735","dc45ed","ffa723","aec7d8"]
const LIGHTS := ["","00ffda","ee1785","418aff","ff8b20"]
const LABELS := ["Paint","Rims","Body kit","Engine","Underglow"]
const OPTIONS := [
	["Factory","Chilli","Jade","Cobalt","Pearl","Graphite","Orchid","Mango","Ice"],
	["Factory","Bronze six","Black mesh","White rally"],
	["Factory","Street","Widebody"],
	["Stock","Stage 1","Stage 2","Stage 3"],
	["Off","Mint","Pink","Blue","Amber"]
]
const COST := [0,350,850,1600]
const POWER := [1.0,1.08,1.17,1.28]
const EXTRA_SPEED := [0.0,3.0,6.0,9.0]
const BASE := [0,0,0,0,0,0]
const KITS := ["Stock","Fast refill","Run-flat","Reinforced"]
const DETAILS := ["No auxiliary kit","Nitro recharges in 9 s","Tyre recovery in 3 s","30% less impact wear"]
const PRICES := [0,550,700,850]
# Steering response multiplier, high-speed lock multiplier, pedal rise per
# second and target slip in radians during the existing handbrake assist.
const HANDLING := [
	{"name":"Street","tip":"Balanced response","response":1.0,"lock":1.0,"pedal":9.0,"slip":0.38},
	{"name":"Touring","tip":"Softer throttle and steering at speed","response":0.68,"lock":0.76,"pedal":5.0,"slip":0.26},
	{"name":"Sport","tip":"Quick turn-in and sharper throttle","response":1.45,"lock":1.10,"pedal":15.0,"slip":0.38},
	{"name":"Drift","tip":"Wider slides with the handbrake","response":1.15,"lock":1.0,"pedal":9.0,"slip":0.54}
]
const LIVERIES := ["Plain","Apex","Chequer","Sunset","Voltage"]
var liveries := [0,0,0,0]
var preview_livery := 0
var handling := [0,0,0,0]
var preview_handling := 0
var kits := [0,0,0,0]
var unlocked := [0,0,0,0]
var preview_kit := 0
var builds := []
var target := 0
var draft := []
var message := ""
var getaway := 0

func _init() -> void:
	for i in 4:
		builds.append(BASE.duplicate())

static func valid(data: Variant) -> bool:
	if not data is Array or data.size()!=4:
		return false
	for build in data:
		if not build is Array or build.size()!=BASE.size():
			return false
		for i in build.size():
			var n = build[i]
			var limit: int = COST.size() if i==5 else OPTIONS[i].size()
			if not (n is int or n is float) or not is_finite(n) or n!=floor(n) or n<0 or n>=limit:
				return false
		if build[3]>build[5]:
			return false
	return true

func load_record(data: Dictionary) -> void:
	getaway = int(data.get("getaway",0))
	# Optional per-car field. Keep legacy builds and ignore invalid entries.
	_load_choices(data.get("liveries"),liveries,LIVERIES.size())
	_load_choices(data.get("handling"),handling,HANDLING.size())
	_load_parts(data)

func _load_choices(saved: Variant,choices: Array,count: int) -> void:
	choices.fill(0)
	if saved is Array and saved.size()==choices.size():
		for i in saved.size():
			var n = saved[i]
			if (n is int or n is float) and n>=0 and n<count and n==floor(n):
				choices[i] = int(n)

func _load_parts(data: Dictionary) -> void:
	for i in 4:
		kits[i] = int(data.get("kits",[0,0,0,0])[i])
		unlocked[i] = int(data.get("kit_rights",[0,0,0,0])[i])
	if data.has("builds"):
		for i in 4:
			for j in BASE.size():
				builds[i][j] = int(data.builds[i][j])

func begin(id: int) -> void:
	target = id
	preview_livery = liveries[id]
	preview_kit = kits[id]
	preview_handling = handling[id]
	draft = builds[id].duplicate()
	message = ""

func adjust(i: int, step := 1) -> void:
	match i:
		5: preview_kit = posmod(preview_kit+step,KITS.size())
		6: preview_handling = posmod(preview_handling+step,HANDLING.size())
		7: preview_livery = posmod(preview_livery+step,LIVERIES.size())
		_: draft[i] = posmod(draft[i]+step,OPTIONS[i].size())
	message = ""

func kit_cost(id: int) -> int:
	return 0 if unlocked[id] & (1<<preview_kit) else PRICES[preview_kit]

func price() -> int:
	return maxi(0,COST[draft[3]]-COST[draft[5]])

func install(job) -> void:
	var id := target
	if not (job.jobs.ops.fleet(job.jobs.auction.owned) & (1<<id)):
		message = "Car unavailable. No charge."
		return
	var due := price()+kit_cost(id)
	if due>job.ksh:
		message = "Need KSh %d more" % (due-job.ksh)
		return
	var old_livery: int = liveries[id]
	liveries[id] = preview_livery
	var old_kit: int = kits[id]
	var old_handling: int = handling[id]
	handling[id] = preview_handling
	var rights: int = unlocked[id]
	kits[id] = preview_kit
	unlocked[id] |= 1<<preview_kit
	var previous: Array = builds[id]
	builds[id] = draft.duplicate()
	builds[id][5] = maxi(draft[3],draft[5])
	job.ksh -= due
	if not job.checkpoint():
		liveries[id] = old_livery
		kits[id] = old_kit
		handling[id] = old_handling
		unlocked[id] = rights
		builds[id] = previous
		job.ksh += due
		message = "Save failed. No charge."
		return
	if job.car.model==id:
		job.car.apply_build()
	begin(id)
	message = "Saved   /   %s   /   %s" % [job.car.MODELS[id],HANDLING[preview_handling].name]

func next_getaway(job, owned: int) -> void:
	var old := getaway
	for step in range(1,5):
		var id := (old+step)%4
		if owned & (1<<id):
			getaway = id
			break
	if old!=getaway and not job.checkpoint():
		getaway = old
		job.transfer.notice.emit("Could not save getaway car")
