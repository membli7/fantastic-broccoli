extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/handling-%d.json" % OS.get_process_id()
	await _scene()
	await _enter()
	var job = main.get_node("BeforeKickoff")
	job.police.set_physics_process(false)
	job.police.life.set_physics_process(false)
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
	var passed := true
	for speed in [14,32,55,70]:
		for pattern in [[6,0],[15,0],[15,15],[27,27]]:
			if not await _measure(job,speed,pattern[0],pattern[1]):
				passed = false
	if not await _pedals(job):
		passed = false
	for speed in [32,55,70]:
		for direction in ["move_right","move_left"]:
			if not await _drift(job,speed,direction):
				passed = false
	await _cleanup()
	print("HANDLING_OK" if passed else "HANDLING_FAILED")
	quit(0 if passed else 1)

func _straight(job, speed: float) -> void:
	job.events._place_car(Vector3(60,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*speed
	transfer.rig.follow(car.get_node("FollowTarget"),car)
	for i in 6:
		await physics_frame

func _measure(job, speed: float, press: int, reverse: int) -> bool:
	await _straight(job,speed)
	var step := 0.0
	var peak := 0.0
	var last_turn := 0.0
	var max_yaw := 0.0
	Input.action_press("move_right")
	for i in 90:
		if i==press:
			Input.action_release("move_right")
			if reverse:
				Input.action_press("move_left")
		if i==press+reverse:
			Input.action_release("move_left")
		await physics_frame
		peak = maxf(peak,absf(car.position.x-60))
		step = maxf(step,absf(car.steering-last_turn))
		last_turn = car.steering
		max_yaw = maxf(max_yaw,absf(car.angular_velocity.y))
	print("%3d km/h %2d/%2d   wheel step %.3f yaw %.2f peak %.2f x %.2f vx %.2f heading %.2f" % [speed*3.6,press,reverse,rad_to_deg(step),max_yaw,peak,car.position.x-60,car.linear_velocity.x,rad_to_deg(car.rotation.y)])
	if speed>=32 and (rad_to_deg(step)>0.75 or max_yaw>0.35):
		return false
	var shift: float = car.position.x-60
	if reverse:
		return shift>0.3 and peak<2.1 and absf(car.linear_velocity.x)<0.3 and absf(car.rotation.y)<0.025
	return absf(shift-(1.05 if press==6 else 2.5))<0.4

func _pedals(job) -> bool:
	await _straight(job,32)
	Input.action_press("move_forward")
	await physics_frame
	var initial: float = car._pedal
	for i in 9:
		await physics_frame
	var full: float = car._pedal
	Input.action_release("move_forward")
	await physics_frame
	var lift: float = car._pedal
	Input.action_press("move_back")
	await physics_frame
	var brake: float = car._pedal
	Input.action_release("move_back")
	print("Pedals ",[initial,full,lift,brake])
	if initial<=0 or initial>=1 or full!=1 or lift!=0 or brake!=-1:
		return false
	Input.action_press("move_left")
	Input.action_press("move_forward")
	await physics_frame
	var active: bool = transfer._steer_input<0 and transfer._throttle>0
	transfer.controls._pause(true)
	Input.action_release("move_left")
	Input.action_release("move_forward")
	transfer.controls._pause(false)
	return active and transfer._steer_input==0 and transfer._throttle==0

func _drift(job, speed: float, direction: String) -> bool:
	await _straight(job,speed)
	Input.action_press(direction)
	Input.action_press("handbrake")
	for i in 16:
		await physics_frame
	var entered: bool = car.drifting
	Input.action_release("handbrake")
	Input.action_release(direction)
	for i in 30:
		await physics_frame
	var slip: float = car.linear_velocity.dot(car.global_basis.x)
	print("Drift ",speed," ",direction," exit slip ",slip," yaw ",car.angular_velocity.y)
	return entered and not car.drifting and absf(slip)<1 and absf(car.angular_velocity.y)<0.2
