extends "res://tests/DistrictRun.gd"

var job
var w
var race
var front
const DT := 1.0/60

func _initialize() -> void:
	slot = "user://draft-%d.json" % OS.get_process_id()
	await _scene()
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	race = w.race
	job.drive_audio.setup()
	var ok := await _test_draft()
	if not ok:
		push_error("Draft failed at "+stage)
	await _cleanup()
	var end := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<end:
		await process_frame
	if ok:
		print("DRAFT_OK")
	quit(0 if ok else 1)

# Matched coast tests with live physics. Only the lateral separation changes.
func _coast(offset: float) -> Vector2:
	job.events._place_car(Vector3(57.5-offset,0.64,-500),0,false)
	front.global_transform = Transform3D(Basis.IDENTITY,Vector3(57.5,0.64,-514))
	front.freeze = false
	for body in [car,front]:
		body.linear_velocity = Vector3.FORWARD*55
		body.angular_velocity = Vector3.ZERO
		body.prior = body.linear_velocity
		body.gearbox.gear = 4
		body.gearbox.shift_time = 0.0
		body.drive(0,0,false)
	for i in 120:
		await physics_frame
	return Vector2(car.forward_speed(),job.drive_audio.wind.volume_linear)

func _test_draft() -> bool:
	stage = "setup"
	await _key(KEY_U)
	await _key(KEY_ENTER)
	if w.index!=10 or race.racers.size()!=2:
		return false
	job.police.life.set_physics_process(false)
	job.police.set_physics_process(false)
	front = race.rival.body
	w.countdown = 0
	await physics_frame
	stage = "rival approaching in right mirror"
	job.hud.traffic_view(0)
	job.events._place_car(Vector3(52.5,0.64,-700),0,false)
	car.linear_velocity = Vector3.FORWARD*35
	front.position = Vector3(57.5,0.64,-660)
	front.linear_velocity = Vector3.FORWARD*55
	var mirror = job.hud.mirror
	mirror._process(DT)
	print("Rival mirror visible ",mirror.visible," right ",mirror.right)
	if not mirror.visible or not mirror.right or mirror.sides.label(1)!="R 1.5 s":
		return false
	stage = "rival draws alongside then clears"
	front.position.z = -694
	mirror._process(DT)
	if mirror.sides.label(1)!="RIGHT !":
		return false
	front.position.z = -707
	mirror._process(DT)
	if mirror.right:
		return false
	stage = "matched coast"
	var clean := await _coast(3.0)
	if car.drag_cut!=0:
		return false
	var wake := await _coast(0.0)
	print("Coast m/s and wind gain, clear ",clean," draft ",wake," drag cut ",car.drag_cut)
	if wake.x-clean.x<0.20 or wake.y>=clean.y*0.8 or car.drag_cut<0.25 or car.drag_cut>race.DRAG_CUT:
		return false
	stage = "brake and closing warning"
	car.drive(0,-1,false)
	race._draft(car,DT)
	if car.drag_cut!=0:
		return false
	car.drive(0,0,false)
	front.linear_velocity = Vector3.FORWARD*30
	race._draft(car,DT)
	if car.drag_cut!=0 or not race.closing:
		return false
	stage = "reversed course and AI parity"
	for dir in [1,-1]:
		race.direction = dir
		for body in [car,front]:
			body.rotation = Vector3.UP*(PI if dir==-1 else 0)
			body.linear_velocity = Vector3.FORWARD*50*dir
			body.drive(0,0,false)
		for follower in [car,front]:
			var leader = front if follower==car else car
			leader.position = follower.position+Vector3.FORWARD*17*dir
			race._draft(follower,0.5)
			if not is_equal_approx(follower.drag_cut,race.DRAG_CUT):
				return false
			leader.position.x += 3
			race._draft(follower,0.5)
			if follower.drag_cut!=0:
				return false
			leader.position.x -= 3
			leader.position.z += 10*dir
			race._draft(follower,0.5)
			if follower.drag_cut!=0:
				return false
			leader.position.z -= 10*dir
			leader.rotation.y += PI
			race._draft(follower,0.5)
			if follower.drag_cut!=0:
				return false
			leader.rotation.y -= PI
	stage = "first across despite shorter overshoot"
	race.direction = 1
	car.drag_cut = race.DRAG_CUT
	_photo(true)
	print(w.result," ",w.summary)
	if race.gate_winners!=[0,1,0] or race.gate_times.back()!=27006:
		return false
	if w.result!="RACE WON" or not "Photo finish 1.9 ms" in w.summary or race.times[0]!=27006:
		return false
	if car.drag_cut!=0 or not race.racers.is_empty() or job.ksh!=150:
		return false
	stage = "rival first despite shorter overshoot"
	await _key(KEY_B)
	await _key(KEY_ENTER)
	front = race.rival.body
	_photo(false)
	print(w.result," ",w.summary)
	if w.result!="RACE LOST" or not "Photo finish" in w.summary or job.ksh!=150 or race.times[0]!=27006:
		return false
	if race.gate_winners!=[1,0,1] or race.gate_times.back()!=27006:
		return false
	stage = "crew edge crossings"
	await _key(KEY_B)
	await _key(KEY_4)
	await _key(KEY_1)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	return _crew_edge()

func _crew_edge() -> bool:
	if race.racers.size()!=4:
		return false
	w.countdown = 0
	race.police_live = true
	var z: float = -race.GRID[0]-race.split(0)
	for step in 2:
		# Rival cuts in too late at the right edge. Zuri clears the left before drifting out.
		race.rival.body.position = Vector3(60.02 if step==0 else 59.99,0.64,z+(0.2 if step==0 else -0.6))
		race.league.mate.body.position = Vector3(50.02 if step==0 else 49.99,0.64,z+(0.2 if step==0 else -0.4))
		w.time = 10+step*DT
		race.tick(w,DT)
	if race.gate_winners!=[2] or race.gate_times!=[10006] or race.league.mate_points!=1:
		return false
	# The rival wing takes split two as the player clears split one.
	car.position = Vector3(53,0.64,z)
	race.league.wing.body.position = Vector3(57,0.64,-race.GRID[0]-race.split(1))
	w.time = 19
	race.tick(w,DT)
	car.position.z = -race.GRID[0]-race.split(1)
	race.league.mate.body.position = Vector3(53,0.64,-race.GRID[0]-race.split(2))
	w.time = 26
	race.tick(w,DT)
	if w.result!="" or race.gate_winners!=[2,3,2] or race.league.team_points!=2:
		return false
	car.position.z = -race.GRID[0]-race.split(2)
	w.time = 28
	race.tick(w,DT)
	print("Crew ",race.gate_winners," at ms ",race.gate_times," player ",w.time," ",w.result)
	return w.result=="RACE WON" and race.gate_times==[10006,19000,26000] and w.time==28

func _photo(player_first: bool) -> void:
	w.countdown = 0
	race.police_live = true
	var z: float = -race.GRID[0]-race.LENGTH[0]
	var first = car if player_first else front
	var second = front if player_first else car
	for i in 2:
		w.time = 10+9*i
		var line: float = -race.GRID[0]-race.split(i)
		first.position = Vector3(53,0.64,line)
		second.position = Vector3(57,0.64,line+1 if i==0 else line-1)
		race.tick(w,DT)
		if i==0:
			second.position.z = line
			w.time += DT
			race.tick(w,DT)
	w.time = 27
	# First crosses inside at x=59.99, then drifts out. Second crosses at 4/9.
	for step in 2:
		first.position = Vector3(59.98 if step==0 else 60.01,0.64,z+(0.2 if step==0 else -0.4))
		second.position = Vector3(57,0.64,z+(0.4 if step==0 else -0.5))
		race.tick(w,DT)
		if step==0:
			w.time += DT
