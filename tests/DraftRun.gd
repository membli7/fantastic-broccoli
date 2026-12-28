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
	return w.result=="RACE LOST" and "Photo finish" in w.summary and job.ksh==150 and race.times[0]==27006

func _photo(player_first: bool) -> void:
	w.countdown = 0
	w.time = 27
	race.gate = 2
	race.rival_gate = 2
	race.police_live = true
	var z: float = -race.GRID[0]-race.LENGTH[0]
	var first = car if player_first else front
	var second = front if player_first else car
	# First crosses 1/3 of the way through the tick, second at 4/9.
	for step in 2:
		first.position = Vector3(53,0.64,z+(0.2 if step==0 else -0.4))
		second.position = Vector3(57,0.64,z+(0.4 if step==0 else -0.5))
		race.tick(w,DT)
		if step==0:
			w.time += DT
