extends "res://tests/ConvoyRun.gd"

const Ghost = preload("res://activities/LaunchGhost.gd")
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
	if role=="a" and key in [KEY_B,KEY_6,KEY_T,KEY_Q]:
		var buttons := [JOY_BUTTON_DPAD_UP]
		if key==KEY_6:
			buttons = [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_UP,JOY_BUTTON_A]
		elif key==KEY_T:
			buttons = [JOY_BUTTON_A]
		elif key==KEY_Q:
			buttons = [JOY_BUTTON_BACK]
		for code in buttons:
			for down in [true,false]:
				var event := InputEventJoypadButton.new()
				event.button_index = code
				event.pressed = down
				Input.parse_input_event(event)
				Input.flush_buffered_events()
			await physics_frame
			await physics_frame
		print("Client A pad ",buttons," job ",w.index)
	elif touch:
		_pedal_touch(pad,key,true)
		_pedal_touch(pad,key,false)
		for i in 5:
			await physics_frame
	else:
		await _key(key)

func _gas(down: bool) -> void:
	if touch and pad.one_thumb:
		var finger := InputEventScreenTouch.new()
		finger.index = 1
		finger.position = pad.PAD+Vector2(6,-80)
		finger.pressed = down
		root.push_input(finger,true)
		print(role," touch stick ",transfer.controls.touch_pedal)
	elif touch:
		_pedal_touch(pad,KEY_W,down)
	elif role=="a":
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_TRIGGER_RIGHT
		event.axis_value = 1.0 if down else 0.0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		print("Client A right trigger ",Input.get_action_strength("pad_gas"))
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
	if touch and OS.get_environment("CONVOY_STICK")=="1":
		stage = "one-thumb driving"
		transfer.controls._pause(true)
		if not pad.one_thumb:
			_pedal_touch(pad,pad.STICK_MODE,true)
			_pedal_touch(pad,pad.STICK_MODE,false)
		transfer.controls._pause(false)
		if not pad.one_thumb:
			return false
	# Ensure even drivers who already have a solo record see only LAN rivals.
	var seed := {}
	if online:
		var cm := []
		for i in 101:
			cm.append(i*400)
		seed = Ghost.restore({"ms":10000,"split":5000,"cm":cm})
		w.solo_ghost = seed.duplicate(true)
	stage = "launch board"
	if role=="b":
		await create_timer(0.8).timeout
	await _tap(KEY_B)
	if not w.menu or w.page!=0:
		return false
	await _tap(KEY_6)
	if not w.launch or not car.freeze or not transfer.seated or not w.traffic.course_closed:
		return false
	stage = "ghost isolation"
	if online and w.launch.ghost or not online and (not w.launch.ghost or w.launch.ghost.body):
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
	if w.launch.strips.position.x!=car.position.x or w.launch.strips.multimesh.instance_count!=103:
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
	var saw_rival := false
	var gap := online and OS.get_environment("CONVOY_GAP")=="1"
	var warned := false
	for i in 1800:
		# Suppress host poses mid-run while keeping reliable splits live.
		if gap and role=="host" and i==240:
			net.elapsed = -2.3
		if role=="a" and i==45:
			_gas(true)
		await physics_frame
		if w.result:
			break
		if gap and net.host_delayed and "Waiting for host" in w.goal:
			warned = true
		if online and w.launch.marks.size()>=2 and w.launch.rival_for(w.launch.marks.size()-2)>=0:
			saw_rival = true
		if not w.traffic.fleet.is_empty() or not job.police.patrols.is_empty():
			return false
	if not touch:
		_gas(false)
	if w.result!="FINISH" or w.launch_best<9000 or w.launch_best>23000 or w.launch.split>=w.launch_best or not w.launch.split or not car.freeze:
		return false
	if gap and role!="host":
		stage = "live race survives host pose gap"
		if not warned or net.host_delayed or net.session!=1 or net.status!="Connected":
			return false
		print(role," recovered live race on the original session")
	stage = "local sector timing"
	var run = w.launch
	print(role," A2 marks ",run.marks)
	if run.marks.size()!=5 or run.marks[2]!=run.split or run.marks[4]!=run.finish or run.comparing():
		return false
	for i in 4:
		if run.sector_ms(i)<=0:
			return false
		if i<3 and DisplayServer.get_name()!="headless" and run.strips.multimesh.get_instance_transform(100+i).origin.z!=-100*(i+1):
			return false
	var best: int = w.launch_best
	if online:
		if not await _wait(func(): return not net.grid.live() and "Final" in w.summary,"final standings"):
			return false
		if net.grid.times.has(net.grid.DNF) or net.grid.times[w.launch.lane-1]!=best:
			return false
		stage = "rival sectors"
		if not saw_rival or not _sector_table() or net.grid.marks[run.lane-1]!=run.marks.slice(0,4):
			return false
		for i in 4:
			var rival: int = run.rival_for(i)
			if rival<0 or rival==run.lane-1:
				return false
			var delta: int = run.sector_delta(i,rival)
			if delta!=run.sector_ms(i)-net.grid.sector_ms(rival,i):
				return false
			print(role," sector ",i+1," vs L",rival+1," ms ",delta)
		print(role," classification ",net.grid.times," ",net.grid.verdict())
		var panel = main.get_node("DriveSettings").convoy
		transfer.controls._pause(true)
		panel.show()
		await process_frame
		if panel.keypad[0].visible or panel.watching or not "Final" in panel.grid_line.text:
			return false
		for slot in net.grid.lanes.size():
			if panel.lane_metres(slot)!=400:
				return false
		transfer.controls._pause(false)
	print(role," ",w.summary)
	if job.ksh or job.reputation or job.sprint.best_ms:
		return false
	var original: Dictionary = w.solo_ghost.duplicate(true)
	if online:
		if seed.is_empty() or original!=seed:
			return false
	elif original.get("ms")!=best or original.split!=w.launch.split or original.get("marks")!=run.marks:
		return false
	stage = "rematch"
	await _tap(KEY_T)
	if w.result or not w.launch or not car.freeze:
		return false
	if online:
		if not await _wait(func(): return net.grid.heat==2 and w.launch.lane>0,"second grid"):
			return false
		if not _clean_grid():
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
			if OS.get_environment("CONVOY_PAD")=="1":
				stage = "controller leave from rematch"
				await _pad_tap(JOY_BUTTON_START)
				await _pad_tap(JOY_BUTTON_Y)
				await _pad_tap(JOY_BUTTON_DPAD_UP)
				var panel = main.get_node("DriveSettings").convoy
				if not panel.leave_button.has_focus():
					return false
				await _pad_tap(JOY_BUTTON_A)
				if not await _wait(func(): return panel.keypad[0].visible,"keypad restored after disconnect"):
					return false
				if net.peer or not panel.leave_button.disabled or panel.host_button.disabled:
					return false
				await _pad_tap(JOY_BUTTON_B)
				await _pad_tap(JOY_BUTTON_START)
				print("Host left by controller")
			else:
				net.leave()
		if role!="b":
			if not await _wait(func(): return w.result=="DID NOT FINISH","host loss"):
				return false
			await _tap(KEY_Q)
	else:
		stage = "pace car shape and timing"
		var ghost = w.launch.ghost
		if not ghost.body or ghost.body.get_child_count()!=0 or ghost.body.mesh.get_surface_count()!=1:
			return false
		if ghost.body.position.x-car.position.x<5 or absf(ghost.at(original.split)-200)>0.05 or ghost.at(best)!=400:
			return false
		print("Ghost ",original.cm.size()," samples, ",JSON.stringify(original).length()," bytes, 200 m playback ",ghost.at(original.split))
		for i in 200:
			await physics_frame
			if w.running():
				break
		for i in 120:
			await physics_frame
		if not "behind" in w.goal or ghost.body.position.z>= -501:
			return false
		stage = "pause ghost"
		var before: Vector3 = ghost.body.position
		transfer.controls._pause(true)
		for i in 5:
			await process_frame
		if before!=ghost.body.position:
			return false
		transfer.controls._pause(false)
		car.position.x += 3.1
		for i in 4:
			await physics_frame
		if w.result!="DID NOT FINISH" or w.launch_best!=best or w.solo_ghost!=original:
			return false
		stage = "faster nitro replay"
		await _tap(KEY_T)
		if is_instance_valid(ghost.body):
			return false
		_gas(true)
		var ahead := false
		for i in 1400:
			await physics_frame
			if "ahead" in w.goal and "Split -" in w.goal:
				ahead = true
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
		if not ahead or not "faster" in w.summary or w.solo_ghost.ms!=w.launch_best:
			return false
		stage = "nitro versus first run"
		if not _check_sectors(original) or w.launch.sector_delta(3)>=0:
			return false
		best = w.launch_best
		await _tap(KEY_Q)
	stage = "garage return"
	if transfer.seated or w.traffic.course_closed or not w.can_open() or w.gates.get_child_count()!=0:
		return false
	var saved: Dictionary = w.solo_ghost.duplicate(true)
	await _reload()
	_bind()
	if w.launch_best!=best or not w.can_open() or net.peer or job.ksh or job.reputation or w.solo_ghost!=saved:
		return false
	if online:
		return true
	return await _replay(saved)

func _check_sectors(prior: Dictionary) -> bool:
	if not w.launch.comparing() or w.launch.marks.size()!=5:
		return false
	var total := 0
	var deltas := []
	for i in 4:
		var delta: int = w.launch.sector_delta(i)
		deltas.append(delta)
		total += delta
	print("Sector differences in ms ",deltas)
	return total==w.launch.finish-prior.ms

func _replay(saved: Dictionary) -> bool:
	stage = "slower replay after reload"
	await _tap(KEY_B)
	await _tap(KEY_6)
	if not w.launch.ghost.body or w.launch.ghost.target!=saved:
		return false
	_gas(true)
	for i in 1400:
		await physics_frame
		if w.result:
			break
	if not touch:
		_gas(false)
	print("Reloaded ",w.summary)
	if not "slower" in w.summary or w.solo_ghost!=saved or not _check_sectors(saved):
		return false
	await _tap(KEY_Q)
	stage = "optional replay validation"
	var old := saved.duplicate(true)
	old.erase("marks")
	for bad in [null,{},[0,1,2,3,4],[0,0,saved.split,saved.ms,saved.ms]]:
		var broken := old.duplicate(true)
		broken.marks = bad
		if Ghost.restore(broken)!=old:
			return false
	if Ghost.restore(old)!=old:
		return false
	for bad in [null,{},{"ms":saved.ms,"split":saved.split,"cm":[]},42]:
		if not Ghost.restore(bad).is_empty():
			return false
	for bad in ["invalid",0.5,-105,40001,30000]:
		var corrupt := saved.duplicate(true)
		corrupt.cm[1] = bad
		if not Ghost.restore(corrupt).is_empty():
			return false
	# Simulate a legacy slot with an overall record but no solo samples.
	var legacy: Dictionary = job._snapshot()
	legacy.erase("solo_ghost")
	if not job.store.save(legacy):
		return false
	await _reload()
	_bind()
	if not w.solo_ghost.is_empty() or w.launch_best!=saved.ms:
		return false
	stage = "failed write rollback"
	await _tap(KEY_B)
	await _tap(KEY_6)
	if not w.launch or w.launch.ghost.body:
		return false
	job.store.path = slot+"/missing"
	_gas(true)
	for i in 1400:
		await physics_frame
		if w.result:
			break
	if not touch:
		_gas(false)
	print("Failed write ",w.summary)
	job.store.path = slot
	return "Unsaved" in w.summary and w.solo_ghost.is_empty() and w.launch_best==saved.ms

func _sector_table() -> bool:
	var grid = net.grid
	print(role," splits ",grid.marks)
	if grid.marks.size()!=grid.lanes.size():
		return false
	for slot in grid.lanes.size():
		var sum_ms := 0
		for i in 4:
			var ms: int = grid.sector_ms(slot,i)
			if ms<=0:
				return false
			sum_ms += ms
			var best: int = grid.fastest_rival(slot,i)
			if best<0 or best==slot:
				return false
			for other in grid.lanes.size():
				if other!=slot and grid.sector_ms(other,i)<grid.sector_ms(best,i):
					return false
		if sum_ms!=grid.times[slot]:
			return false
	return true

func _clean_grid() -> bool:
	for row in net.grid.marks:
		if row!=[0,0,0,0]:
			return false
	return true
