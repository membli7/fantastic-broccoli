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
	await _trip()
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
	for suffix in ["",".bak",".tmp"]:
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
	print("Pitch ",player.position," seconds ",_seconds() if label != "" else Time.get_ticks_msec()/1000.0)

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
