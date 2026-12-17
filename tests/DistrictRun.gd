extends SceneTree

var main: Node
var car: RigidBody3D
var player: CharacterBody3D
var transfer: Node
var samples: Array[float] = []
var start := 0
var last := 0
var label := ""
var report: FileAccess
var stage := ""
var quick := "--quick" in OS.get_cmdline_user_args()
var folder := OS.get_environment("NAIROBI_PREVIEW")
var slot := "user://district-run-%d.json" % OS.get_process_id()

func _initialize() -> void:
	if "--night" in OS.get_cmdline_user_args():
		slot = folder.path_join("night-%d.json" % OS.get_process_id())
		await _scene()
		var passed := await _night_test()
		await _cleanup()
		if passed:
			print("LAST_LIGHT_OK")
		else:
			push_error("Night test failed: "+stage)
		quit(0 if passed else 1)
		return
	if "--playtest" in OS.get_cmdline_user_args():
		slot = folder.path_join("playtest-%d.json" % OS.get_process_id())
		await _scene()
		var ok := await _playtest()
		await _cleanup()
		if ok:
			print("WINDOWS_PLAYTEST_OK")
		else:
			push_error("Playtest failed at "+stage)
		quit(0 if ok else 1)
		return
	report = FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	report.store_line("section,elapsed_ms,frame_ms,location")
	RenderingServer.frame_post_draw.connect(_sample)
	await _scene()
	print("Viewport ",root.size," quick=",quick," vsync=",DisplayServer.window_get_vsync_mode()," cap=",Engine.max_fps)
	if quick and DisplayServer.get_name()!="headless":
		_begin("graphics")
	await _trip()
	if label=="graphics":
		_end()
	print("Warm-up reached pitch, frames drawn ",Engine.get_frames_drawn())
	if quick:
		await _cleanup()
		quit()
		return
	for i in 3:
		await _scene()
		_begin("route%d" % (i+1))
		await _trip()
		if _seconds()>90:
			push_error("Route exceeded 90 seconds")
			quit(1)
			return
		while _seconds()<90:
			main.get_node("CameraRig").rotation.y += 0.007
			await process_frame
		_end()
	await _scene()
	await _enter()
	_begin("roam")
	var path := Curve2D.new()
	for point in [Vector2(48,85),Vector2(48,94),Vector2(57,110)]:
		path.add_point(point)
	var route: PackedVector2Array = main.get_node("World/District").route
	for i in route.size():
		var j := (13+i)%route.size()
		var tangent := (route[(j+1)%route.size()]-route[j-1]).normalized()
		path.add_point(route[j]+Vector2(-tangent.y,tangent.x)*3)
	path.add_point(Vector2(57,110))
	var laps := 0
	while _seconds()<600:
		if await _drive(path,600):
			laps += 1
			print("Roam lap ",laps," at ",_seconds())
			if laps == 1:
				path.remove_point(0)
				path.remove_point(0)
	_end()
	await _cleanup()
	if laps<3:
		push_error("Insufficient free roam distance")
		quit(1)
		return
	print("DISTRICT_RUN_OK")
	quit()

func _cleanup() -> void:
	main.queue_free()
	await process_frame
	await process_frame
	for suffix in ["",".bak",".tmp",".v1"]:
		if FileAccess.file_exists(slot+suffix):
			DirAccess.remove_absolute(slot+suffix)

func _scene() -> void:
	if is_instance_valid(main):
		await _cleanup()
	main = (load("res://Main.tscn") as PackedScene).instantiate()
	main.get_node("BeforeKickoff").slot = slot
	root.add_child(main)
	# The unattended driver owns input. Ignore desktop focus changes here only.
	var controls := main.get_node("Session/GameInput")
	controls.process_mode = Node.PROCESS_MODE_DISABLED
	controls.set("pause_on_focus_loss",false)
	car = main.get_node("World/Hatchback")
	player = main.get_node("World/Player")
	transfer = main.get_node("Transfer")
	for i in 30:
		await physics_frame

func _seconds() -> float:
	return (Time.get_ticks_usec()-start)/1000000.0

func _begin(section: String) -> void:
	samples.clear()
	last = Time.get_ticks_usec()
	start = last
	label = section
	print("Begin ",section)

func _sample() -> void:
	if label == "":
		return
	var now := Time.get_ticks_usec()
	var ms := (now-last)/1000.0
	last = now
	samples.append(ms)
	report.store_line("%s,%d,%.3f,%s" % [label,(now-start)/1000,ms,stage])
	if ms>=100:
		print("Hitch ",label," ",ms," ms ",player.position)
	if samples.size()%900==0:
		report.flush()
		print(label," elapsed ",_seconds()," position ",player.position)

func _end() -> void:
	if samples.size()<100:
		push_error("No usable rendered sample")
		quit(1)
		return
	samples.sort()
	print(label," frames=",samples.size()," p95=",samples[ceili(samples.size()*0.95)-1]," max=",samples.back()," stalls=",samples.size()-samples.bsearch(100.0))
	label = ""
	report.flush()

func _playtest() -> bool:
	var job = main.get_node("BeforeKickoff")
	main.get_node("CameraRig").rotation.y = PI/2
	stage = "dispatch"
	for point in [Vector2(43,80),Vector2(43,75),Vector2(46.3,85.21)]:
		if not await _walk([point]):
			return false
		if point.x == 43:
			transfer.request()
			await physics_frame
	if job.step != 2:
		return false
	print("Accepted and collected ball")
	await _trip()
	var parked := car.position
	if job.step != 4 or transfer.seated:
		return false
	transfer.request()
	await physics_frame
	if job.step != 5 or job.ksh != 500 or job.reputation != 10:
		return false
	stage = "return"
	if not await _walk([Vector2(280,224),Vector2(297,224),Vector2(297,250),Vector2(305,250),Vector2(305,252),Vector2(308,252)]):
		return false
	if parked.distance_to(car.position)>0.1:
		return false
	await _enter()
	if not transfer.seated or not job.checkpoint():
		return false
	print("Delivered once and re-entered the same parked car")
	main.queue_free()
	await process_frame
	await process_frame
	await _scene()
	job = main.get_node("BeforeKickoff")
	stage = "reload"
	return transfer.seated and job.step == 5 and job.paid and job.ksh == 500 and job.reputation == 10 and car.position.distance_to(parked)<0.2

func _enter() -> void:
	transfer.request()
	for i in 6:
		await physics_frame
	if not transfer.seated:
		push_error("Entry failed")
		quit(1)

func _trip() -> void:
	var first_tick := Engine.get_physics_frames()
	stage = "garage"
	await _enter()
	var path := Curve2D.new()
	for point in [Vector2(48,85),Vector2(48,94),Vector2(57,110),Vector2(57,281),Vector2(59,294),Vector2(66,303),Vector2(76,307),Vector2(84,308),Vector2(306,308),Vector2(319,306),Vector2(328,299),Vector2(332,290),Vector2(333,281),Vector2(333,266),Vector2(328,256),Vector2(319,250),Vector2(305,250)]:
		path.add_point(point)
	await _drive(path,0)
	car.call("park")
	for i in 100:
		await physics_frame
	print("Market stop ",car.position)
	transfer.request()
	for i in 10:
		await physics_frame
	if transfer.seated or car.position.distance_to(Vector3(308,0.62,-250))>5:
		push_error("Parking failed")
		quit(1)
		return
	main.get_node("CameraRig").rotation.y = PI/2
	stage = "market_walk"
	if not await _walk([Vector2(305,250),Vector2(297,250),Vector2(297,224),Vector2(280,224),Vector2(270,210)]):
		quit(1)
		return
	stage = "pitch"
	print("Pitch ",player.position," simulated seconds ",(Engine.get_physics_frames()-first_tick)/60.0," seconds ",_seconds() if label != "" else Time.get_ticks_msec()/1000.0)

func _walk(points: Array) -> bool:
	for goal in points:
		for i in 500:
			var diff := Vector2(goal.x-player.position.x,-goal.y-player.position.z)
			if diff.length()<0.35:
				break
			player.call("take_input",diff.rotated(PI/2).normalized(),true,false)
			await physics_frame
		if player.position.distance_to(Vector3(goal.x,player.position.y,-goal.y))>0.6:
			push_error("Walk blocked at %s" % player.position)
			return false
	return true

func _drive(path: Curve2D,limit: int) -> bool:
	var length := path.get_baked_length()
	var progress := 0.0
	for i in 12000:
		if limit>0 and _seconds()>=limit:
			return false
		var p := Vector2(car.position.x,-car.position.z)
		stage = "west" if p.x<100 else ("bridge" if p.y>295 else ("market" if p.y>200 else "south"))
		var nearest := path.get_closest_offset(p)
		if nearest<progress+15:
			progress = maxf(nearest,progress)
		if progress>=length-4:
			return true
		var goal := path.sample_baked(minf(progress+7,length))
		var heading := Vector2(-car.global_basis.z.x,car.global_basis.z.z)
		var error := heading.angle_to(goal-p)
		var speed := 8.5 if length-progress>17 else 4.0
		car.call("drive",clampf(-error*2.6,-1,1),clampf((speed-car.linear_velocity.length())*0.7,-1,1),false)
		await physics_frame
	push_error("Drive stalled at %s" % car.position)
	quit(1)
	return false

func _reload() -> void:
	main.queue_free()
	await process_frame
	await process_frame
	await _scene()

func _key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)
		await physics_frame
		await physics_frame

func _night_test() -> bool:
	var job = main.get_node("BeforeKickoff")
	var story = job.story
	stage = "legacy migration"
	var data: Dictionary = job._snapshot()
	for key in ["parts","damage","night_stage","crew","race_ms","race_rank"]:
		data.erase(key)
	data.schema = 1
	data.ksh = 510
	data.reputation = 7
	data.passing_best = 4
	data.relay_ms = 32100
	var legacy := FileAccess.open(slot,FileAccess.WRITE)
	legacy.store_string(JSON.stringify(data))
	legacy.close()
	await _reload()
	job = main.get_node("BeforeKickoff")
	story = job.story
	if job.ksh!=510 or job.reputation!=7 or job.events.passing_best!=4 or job.events.relay_ms!=32100 or not FileAccess.file_exists(slot+".v1"):
		return false
	stage = "shop"
	await _key(KEY_G)
	if not story.menu or not story.garage.visible:
		return false
	for expected in [1,2,0]:
		await _key(KEY_2)
		if story.crew!=expected:
			return false
	await _key(KEY_4)
	await _key(KEY_4)
	await _key(KEY_5)
	if car.get("upgrades")!=1 or job.ksh!=160:
		return false
	await _key(KEY_1)
	if story.stage!=1 or story.menu:
		return false
	await _enter()
	var approach := Curve2D.new()
	for p in [Vector2(48,85),Vector2(48,94),Vector2(57,110),Vector2(57,160)]:
		approach.add_point(p)
	await _drive(approach,0)
	car.call("park")
	for i in 270:
		await physics_frame
		if story.stage==2 and story.countdown<=0:
			break
	print("Grid ",car.position," stage ",story.stage)
	if story.stage!=2 or story.drivers.size()!=2:
		return false
	stage = "race"
	for i in 3600:
		await physics_frame
		if story.drivers[0].finished and story.drivers[1].finished:
			break
	for rival in story.drivers:
		print("Rival ",rival.crew," pos ",rival.body.position," time ",rival.time)
		if not rival.finished:
			print("Blocked ",rival.body.linear_velocity," yaw ",rival.body.rotation," pass ",rival.pass_timer)
			for b in job.district.get_node("StreetLife").buses:
				print(b.body.position)
			return false
	await _key(KEY_T)
	if story.countdown<=0:
		return false
	for i in 185:
		await physics_frame
	var path := Curve2D.new()
	for p in [Vector2(57,160),Vector2(57,281),Vector2(59,294),Vector2(66,303),Vector2(76,307),Vector2(84,308),Vector2(231,308)]:
		path.add_point(p)
	await _drive(path,0)
	car.call("park")
	for i in 30:
		await physics_frame
	print("Race finish ",car.position," stage ",story.stage," time ",story.best)
	if story.stage!=3 or not story.night.blackout or story.best<=0:
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	story = job.story
	stage = "chase reload"
	if story.stage!=3 or not transfer.seated or car.get("upgrades")!=1:
		return false
	story.drivers[0].place(car.position+Vector3.LEFT*5,-PI/2)
	story.caught = 4.99
	await physics_frame
	await physics_frame
	if not story.message.begins_with("Caught"):
		return false
	var run := Curve2D.new()
	for p in [Vector2(225,308),Vector2(306,308),Vector2(319,306),Vector2(328,299),Vector2(332,290),Vector2(333,281),Vector2(333,266),Vector2(328,256),Vector2(319,250),Vector2(305,250)]:
		run.add_point(p)
	await _drive(run,0)
	car.call("park")
	for i in 90:
		await physics_frame
	print("Soko ",car.position," lost ",story.lost," market ",story.market)
	if not story.market:
		return false
	transfer.request()
	for i in 10:
		await physics_frame
	main.get_node("CameraRig").rotation.y = PI/2
	stage = "escape"
	if not await _walk([Vector2(305,250),Vector2(297,250),Vector2(297,240),Vector2(297,225),Vector2(289,224)]):
		return false
	for i in 1500:
		await physics_frame
		if story.stage==4:
			break
	print("Cover ",player.position," lost ",story.lost," stage ",story.stage)
	if story.stage!=4:
		return false
	stage = "re-enter"
	if not await _walk([Vector2(297,224),Vector2(297,250),Vector2(305,250),Vector2(305,252),Vector2(308,252)]):
		return false
	print('Door ',player.position,' car ',car.position,' speed ',car.linear_velocity)
	await _enter()
	stage = "return"
	await _key(KEY_T)
	for i in 15:
		await physics_frame
	var home := Curve2D.new()
	for point in [Vector2(308,250),Vector2(320,250),Vector2(329,244),Vector2(333,233),Vector2(333,94),Vector2(331,82),Vector2(320,70),Vector2(306,67),Vector2(84,67),Vector2(65,71),Vector2(50,78),Vector2(48,85)]:
		home.add_point(point)
	await _drive(home,0)
	car.call("park")
	for i in 120:
		await physics_frame
	print('Home ',car.position, ' ',story.stage,' ',job.ksh,' ',story.message)
	if not story.paid or job.ksh!=1160 or job.reputation!=32 or story.night.blackout:
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	print("Reload ",job.ksh," rep ",job.reputation," best ",job.story.best)
	if not job.story.paid or job.story.best<=0 or job.ksh!=1160 or job.reputation!=32:
		return false
	stage = "garage upgrades and shared rewards"
	car.call("configure",40,1)
	job.story.shop(3)
	job.story.shop(5)
	job.story.shop(6)
	job.story.shop(7)
	if job.ksh!=380 or car.get("damage")!=0 or car.get("upgrades")!=15:
		return false
	job._advance(5)
	await _reload()
	job = main.get_node("BeforeKickoff")
	return job.paid and job.story.paid and job.ksh==880 and job.reputation==42 and car.get("upgrades")==15

