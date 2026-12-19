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
var builds := []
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
	if data.has("builds"):
		for i in 4:
			for j in BASE.size():
				builds[i][j] = int(data.builds[i][j])

func begin(id: int) -> void:
	draft = builds[id].duplicate()
	message = ""

func cycle(i: int) -> void:
	draft[i] = (draft[i]+1)%OPTIONS[i].size()
	message = ""

func price() -> int:
	return maxi(0,COST[draft[3]]-COST[draft[5]])

func install(job) -> void:
	var id: int = job.car.model
	var due := price()
	if due>job.ksh:
		message = "Need KSh %d more" % (due-job.ksh)
		return
	var previous: Array = builds[id]
	builds[id] = draft.duplicate()
	builds[id][5] = maxi(draft[3],draft[5])
	job.ksh -= due
	if not job.checkpoint():
		builds[id] = previous
		job.ksh += due
		message = "Save failed. No charge."
		return
	job.car.apply_build()
	begin(id)
	message = "Build saved   /   "+job.car.MODELS[id]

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
