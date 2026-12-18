extends Control

const ICE := Color("62f5dd")
const PINK := Color("ff5d88")
const PAPER := Color("f2f4ff")
var story
var clock := 0.0

func _ready() -> void:
	position = Vector2(1046,22)
	size = Vector2(210,247)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	clock -= delta
	if clock<=0:
		clock = 0.08
		queue_redraw()

func map(p: Vector3) -> Vector2:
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
	caption(Vector2(73,54),"BRIDGE",PAPER,10)
	caption(Vector2(111,90),"SOKO",PAPER,10)
	caption(Vector2(57,175),"GARAGE",PAPER,10)
	if story.target.is_finite():
		draw_arc(map(story.target),6,0,TAU,20,Color("ffbf58"),2,true)
	for rival in story.drivers:
		draw_circle(map(rival.body.position),3,PINK)
	if job.police.escape_progress>0:
		var search := map(job.police.last_seen)
		draw_circle(search,13,Color("ffbc4422"))
		draw_arc(search,13,0,TAU,32,Color("ffbc44"),1.5,true)
		draw_arc(search,15,-PI/2,TAU*job.police.escape_progress-PI/2,32,ICE,2,true)
	for unit in job.police.patrols:
		var patrol := map(unit.body.position)
		if unit==job.police.roadblock:
			draw_rect(Rect2(patrol-Vector2(8,5),Vector2(16,10)),Color("ffb637"))
			draw_line(patrol-Vector2(6,0),patrol+Vector2(6,0),Color("10192c"),3)
			continue
		draw_circle(patrol,5,Color.WHITE)
		draw_circle(patrol,4,Color("287bff") if job.police.blue else Color("ed2546"))
	if not job.transfer.seated:
		draw_rect(Rect2(map(job.car.position)-Vector2(3,3),Vector2(6,6)),PAPER)
	var actor: Node3D = job.car if job.transfer.seated else job.player
	var yaw: float = actor.rotation.y if job.transfer.seated else job.player.get_node("Runner").rotation.y
	var center := map(actor.position)
	var triangle := PackedVector2Array()
	for v in [Vector2(0,-7),Vector2(5,5),Vector2(-5,5)]:
		triangle.append(center+v.rotated(-yaw))
	draw_colored_polygon(triangle,ICE)
	var hp: int = 100-job.car.damage
	caption(Vector2(14,207),"CAR   %d%%" % hp,ICE if hp>35 else PINK)
	draw_rect(Rect2(95,199,98,6),Color("33415a"))
	draw_rect(Rect2(95,199,hp*0.98,6),ICE if hp>35 else PINK)
	caption(Vector2(14,234),"KSh %d     REP %d" % [job.ksh,job.reputation],PAPER,13)
