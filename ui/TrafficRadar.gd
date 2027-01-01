extends Control

# Local driving aid. The diagram uses vehicle-relative axes and a compressed
# distance scale. No ray casts, second camera or changes to vehicle controls.
const HORIZON := 2.4
const REACTION := 0.7
const MAX_AHEAD := 350.0
const Audio = preload("res://core/DriveAudio.gd")
const ICE := Color("65f5d1")
const ALERT := Color("ffbf5e")
const URGENT := Color("ff8279")
const PAPER := Color("eef6ff")
const DIM := Color("99b7cf")
const ORIGIN := Vector2(62,56)
const CONTACT := 0
const SIDE := 1
const RISK := 2

# Seconds to enter the blind spot on each side. Zero means occupied.
# A passing car need not be on a collision course with us.
class SideWatch:
	var times := Vector2(INF,INF)

	func track(p: Vector2,v: Vector2) -> bool:
		if p.y< -3 or p.y>65 or absf(p.x)<=1.2 or absf(p.x)>=6.2:
			return false
		var eta := 0.0
		if p.y>10:
			if v.y>=0:
				return false
			eta = (p.y-10)/-v.y
			var lateral := (p.x+v.x*eta)*signf(p.x)
			if eta>2 or lateral<=1.2 or lateral>=6.2:
				return false
		var side := 0 if p.x<0 else 1
		times[side] = minf(times[side],eta)
		return true

	func label(side: int) -> String:
		var word := "LEFT" if side==0 else "RIGHT"
		if times[side]==INF:
			return word
		if times[side]==0:
			return word+" !"
		return ("L" if side==0 else "R")+" %.1f s" % maxf(0.1,times[side])

var job
var contacts := PackedVector3Array()
var sides := SideWatch.new()
var left: bool:
	get: return sides.times.x<INF
var right: bool:
	get: return sides.times.y<INF
var soonest := INF
var warning := ""
var brake_gap := INF
var chime := AudioStreamPlayer.new()
var rearm_delay := 0.0
var remaining := 0.0
var frame := StyleBoxFlat.new()

func setup(owner_job: Node) -> void:
	job = owner_job
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(300,88)
	position = Vector2(608,20)
	frame.bg_color = Color("071828f5")
	frame.set_corner_radius_all(10)
	frame.set_border_width_all(1)
	frame.border_color = Color("46627d")
	chime.bus = &"Traffic"
	chime.volume_db = -10
	chime.stream = Audio.radar_beep()
	add_child(chime)
	job.transfer.controls.pause_changed.connect(_pause)
	hide()

func _pause(paused: bool) -> void:
	if paused:
		chime.stop()
		hide()
	remaining = 0

# Intersect the times of lateral and longitudinal overlap. Using just the
# longitudinal gap would flag parallel traffic and miss cars merging ahead.
static func _interval(offset: float,rate: float,extent: float) -> Vector2:
	if absf(rate)<0.001:
		return Vector2(-INF,INF) if absf(offset)<=extent else Vector2(INF,-INF)
	var center := -offset/rate
	var span := extent/absf(rate)
	return Vector2(center-span,center+span)

static func approach(p: Vector2,v: Vector2,extent: Vector2) -> float:
	if p.dot(v)>=0 or v.length_squared()<1.0:
		return INF
	var x := _interval(p.x,v.x,extent.x)
	var z := _interval(p.y,v.y,extent.y)
	var first := maxf(0,maxf(x.x,z.x))
	return first if first<=minf(HORIZON,minf(x.y,z.y)) else INF

# A same-lane lead maintaining speed only requires shedding the difference
# in speed. Cap estimated braking by tyre grip and allow for driver response.
func _brake_zone(p: Vector2,v: Vector2,padding: Vector2,local_speed: float) -> bool:
	# Local +Z points backwards. Positive relative Z closes the gap.
	# Exclude oncoming vehicles, which cannot be avoided by speed matching.
	if v.y<5 or v.y>local_speed+0.5 or -p.y<=padding.y or absf(p.x)>padding.x:
		return false
	var eta := (-p.y-padding.y)/v.y
	if absf(p.x+v.x*eta)>padding.x:
		return false
	var braking: float = job.car.braking_capacity()
	return -p.y-padding.y<=3.0+v.y*REACTION+v.y*v.y/(2*braking)

func _track(body: RigidBody3D,basis_inv: Basis,motion: Vector2,van := false) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	var delta: Vector3 = basis_inv*(body.global_position-job.car.global_position)
	if absf(delta.y)>3 or delta.z>65 or delta.z< -MAX_AHEAD:
		return
	var p := Vector2(delta.x,delta.z)
	var velocity := basis_inv*body.linear_velocity
	var v := Vector2(velocity.x,velocity.z)-motion
	# Only discard an off-screen vehicle if it cannot reach our corridor.
	if absf(p.x)>12 and (p.x*v.x>=0 or absf(p.x)>4.0+absf(v.x)*HORIZON):
		return
	var axis := basis_inv*body.global_basis.z
	var length := 2.67 if van else 2.25
	var width := 1.07 if van else 0.96
	var padding := Vector2(1.0,2.2)+Vector2(absf(axis.x),absf(axis.z))*length+Vector2(absf(axis.z),absf(axis.x))*width
	var eta := approach(p,v,padding)
	var brake := _brake_zone(p,v,padding,-motion.y)
	if brake:
		eta = minf(eta,(-p.y-padding.y)/v.y)
	if eta==INF and (absf(p.x)>12 or p.y< -180):
		return
	var flank := sides.track(p,v)
	if eta<soonest:
		soonest = eta
		brake_gap = -p.y-padding.y if brake else INF
		if absf(p.x)>padding.x and absf(velocity.x)>maxf(2,absf(velocity.z)):
			warning = "CROSS L" if p.x<0 else "CROSS R"
		elif p.y< -padding.y:
			warning = "AHEAD"
		elif p.y>padding.y:
			warning = "REAR"
		else:
			warning = "LEFT" if p.x<0 else "RIGHT"
	contacts.append(Vector3(p.x,p.y,RISK if eta<INF else (SIDE if flank else CONTACT)))

# Match the occupied crossing and lane limits used by the pursuit rules.
func _crossings(life) -> void:
	var pos: Vector2 = life._point(job.car)
	var velocity: Vector3 = job.car.linear_velocity
	if pos.y>400 or absf(velocity.z)<=1:
		return
	for crossing in life.CROSSINGS:
		var north: float = crossing.y-pos.y
		if north*velocity.z>=0:
			continue
		var eta := maxf(0,absf(north)-3.0)/absf(velocity.z)
		if eta>HORIZON or eta>=soonest or absf(pos.x+velocity.x*eta-crossing.x)>6.5:
			continue
		if life.crossing_occupied(crossing):
			soonest = eta
			warning = "YIELD"

func scan() -> void:
	contacts.clear()
	soonest = INF
	brake_gap = INF
	warning = ""
	sides.times = Vector2(INF,INF)
	var local := Basis(Vector3.UP,-job.car.global_rotation.y)
	var velocity: Vector3 = local*job.car.linear_velocity
	var motion := Vector2(velocity.x,velocity.z)
	var life = job.police.life
	_crossings(life)
	for vehicle in life.motorway.fleet:
		_track(vehicle.body,local,motion,vehicle.style==2)
	for bus in life.buses:
		_track(bus.body,local,motion,true)
	for unit in job.police.patrols:
		_track(unit.body,local,motion)
	for driver in job.story.drivers:
		_track(driver.body,local,motion)
	var race = job.jobs.race
	for racer in [race.rival,race.chase,race.league.wing,race.league.mate]:
		if racer:
			_track(racer.body,local,motion)
	queue_redraw()

func _physics_process(dt: float) -> void:
	if not job.initialized or not job.transfer.seated or job.story.menu or job.story.mobile or job.jobs.menu or job.jobs.result or job.jobs.launch or job.jobs.duel or job.jobs.weave:
		if visible:
			chime.stop()
			hide()
		remaining = 0
		return
	show()
	rearm_delay = maxf(0,rearm_delay-dt)
	remaining -= dt
	if remaining>0.00001:
		return
	remaining += 0.1
	scan()
	if brake_gap<INF or warning in ["YIELD","CROSS L","CROSS R"]:
		if rearm_delay==0:
			chime.play()
		rearm_delay = 0.8

func _text(at: Vector2,word: String,px: int,tint: Color) -> void:
	draw_string(ThemeDB.fallback_font,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw() -> void:
	draw_style_box(frame,Rect2(Vector2.ZERO,size))
	for side in [-1,1]:
		var x: float = ORIGIN.x+side*10.0
		for y in range(9,80,13):
			draw_line(Vector2(x,y),Vector2(x,y+6),Color("496782"),1.5)
	draw_line(Vector2(119,9),Vector2(119,79),Color("294761"),2)
	for point in contacts:
		var depth := signf(point.y)*sqrt(absf(point.y))*(3.45 if point.y<0 else 3.0)
		var at := (ORIGIN+Vector2(point.x*4.0,depth)).clamp(Vector2(10,9),Vector2(109,79))
		if point.z==RISK:
			draw_arc(at,7,0,TAU,12,URGENT,2)
		draw_rect(Rect2(at-Vector2(3,4),Vector2(6,8)),PAPER if point.z==CONTACT else ALERT)
	draw_colored_polygon(PackedVector2Array([ORIGIN+Vector2(0,-8),ORIGIN+Vector2(6,6),ORIGIN+Vector2(0,3),ORIGIN+Vector2(-6,6)]),ICE)
	var police = job.police
	var title := "TRAFFIC   /   RADAR"
	if police.reward_time>0:
		title = "NITRO REFILLED"
	elif police.passes>0:
		title = "PASS %d/3    %.1f s" % [police.passes,police.chain_time]
	if brake_gap<INF:
		title = "BRAKE    /    %d m" % roundi(brake_gap)
	_text(Vector2(133,20),title,13,URGENT if brake_gap<INF else ICE)
	if soonest<INF:
		_text(Vector2(133,47),"! %s   %.1f s" % [warning,soonest],16,URGENT if soonest<1.2 or brake_gap<INF else ALERT)
	else:
		var state := "Closing" if left or right else "Scanning"
		if sides.times.x==0 or sides.times.y==0:
			state = "Alongside"
		_text(Vector2(133,47),state,18,PAPER)
	for i in 2:
		var busy := left if i==0 else right
		var x := 132+i*82
		draw_rect(Rect2(x,57,74,23),ALERT if busy else Color("1a3448"))
		_text(Vector2(x+9,74),sides.label(i),14,Color("071828") if busy else DIM)
