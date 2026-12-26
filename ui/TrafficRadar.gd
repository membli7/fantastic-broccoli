extends Control

# Local driving aid. The diagram uses vehicle-relative axes and a compressed
# distance scale. No ray casts, second camera or changes to vehicle controls.
const HORIZON := 2.4
const ICE := Color("65f5d1")
const ALERT := Color("ffbf5e")
const URGENT := Color("ff8279")
const PAPER := Color("eef6ff")
const DIM := Color("99b7cf")
const ORIGIN := Vector2(62,56)
const CONTACT := 0
const SIDE := 1
const RISK := 2
var job
var contacts := PackedVector3Array()
var left := false
var right := false
var soonest := INF
var warning := ""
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
	job.transfer.controls.pause_changed.connect(_pause)
	hide()

func _pause(paused: bool) -> void:
	if paused:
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

func _track(body: RigidBody3D,basis_inv: Basis,van := false) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	var delta: Vector3 = basis_inv*(body.global_position-job.car.global_position)
	if absf(delta.x)>12 or absf(delta.y)>3 or delta.z>65 or delta.z< -180:
		return
	var p := Vector2(delta.x,delta.z)
	var velocity: Vector3 = basis_inv*(body.linear_velocity-job.car.linear_velocity)
	var v := Vector2(velocity.x,velocity.z)
	var axis := basis_inv*body.global_basis.z
	var length := 2.67 if van else 2.25
	var width := 1.07 if van else 0.96
	var padding := Vector2(1.0,2.2)+Vector2(absf(axis.x),absf(axis.z))*length+Vector2(absf(axis.z),absf(axis.x))*width
	var eta := approach(p,v,padding)
	var flank := absf(p.x)>1.2 and absf(p.x)<6.2 and p.y>= -3 and p.y<=10
	if flank:
		left = left or p.x<0
		right = right or p.x>0
	if eta<soonest:
		soonest = eta
		warning = "AHEAD" if p.y< -padding.y else ("REAR" if p.y>padding.y else ("LEFT" if p.x<0 else "RIGHT"))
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
	warning = ""
	left = false
	right = false
	var local := Basis(Vector3.UP,-job.car.global_rotation.y)
	var life = job.police.life
	_crossings(life)
	for vehicle in life.motorway.fleet:
		_track(vehicle.body,local,vehicle.style==2)
	for bus in life.buses:
		_track(bus.body,local,true)
	for unit in job.police.patrols:
		_track(unit.body,local)
	for driver in job.story.drivers:
		_track(driver.body,local)
	var race = job.jobs.race
	for racer in [race.rival,race.chase,race.league.wing,race.league.mate]:
		if racer:
			_track(racer.body,local)
	queue_redraw()

func _physics_process(dt: float) -> void:
	if not job.initialized or not job.transfer.seated or job.story.menu or job.story.mobile or job.jobs.menu or job.jobs.result or job.jobs.launch or job.jobs.duel or job.jobs.weave:
		hide()
		remaining = 0
		return
	show()
	remaining -= dt
	if remaining>0.00001:
		return
	remaining += 0.1
	scan()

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
		var at := ORIGIN+Vector2(point.x*4.0,depth)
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
	_text(Vector2(133,20),title,13,ICE)
	if soonest<INF:
		_text(Vector2(133,47),"! %s   %.1f s" % [warning,soonest],18,URGENT if soonest<1.2 else ALERT)
	else:
		_text(Vector2(133,47),"Alongside" if left or right else "Scanning",18,PAPER)
	for i in 2:
		var busy := left if i==0 else right
		var x := 132+i*82
		draw_rect(Rect2(x,57,74,23),ALERT if busy else Color("1a3448"))
		_text(Vector2(x+9,74),("LEFT" if i==0 else "RIGHT")+(" !" if busy else ""),14,Color("071828") if busy else DIM)
