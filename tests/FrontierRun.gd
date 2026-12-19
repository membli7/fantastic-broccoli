extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/frontier-%d.json" % OS.get_process_id()
	await _scene()
	var args := OS.get_cmdline_user_args()
	var ok := false
	if args.is_empty() or args[0]=="--systems":
		ok = await _systems()
	elif args[0]=="--crown":
		ok = await _crown()
	elif args[0]=="--tactics":
		ok = await _tactics()
	else:
		ok = await _mission(int(args[0]),args.size()>1)
	await _cleanup()
	if ok:
		print("FRONTIER_OK")
	else:
		push_error("Frontier failure at "+stage)
	quit(0 if ok else 1)

func _mission(i: int,surge: bool) -> bool:
	var w = main.get_node("BeforeKickoff").jobs
	stage = "Open territory board"
	for key in [KEY_B,KEY_D,KEY_5,KEY_1+i]:
		await _key(key)
	if w.index!=11+i:
		return false
	stage = w.TITLES[w.index]
	for frame in 5600:
		await physics_frame
		if w.result!="":
			break
		if not w.running():
			continue
		var x: float = w.frontier.X[i]
		var speed := 68.0
		var north := -car.position.z
		var coast := false
		match i:
			0:
				var stop := 780 if w.phase==0 else 1210
				speed = clampf((stop-north)*0.55,0,20)
			1:
				speed = [26.0,41.0,30.0][w.phase]
			2:
				speed = 45.0
				x = move_toward(car.position.x,w.frontier.lane(w.phase),1.5)
			3:
				x = 325.0
				if north>3110 and north<3270:
					x += 0.9 if surge else -0.9
				coast = w.phase==2 and not surge
		var steer := (x-car.position.x)*0.024-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
		car.drive(steer,0.0 if coast else clampf((speed-car.forward_speed())*0.4,-1,1),false,speed>=60 and not coast)
		if frame%600==0:
			print(car.position," ",w.goal," ",w.meter)
	print(stage," ",w.result," ",w.summary," ",car.position)
	if w.result!="JOB COMPLETE" or w.frontier.held!=(1<<i) or w.job.ksh!=w.PAY[w.index]+(350 if surge else 0):
		return false
	await _reload()
	var job = main.get_node("BeforeKickoff")
	return job.jobs.frontier.held==(1<<i) and job.jobs.frontier.scores[i]>0 and job.reputation==15

func _systems() -> bool:
	var job = main.get_node("BeforeKickoff")
	var w = job.jobs
	stage = "Kit pricing and rollback"
	job.ksh = 3000
	await _key(KEY_V)
	await _key(KEY_6)
	job.store.locked = true
	car.workshop.install(job)
	job.store.locked = false
	if job.ksh!=3000 or car.workshop.kits[0]!=0 or car.workshop.unlocked[0]!=0:
		return false
	await _key(KEY_ENTER)
	if job.ksh!=2450 or car.workshop.kits[0]!=1:
		return false
	await _key(KEY_6)
	await _key(KEY_ENTER)
	car.hit_tyres(3)
	if car.puncture!=3:
		return false
	await _key(KEY_6)
	await _key(KEY_ENTER)
	car.take_impact(20)
	if car.damage!=14 or job.ksh!=900:
		return false
	for key in [KEY_6,KEY_6,KEY_ENTER,KEY_B]:
		await _key(key)
	await _reload()
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	if job.ksh!=900 or car.workshop.kits[0]!=1 or car.workshop.unlocked[0]!=14:
		return false
	stage = "Capture, dispute, defend, lose and rollback"
	var f = w.frontier
	for mission in [11,12]:
		w._start(mission)
		w.countdown = 0
		w._finish(true,"Test")
		w._leave()
	if f.held!=3 or f.dispute!=0 or f.remaining!=2 or f.bonus()!=50:
		return false
	var before: Dictionary = f.record()
	w._start(11)
	job.store.locked = true
	f.settle(w,100)
	job.store.locked = false
	if before!=f.record():
		return false
	var cash: int = job.ksh
	w.countdown = 0
	w._finish(true,"Defend")
	w._leave()
	if f.dispute!=-1 or f.bonus()!=100 or job.ksh!=cash+850:
		return false
	for mission in [13,14,14]:
		w._start(mission)
		w.countdown = 0
		w._finish(true,"Test")
		w._leave()
	if f.dispute!=-1 or f.held!=14:
		return false
	var snapshot: Dictionary = job._snapshot()
	snapshot.frontier.dispute = 7
	if job.store._valid(snapshot):
		return false
	await _reload()
	return main.get_node("BeforeKickoff").jobs.frontier.held==14

func _crown() -> bool:
	var w = main.get_node("BeforeKickoff").jobs
	stage = "Crown unlock"
	for key in [KEY_B,KEY_D,KEY_5,KEY_6]:
		await _key(key)
	if w.index!=-1:
		return false
	w.frontier.held = 15
	await _key(KEY_6)
	if w.index!=15:
		return false
	stage = "Full circuit"
	var lane: Curve2D = w.job.police.highway.lanes[0]
	for frame in 15700:
		await physics_frame
		if w.result!="":
			break
		if not w.running():
			continue
		var point := Vector2(car.position.x,-car.position.z)
		var progress := lane.get_closest_offset(point)
		var goal := lane.sample_baked(progress+15)
		var tangent := lane.sample_baked(progress+14).direction_to(goal)
		goal += Vector2(-tangent.y,tangent.x)*0.5
		var forward := Vector2(-car.basis.z.x,car.basis.z.z)
		var error := forward.angle_to(goal-point)
		var target := 21.0 if point.y>4360 else 44.0
		car.drive(clampf(-error*3,-1,1),clampf((target-car.linear_velocity.length())*0.85,-1,1),false)
		if frame%1800==0:
			print(point," ",w.goal)
	print(w.result," ",w.summary)
	if w.frontier.crown_ms<=0 or w.job.ksh<1500:
		return false
	await _reload()
	return main.get_node("BeforeKickoff").jobs.frontier.crown_ms>0

func _tactics() -> bool:
	var job = main.get_node("BeforeKickoff")
	var w = job.jobs
	var league = w.race.league
	league.roster = 7
	for id in 3:
		stage = "Crew ability "+str(id)
		league.partner = id
		w._start(10)
		car.nitro = 0
		car.hit_tyres(3)
		league.mate.body.position = car.position+Vector3.BACK*100
		league.call_boost(w)
		if league.used!=(id==2):
			return false
		league.mate.body.position = car.position+Vector3.BACK*12
		league.call_boost(w)
		if car.nitro!=1 or not league.used or (car.flat_mask==0)!=(id==1):
			return false
		if league.boost_time!=(5 if id==0 else 3):
			return false
		car.nitro = 0
		league.call_boost(w)
		if car.nitro!=0:
			return false
		w._leave()
		await physics_frame
	await _reload()
	await _enter()
	job = main.get_node("BeforeKickoff")
	var police = job.police
	var marker := Node3D.new()
	main.add_child(marker)
	for direction in [1,-1]:
		stage = "Outer lane roadblock "+str(direction)
		var x: float = 60-7.5*direction
		var point := Vector2(x,1200)
		if not police._spawn(police.highway.lane_at(point),point,150,true):
			return false
		marker.position = Vector3(x,0,-1200)
		if absf(police.roadblock.body.position.x-x)>0.4 or not police._block_warning(marker).contains("Move RIGHT"):
			return false
		marker.position.x += 5*direction
		if not police._block_warning(marker).contains("Hold lane"):
			return false
		police._reset()
		await physics_frame
	marker.free()
	stage = "Air sweep, reacquisition and bridge lockout"
	job.events._place_car(Vector3(55,0.64,-840),0,false)
	var air = police.AirPatrol.new()
	air.launch(police)
	air.tick(0.1,car,true)
	if not air.tracking:
		return false
	for i in 30:
		air.tick(1.0/60,car,false)
	if air.tracking or absf(air.aim.x-55)<3:
		return false
	for i in 90:
		air.tick(1.0/60,car,true)
	if not air.tracking:
		return false
	car.position.z = -1091
	air.tick(0.1,car,true)
	car.position.z = -840
	air.tick(0.1,car,true)
	if air.tracking or not air.under_cover:
		return false
	air.queue_free()
	stage = "Open challenge payout"
	var at := Vector2(55,1200)
	var lane = police.highway.lane_at(at)
	police._dispatch(police.OPEN,lane,at)
	if not police._spawn(lane,at,65,false):
		return false
	var cash: int = job.ksh
	police.escape_progress = 0.999
	police._chase(0.1)
	return job.ksh==cash+300 and police.patrols.is_empty()
