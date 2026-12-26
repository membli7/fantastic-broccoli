extends RefCounted

# A solo precision course under the long A2 canopy.
const EAST := preload("res://world/Highway.gd").EAST
const START := 1540.0
const FIRST := START+145.0
const SPACING := 48.0
const LENGTH := 28.0
const COUNT := 6
const TARGET := 4
const MIN_SLIDE := 4.0
# Four clears with at most two misses yield at least five 50-point bonuses.
const MIN_SCORE := 4*4*4+5*50
const MAX_SCORE := COUNT*int(LENGTH)*20+25*COUNT*(COUNT+1)
const FINISH := FIRST+(COUNT-1)*SPACING+LENGTH+35.0
var zone := 0
var cleared := 0
var streak := 0
var furthest := START
var metres := 0.0
var quality := 0.0
var direction := 0
var marks := 0

func setup(w) -> void:
	w.job.story._seat(Vector3(EAST-4,0.64,-START),0)
	w.traffic.course_closed = true
	for i in COUNT:
		_strip(w.gates,FIRST+i*SPACING,1 if i%2==0 else -1)
	w._arch(Vector3(EAST,0,-FINISH),20,w.GOLD,"FINISH",0)

func _strip(parent: Node3D,north: float,side: int) -> void:
	var group := Node3D.new()
	parent.add_child(group)
	group.position = Vector3(EAST,0.065,-north)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("58ffe1") if side>0 else Color("ffc364")
	for x in [-10,10]:
		_bar(group,paint,Vector3(x,0,-LENGTH/2),Vector3(0.24,0.02,LENGTH))
		for z in [0,-LENGTH]:
			_bar(group,paint,Vector3(x,1.5,z),Vector3(0.23,3,0.23))
	for z in [0,-LENGTH]:
		_bar(group,paint,Vector3(0,0,z),Vector3(20,0.02,0.24))
	# Directional chevrons remain legible without distinguishing the colours.
	for x in [-6,0,6]:
		for z in [-6,-16]:
			for half in [-1,1]:
				_bar(group,paint,Vector3(x,0,z+half*1.25),Vector3(0.48,0.02,3.45)).rotation.y = -side*half*0.72
	preload("res://core/RigidVisual.gd").combine(group,170)
	var part: MeshInstance3D = group.get_child(0)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh.surface_get_material(0).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _bar(parent: Node3D,paint: Material,at: Vector3,dimensions: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	part.mesh = box
	part.material_override = paint
	parent.add_child(part)
	part.position = at
	return part

# Use completed strips for the comparison. The next strip is only a preview
# until the car crosses its far edge.
func strip_value() -> int:
	return roundi(quality)+50*(streak+1) if metres>=MIN_SLIDE else 0

static func chase_text(points: int,best: int,rival: int) -> String:
	var target := rival if rival else best
	if target<=0:
		return ""
	var name := "LAN rival" if rival else "Best"
	var gap := points-target
	var cue := "%d to beat" % (1-gap)
	if gap>0:
		cue = "Ahead by %d" % gap
	elif gap==0:
		cue = "Tied"
	return "%s %d   /   %s" % [name,target,cue]

func tick(w,dt: float) -> void:
	var car = w.car
	var north: float = -car.position.z
	if absf(car.position.x-EAST)>10.5 or north<furthest-3 or north-furthest>dt*115:
		w._finish(false,"Stay between the white lines and keep moving north.")
		return
	var before := furthest
	furthest = maxf(north,furthest)
	if zone==COUNT:
		w.meter = "FINISH   /   %d m" % ceili(maxf(0,FINISH-north))
		w.fraction = float(cleared)/COUNT
		w.goal = "%d / 6 strips   •   %d pts   •   Cross the gold arch" % [cleared,w.points]
		if north>=FINISH:
			var line := "%d / 6 strips   •   %d pts" % [cleared,w.points]
			w._finish(cleared>=TARGET,line if cleared>=TARGET else line+"   /   Clear at least four.")
		return
	var start := FIRST+zone*SPACING
	var side := 1 if zone%2==0 else -1
	var cue := "RIGHT" if side>0 else "LEFT"
	# Count only new northbound metres inside this strip. A held button,
	# spinning in place or crossing the same paint twice earns nothing.
	var travel := maxf(0,minf(furthest,start+LENGTH)-maxf(before,start))
	var speed: float = car.forward_speed()
	var slip := rad_to_deg(atan2(-side*car.linear_velocity.dot(car.global_basis.x),speed))
	# Include the measured tail slide as the tyres regain grip after release.
	if car.drifting:
		direction = 1 if car._turn>0 else -1
	elif car._slide<=0:
		direction = 0
	if travel>0 and direction==side and car.contacts>=3 and car.get_contact_count()==0 and speed>=10 and slip>=4:
		metres += travel
		quality += travel*minf(20,slip)
	w.fraction = metres/MIN_SLIDE
	w.goal = "%d clear   •   Need 4   •   %d pts   •   Chain %d" % [cleared,w.points,streak]
	if north<start:
		w.meter = "%s   IN   %d m" % [cue,ceili(start-north)]
		if zone==0 and start-north>42:
			w.goal = "Aim for 120 km/h   •   Briefly drift RIGHT on the arrows"
	elif car.drifting and direction==side and slip>=4:
		w.meter = "RELEASE   /   Straighten"
	elif metres<MIN_SLIDE:
		w.meter = "DRIFT %s   %.1f / 4 m" % [cue,metres]
	else:
		w.meter = "%.1f m   /   +%d pts" % [metres,strip_value()]
	if furthest>=start+LENGTH:
		var gain := strip_value()
		if gain>0:
			marks |= 1<<zone
			cleared += 1
			streak += 1
			w.points += gain
			w._flash("+%d pts   /   Chain %d" % [gain,streak])
		else:
			streak = 0
			w._flash("Missed   /   Slide 4 m with the arrow")
		zone += 1
		metres = 0
		quality = 0
