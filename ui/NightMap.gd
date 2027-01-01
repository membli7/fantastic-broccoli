extends Control

const Sprint = preload("res://activities/RidgeSprint.gd")
const ICE := Color("62f5dd")
const PINK := Color("ff5d88")
const PAPER := Color("f2f4ff")
var story
var clock := 0.0
var north := 0.0
var route := ""
var advice := ""
var braking := false
var warned := false
var approach := ""
const REACTION := 0.7
const REFRESH := 0.08

func _ready() -> void:
	position = Vector2(1046,22)
	size = Vector2(210,247)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	clock -= delta
	if clock<=0:
		clock = REFRESH
		if is_instance_valid(story):
			_guide(story.job)
		queue_redraw()

# Use road distance, with time for the next map update and driver reaction.
# This is a prompt only. The driver still controls the car.
func _guide(job) -> void:
	route = ""
	advice = ""
	braking = false
	var car = job.car
	var road = job.district.highway
	var n: float = -car.position.z
	var speed: float = car.forward_speed()
	if not job.transfer.seated or car.freeze or n<road.START or speed<1 or job.jobs.menu or job.jobs.result or story.menu or story.mobile:
		approach = ""
		warned = false
		return
	var west: bool = car.position.x<road.CENTER
	var outbound: bool = car.linear_velocity.z<0
	var turning: bool = n>=road.BEND
	var bend: bool = turning or outbound
	# The Crown finish is before city entry. Don't brake through the finish.
	if not turning:
		var offset: float = car.position.x-(road.WEST if west else road.EAST)
		if absf(offset)>road.WIDTH/2 or absf(car.basis.z.z)<0.65:
			return
		if not outbound and job.jobs.index==15:
			return
	var destination := "CITY"
	if turning:
		destination = "NORTH TURN"
	elif outbound:
		destination = "RIGHT" if west else "LEFT"
	var target := 80 if bend else 50
	var remain: float = 0 if turning else (road.BEND-n if outbound else n-road.START)
	var need: float = maxf(0,speed*speed-pow(target/3.6,2))/(2*car.braking_capacity())
	var margin: float = remain-need-speed*(REACTION+REFRESH)
	if not turning and (destination!=approach or margin>120):
		warned = false
	approach = destination
	if margin>220:
		return
	route = "%s   /   %d km/h" % [destination,target]
	var fast := speed*3.6>target+1
	if fast and (margin<=0 or warned):
		braking = true
		advice = "BRAKE"
		if not warned:
			job.drive_audio.brake_now()
			warned = true
	elif fast:
		advice = "BRAKE IN %d m" % ceili(margin)
	else:
		advice = "ON PACE" if turning else "%d m ahead" % ceili(remain)

func _road_y(metres: float) -> float:
	# Keep the approach and vehicles in view above the braking prompt.
	if not route.is_empty():
		return 88+(north-metres)*0.13
	return 111+(north-metres)*0.18

func map(p: Vector3) -> Vector2:
	if north>=320:
		return Vector2(60+p.x*0.23,_road_y(-p.z))
	return Vector2(15+p.x*0.45,202+p.z*0.45)

func caption(at: Vector2, word: String, tint: Color, font_size := 12) -> void:
	draw_string(ThemeDB.fallback_font,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if not is_instance_valid(story):
		return
	var job = story.job
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("071123e8")
	panel.set_corner_radius_all(12)
	draw_style_box(panel,Rect2(Vector2.ZERO,size))
	var driver: Node3D = job.car if job.transfer.seated else job.player
	north = -driver.position.z
	var edge := 137 if not route.is_empty() else 180
	if north>=320:
		_highway(job.district.highway,driver)
		var race = job.jobs.race
		for racer in [race.rival,race.league.wing,race.league.mate]:
			if racer:
				var dot := map(racer.body.position)
				dot.y = clampf(dot.y,40,edge)
				draw_circle(dot,4,ICE if racer==race.league.mate else PINK)
	else:
		_city(job)
	if story.target.is_finite() and north<320:
		draw_arc(map(story.target),6,0,TAU,20,Color("ffbf58"),2,true)
	for rival in story.drivers:
		if north>=320:
			break
		draw_circle(map(rival.body.position),3,PINK)
	if job.police.escape_progress>0:
		var search := map(job.police.last_seen)
		draw_circle(search,13,Color("ffbc4422"))
		draw_arc(search,13,0,TAU,32,Color("ffbc44"),1.5,true)
		draw_arc(search,15,-PI/2,TAU*job.police.escape_progress-PI/2,32,ICE,2,true)
	var air = job.police.air
	if air and north>=320:
		if air.lost>0 and not air.under_cover:
			var sweep := map(air.aim)
			if sweep.y>40 and sweep.y<180:
				draw_arc(sweep,6,0,TAU,18,Color("ffbc54"),1.5,true)
		var pos := map(air.position)
		var tint := Color("ffcd77") if air.tracking else Color("95acbc")
		draw_circle(pos,6,Color("10192c"))
		draw_arc(pos,5,0,TAU,16,tint,1.5,true)
		draw_line(pos-Vector2(8,0),pos+Vector2(8,0),tint,2)
		draw_line(pos-Vector2(0,8),pos+Vector2(0,8),tint,2)
	if job.police.tactics.strip:
		var spikes := map(job.police.tactics.strip.position)
		draw_line(spikes-Vector2(8,0),spikes+Vector2(8,0),Color("ff6029"),4)
		caption(spikes+Vector2(10,4),"SPIKES",Color("ff9664"))
	for unit in job.police.patrols:
		var patrol := map(unit.body.position)
		if north>=320:
			patrol.y = clampf(patrol.y,40,edge)
		if unit==job.police.roadblock:
			draw_rect(Rect2(patrol-Vector2(8,5),Vector2(16,10)),Color("ffb637"))
			draw_line(patrol-Vector2(6,0),patrol+Vector2(6,0),Color("10192c"),3)
			continue
		draw_circle(patrol,5,Color.WHITE)
		draw_circle(patrol,4,Color("287bff") if job.police.blue else Color("ed2546"))
	if not job.transfer.seated and absf(job.car.position.z+north)<390:
		draw_rect(Rect2(map(job.car.position)-Vector2(3,3),Vector2(6,6)),PAPER)
	var convoy = job.get_node_or_null("../Convoy")
	if convoy and convoy.host_delayed:
		caption(Vector2(139,21),"WAIT",Color("ffbc54"))
	elif convoy and convoy.peer:
		caption(Vector2(139,21),"L%d" % (1+convoy.riders.size()),Color("d4adff"))
		for rider in convoy.riders.values():
			var point := map(rider.global_position).clamp(Vector2(10,34),Vector2(200,edge if north>=320 else 188))
			var tint := Color("d4adff")
			draw_arc(point,8,0,TAU,16,tint,2,true)
			if rider.away:
				caption(point+Vector2(-3,4),"II",tint)
			else:
				draw_circle(point,3,tint)
	var actor: Node3D = job.car if job.transfer.seated else job.player
	var yaw: float = actor.rotation.y if job.transfer.seated else job.player.get_node("Runner").rotation.y
	var center := map(actor.position)
	var triangle := PackedVector2Array()
	for v in [Vector2(0,-7),Vector2(5,5),Vector2(-5,5)]:
		triangle.append(center+v.rotated(-yaw))
	draw_colored_polygon(triangle,ICE)
	if north>=320 and not route.is_empty():
		draw_rect(Rect2(6,147,198,47),Color("091a2b"))
		var tint := PINK if braking else ICE
		draw_rect(Rect2(6,147,4,47),tint)
		caption(Vector2(16,165),route,PAPER,14)
		caption(Vector2(16,187),advice,tint,18)
	var hp: int = 100-job.car.damage
	caption(Vector2(14,207),"CAR   %d%%" % hp,ICE if hp>35 else PINK)
	draw_rect(Rect2(95,199,98,6),Color("33415a"))
	draw_rect(Rect2(95,199,hp*0.98,6),ICE if hp>35 else PINK)
	caption(Vector2(14,234),"KSh %d     REP %d" % [job.ksh,job.reputation],PAPER,13)

func _city(job) -> void:
	caption(Vector2(14,21),"JUNCTION   /   00:17",ICE)
	caption(Vector2(184,21),"N",PAPER)
	var points := PackedVector2Array()
	for p in job.district.route:
		points.append(map(Vector3(p.x,0,-p.y)))
	points.append(points[0])
	draw_polyline(points,Color("54668a"),6,true)
	draw_polyline(points,Color("93a9ce"),1,true)
	draw_rect(Rect2(107,96,36,27),Color("21504f"))
	draw_line(Vector2(145,101),Vector2(164,91),Color("54668a"),3)
	var league = job.jobs.race.league
	for i in 3:
		var point: Vector2 = [Vector2(73,54),Vector2(111,90),Vector2(57,175)][i]
		var tint := ICE if league.owns(i) else Color(league.Driver.COLORS[i])
		draw_circle(point+Vector2(-6,-4),3,tint)
		caption(point,league.ZONES[i].to_upper(),tint,10)
	if job.transfer.seated and job.story.available() and not job.story.stage:
		caption(Vector2(53,37),"RIDGE 400",ICE,10)
	for x in [42,163]:
		draw_line(Vector2(x,67),Vector2(x,40),ICE,4)
		caption(Vector2(x-7,36),"A1" if x==42 else "A2",ICE,11)

func _highway(road,driver: Node3D) -> void:
	var west: bool = driver.position.x<road.CENTER
	var title := "A1   RIDGE" if west else "A2   EASTERN"
	var outbound := driver.basis.z.z>0
	var remain: float = road.BEND-north if outbound else north-road.START
	var info := ("Bend" if outbound else "City")+"   %d m" % roundi(remain)
	if north>=road.BEND:
		title = "NORTH TURN"
		info = "Curve    /    80 km/h"
	var f = story.job.jobs.frontier
	var sector := (0 if west else 1)+(2 if north>=2250 else 0)
	if north<road.BEND:
		title = f.NAMES[sector]+" / "+f.owner(sector)
	caption(Vector2(14,21),title,Color("ffbc54") if sector==f.dispute else ICE,11)
	caption(Vector2(184,21),"N",PAPER)
	for i in range(1,road.line.size()):
		var a: Vector2 = road.line[i-1]
		var b: Vector2 = road.line[i]
		var p := map(Vector3(a.x,0,-a.y))
		var q := map(Vector3(b.x,0,-b.y))
		if maxf(p.y,q.y)<31 or minf(p.y,q.y)>181:
			continue
		p.y = clampf(p.y,31,181)
		q.y = clampf(q.y,31,181)
		draw_line(p,q,Color("7397ae"),7,true)
	for span in road.COVER:
		var top := clampf(_road_y(span[1]),31,181)
		var bottom := clampf(_road_y(span[0]),31,181)
		if bottom>top:
			for x in [road.WEST,road.EAST]:
				draw_rect(Rect2(52+x*0.23,top,16,bottom-top),Color("46e5d677"))
			if bottom-top>6:
				caption(Vector2(10,(top+bottom)*0.5+4),"TUN" if span[1]-span[0]>100 else "BRG",ICE,10)
	if story.job.gates.visible:
		for i in 3:
			var point := map(Vector3(Sprint.A1,0,-Sprint.SOUTH-200*i))
			if point.y>=35 and point.y<=178:
				draw_line(point-Vector2(8,0),point+Vector2(8,0),Color("ffbd52") if i==1 else ICE,3)
				caption(point+Vector2(12,4),"200" if i==1 else "400",PAPER,10)
	if route.is_empty():
		caption(Vector2(12,195),info,PAPER,11)
