extends Control

const WIDTH := 384
const HEIGHT := 96
var job
var feed: SubViewport
var camera: Camera3D
var overlay: Control
var frame := StyleBoxFlat.new()
var sides := preload("res://ui/TrafficRadar.gd").SideWatch.new()
var left: bool:
	get: return sides.times.x<INF
var right: bool:
	get: return sides.times.y<INF

func setup(owner_job: Node) -> void:
	job = owner_job
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH,HEIGHT)
	frame.bg_color = Color("101f2b")
	frame.set_corner_radius_all(7)
	frame.set_border_width_all(1)
	frame.border_color = Color("627889")
	frame.shadow_size = 5
	hide()

func _mount() -> void:
	job.transfer.controls.pause_changed.connect(_pause)
	feed = SubViewport.new()
	feed.size = Vector2i(WIDTH,HEIGHT)
	feed.world_3d = get_viewport().world_3d
	feed.positional_shadow_atlas_size = 0
	feed.handle_input_locally = false
	feed.gui_disable_input = true
	add_child(feed)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 51
	camera.far = 160
	camera.cull_mask = 1
	feed.add_child(camera)
	var glass := TextureRect.new()
	glass.texture = feed.get_texture()
	glass.size = size
	glass.flip_h = true
	glass.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(glass)
	overlay = Control.new()
	overlay.size = size
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.draw.connect(_lights)
	add_child(overlay)

func _pause(paused: bool) -> void:
	if paused:
		hide()
		feed.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _lights() -> void:
	for i in 2:
		if sides.times[i]<INF:
			var x := 0 if i==0 else WIDTH-76
			overlay.draw_rect(Rect2(x,HEIGHT-23,76,23),Color("ffb427"))
			overlay.draw_string(ThemeDB.fallback_font,Vector2(x,HEIGHT-6),sides.label(i),HORIZONTAL_ALIGNMENT_CENTER,76,14,Color("071828"))
	# Keep distant light bars legible at the mirror's low resolution.
	var police = job.police
	for patrol in police.patrols:
		var roof: Vector3 = patrol.body.global_position+Vector3.UP*0.96
		if not patrol.direct_sight or not camera.is_position_in_frustum(roof):
			continue
		var point := camera.unproject_position(roof)
		point.x = WIDTH-point.x
		if point.x<12 or point.x>WIDTH-12 or point.y<6:
			continue
		for side in [-1,1]:
			var color := Color("328fff") if side==1 else Color("ff343b")
			var lamp := point.round()+Vector2(side*5,-3)
			if patrol.flash_side==side:
				overlay.draw_circle(lamp,6,Color(color,0.35))
			elif not job.car.reduced_effects:
				color = color.darkened(0.58)
			overlay.draw_rect(Rect2(lamp-Vector2(4,1),Vector2(8,3)),color)

func _check_side(body: RigidBody3D,local: Basis) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	var p: Vector3 = local*(body.global_position-job.car.global_position)
	if absf(p.y)>3 or p.z< -3 or p.z>65:
		return
	var v: Vector3 = local*(body.linear_velocity-job.car.linear_velocity)
	sides.track(Vector2(p.x,p.z),Vector2(v.x,v.z))

func _process(_dt: float) -> void:
	var active: bool = job.initialized and job.transfer.seated and not job.story.menu and not job.story.mobile and not job.jobs.menu and not job.jobs.result and not job.jobs.weave
	if not active:
		if visible:
			hide()
			feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not feed:
		_mount()
	show()
	var center := get_viewport_rect().size.x*0.5-WIDTH/2.0
	var edge: float = job.objective.position.x+job.objective.size.x+20
	var limit := 925.0-WIDTH-12 if job.hud.touch_active else center+175
	position = Vector2(clampf(edge,center,limit),20)
	if position.x<edge:
		position.y = job.objective.position.y+job.objective.size.y+12
	# Follow chassis yaw independently of mouse look and suspension pitch.
	var rear: Vector3 = job.car.global_basis.z.slide(Vector3.UP).normalized()
	if not rear.is_zero_approx():
		camera.global_position = job.car.global_position+Vector3.UP*0.95+rear*2.32
		camera.look_at(camera.global_position+rear-Vector3.UP*0.055)
	feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	sides.times = Vector2(INF,INF)
	var local := Basis(Vector3.UP,-job.car.global_rotation.y)
	for vehicle in job.police.life.motorway.fleet:
		_check_side(vehicle.body,local)
	for bus in job.police.life.buses:
		_check_side(bus.body,local)
	for patrol in job.police.patrols:
		_check_side(patrol.body,local)
	for driver in job.story.drivers:
		_check_side(driver.body,local)
	var race = job.jobs.race
	for racer in [race.rival,race.chase,race.league.wing,race.league.mate]:
		if racer:
			_check_side(racer.body,local)
	overlay.queue_redraw()
	queue_redraw()

func _draw() -> void:
	draw_style_box(frame,Rect2(-6,-5,WIDTH+12,HEIGHT+10))
	for side in [-1,1]:
		var warn := left if side<0 else right
		draw_rect(Rect2(-6 if side<0 else WIDTH,20,6,56),Color("ffb427") if warn else Color("354858"))
	var police = job.police
	if police.patrols.is_empty() or job.car.position.z> -320:
		return
	var awarded: bool = police.reward_time>0
	var message := "CLEAN PASSES   %d / 3    +30%% NITRO" % police.passes
	if awarded:
		message = "TRIPLE PASS    /    NITRO FULL" if job.car.nitro>=0.999 else "TRIPLE PASS    /    NITRO REFILLED"
	var cyan := Color("52eaff")
	draw_rect(Rect2(60,HEIGHT+4,WIDTH-120,26),frame.bg_color)
	draw_string(ThemeDB.fallback_font,Vector2(60,HEIGHT+22),message,HORIZONTAL_ALIGNMENT_CENTER,WIDTH-120,14,cyan if awarded else Color("fff6df"))
	if police.passes>0:
		draw_rect(Rect2(60,HEIGHT+29,(WIDTH-120)*police.chain_time/police.PASS_WINDOW,3),cyan)
