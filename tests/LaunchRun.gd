extends "res://tests/ConvoyRun.gd"

var job
var tones := []
var w
var pad
var touch := "--touch" in OS.get_cmdline_user_args()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0] if args.size()>0 and args[0] in ["host","a","b"] else "solo"
	slot = "user://launch-%d.json" % OS.get_process_id()
	await _scene()
	_bind()
	var ok := await _drive_heat()
	if not ok:
		push_error("%s failed at %s   %s   %s   %s" % [role,stage,w.result,w.summary,net.grid.times])
	paused = false
	Input.action_release("move_forward")
	await _cleanup()
	if ok:
		print("CONVOY_OK ",role)
	quit(0 if ok else 1)

func _bind() -> void:
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	net = job.convoy
	pad = main.find_child("TouchDrive",true,false)
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS

func _tap(key: int) -> void:
	if touch:
		_pedal_touch(pad,key,true)
		_pedal_touch(pad,key,false)
		for i in 5:
			await physics_frame
	else:
		await _key(key)

func _gas(down: bool) -> void:
	if touch:
		_pedal_touch(pad,KEY_W,down)
	elif down:
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")

func _drive_heat() -> bool:
	job.drive_audio.setup()
	job.drive_audio.sounded.connect(func(kind): tones.append(kind))
	var online := role!="solo"
	var peers := 1 if OS.get_environment("CONVOY_LAUNCH")=="duo" else 2
	if online and not await _connect_lan(peers):
		return false
	stage = "launch board"
	if role=="b":
		await create_timer(0.8).timeout
	await _tap(KEY_B)
	if not w.menu or w.page!=0:
		return false
	await _tap(KEY_6)
	if not w.launch or not car.freeze or not transfer.seated or not w.traffic.course_closed:
		return false
	stage = "locked grid"
	if online:
		if not await _wait(func(): return w.launch.lane!=0,"assigned lane"):
			return false
		if net.grid.lanes.size()!=peers+1 or net.grid.heat!=1:
			return false
		await create_timer(0.7).timeout
		if not _both_driving(peers):
			return false
		for rider in net.riders.values():
			if absf(rider.target.origin.x-car.position.x)<5:
				return false
	else:
		var left: float = w.countdown
		transfer.controls._pause(true)
		for i in 8:
			await process_frame
		if w.countdown!=left:
			return false
		transfer.controls._pause(false)
		await process_frame
	if w.launch.strips.position.x!=car.position.x or w.launch.strips.multimesh.instance_count!=100:
		return false
	print(role," lane ",w.launch.lane,"  ",car.position)
	if role!="a":
		_gas(true)
	for i in 300:
		await physics_frame
		if w.running():
			break
		if not car.freeze or car.position.z!= -500:
			return false
	if not w.running() or car.freeze:
		return false
	stage = "audible countdown"
	print(role," start tones ",tones)
	if tones!=[0,0,0,1]:
		return false
	stage = "standing start"
	for i in 1800:
		if role=="a" and i==45:
			_gas(true)
		await physics_frame
		if w.result:
			break
		if not w.traffic.fleet.is_empty() or not job.police.patrols.is_empty():
			return false
	if not touch:
		_gas(false)
	if w.result!="FINISH" or w.launch_best<9000 or w.launch_best>23000 or w.launch.split>=w.launch_best or not w.launch.split or not car.freeze:
		return false
	var best: int = w.launch_best
	if online:
		if not await _wait(func(): return not net.grid.live() and "Final" in w.summary,"final standings"):
			return false
		if net.grid.times.has(net.grid.DNF) or net.grid.times[w.launch.lane-1]!=best:
			return false
		print(role," classification ",net.grid.times)
	print(role," ",w.summary)
	if job.ksh or job.reputation or job.sprint.best_ms:
		return false
	stage = "rematch"
	await _tap(KEY_T)
	if w.result or not w.launch or not car.freeze:
		return false
	if online:
		if not await _wait(func(): return net.grid.heat==2 and w.launch.lane>0,"second grid"):
			return false
		if role=="b":
			await create_timer(0.6).timeout
			await _tap(KEY_Q)
			await create_timer(1.0).timeout
			net.leave()
		elif not await _wait(func(): return net.grid.times.has(net.grid.DNF),"withdrawal"):
			return false
		if role=="host":
			await create_timer(0.4).timeout
			net.leave()
		if role!="b":
			if not await _wait(func(): return w.result=="DID NOT FINISH","host loss"):
				return false
			await _tap(KEY_Q)
	else:
		for i in 200:
			await physics_frame
			if w.running():
				break
		car.position.x += 3.1
		for i in 4:
			await physics_frame
		if w.result!="DID NOT FINISH" or w.launch_best!=best:
			return false
		stage = "faster nitro replay"
		await _tap(KEY_T)
		_gas(true)
		for i in 1400:
			await physics_frame
			if i==420:
				if touch:
					_pedal_touch(pad,KEY_SHIFT,true)
				else:
					Input.action_press("sprint")
			if w.result:
				break
		Input.action_release("sprint")
		if not touch:
			_gas(false)
		print("Nitro ",w.summary)
		if w.result!="FINISH" or w.launch_best>=best or w.launch_best!=w.launch.finish:
			return false
		best = w.launch_best
		await _tap(KEY_Q)
	stage = "garage return"
	if transfer.seated or w.traffic.course_closed or not w.can_open() or w.gates.get_child_count()!=0:
		return false
	await _reload()
	_bind()
	return w.launch_best==best and w.can_open() and not net.peer and not job.ksh and not job.reputation
