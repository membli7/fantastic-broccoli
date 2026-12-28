extends RefCounted

# The closed straight only needs distance along the lane. Sample at 10 Hz
# in simulation time, then interpolate between samples for smooth playback.
const STEP := 100
const END := 40000
const Body = preload("res://vehicles/PaceCar.gd")
var samples := [0]
var target := {}
var body: MeshInstance3D
var start_z := 0.0
var distance := 0.0
var gap := ""
var comparison := ""

static func _integer(n: Variant,low: int,high: int) -> bool:
	return (n is int or n is float) and n>=low and n<=high and n==floor(n)

# Ignore an invalid optional replay without rejecting the campaign.
static func restore(value: Variant) -> Dictionary:
	if not value is Dictionary or not _integer(value.get("ms"),4000,30000):
		return {}
	if not _integer(value.get("split"),1,int(value.ms)-1):
		return {}
	var points = value.get("cm")
	if not points is Array or points.size()!=ceili(value.ms/float(STEP))+1:
		return {}
	var clean := []
	for i in points.size():
		var n = points[i]
		if not _integer(n,-100,END) or (i>0 and absf(n-clean[-1])>1000):
			return {}
		clean.append(int(n))
	if clean[0]!=0 or clean[-1]!=END:
		return {}
	var replay := {"ms":int(value.ms),"split":int(value.split),"cm":clean}
	# Old ghosts remain playable. Discard malformed optional timing data only.
	var marks = value.get("marks")
	if (marks is Array and marks.size()==5 and _integer(marks[0],0,0)
			and _integer(marks[1],1,replay.split-1)
			and _integer(marks[2],replay.split,replay.split)
			and _integer(marks[3],replay.split+1,replay.ms-1)
			and _integer(marks[4],replay.ms,replay.ms)):
		replay.marks = [0,int(marks[1]),replay.split,int(marks[3]),replay.ms]
	return replay

func setup(w,start: Vector3) -> void:
	target = w.solo_ghost
	if target.is_empty():
		return
	start_z = start.z
	body = Body.new()
	w.gates.add_child(body)
	body.position = Vector3(start.x+5.8,0.04,start_z)

func at(ms: float) -> float:
	if ms>=target.ms:
		return 400.0
	var i := floori(ms/STEP)
	var span := mini(STEP,target.ms-i*STEP)
	return lerpf(target.cm[i],target.cm[i+1],(ms-i*STEP)/span)*0.01

func advance(prior: float,now: float,previous: float,metres: float,finish: int) -> void:
	var next := samples.size()*STEP
	while next<=now*1000 and (not finish or next<finish):
		var u := inverse_lerp(prior,now,next*0.001)
		samples.append(roundi(100*lerpf(previous,metres,u)))
		next += STEP
	if finish:
		# A crossing just after a sample can round back to that millisecond.
		if (samples.size()-1)*STEP==finish:
			samples.pop_back()
		samples.append(END)
	if body:
		distance = at(now*1000)
		body.position.z = start_z-distance
		var lead := metres-distance
		gap = "Level" if absf(lead)<0.1 else "%.1f m %s" % [absf(lead),"ahead" if lead>0 else "behind"]

func record(marks: Array[int]) -> Dictionary:
	var ms := marks[4]
	var split := marks[2]
	if not target.is_empty():
		var delta: int = ms-target.ms
		var verdict := "Tied ghost" if delta==0 else "%.3f s %s" % [absf(delta)*0.001,"faster" if delta<0 else "slower"]
		comparison = "   /   %s   /   Split %+.3f s" % [verdict,(split-target.split)*0.001]
		if delta>=0:
			return {}
	return restore({"ms":ms,"split":split,"cm":samples,"marks":marks})
