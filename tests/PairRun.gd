extends "res://tests/LaunchRun.gd"

func _shortcut() -> void:
	if role=="a":
		for down in [true,false]:
			var event := InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_DPAD_RIGHT
			event.pressed = down
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		for i in 5:
			await physics_frame
	else:
		await _tap(KEY_Z)

func _drive_heat() -> bool:
	stage = "offline shortcut ignored"
	await _key(KEY_Z)
	if w.busy() or w.grid_action()!="" or (touch and pad.buttons.has(KEY_Z)):
		return false
	if role=="host":
		if not await _connect_lan(0):
			return false
		await _shortcut()
		if not w.launch or net.grid.ready_count!=1 or w.grid_action()!="":
			return false
		if not await _wait(func(): return net.riders.size()==2,"two late arrivals"):
			return false
	else:
		await create_timer(1.0).timeout
		if not await _connect_lan(2):
			return false
		if not await _wait(func(): return "1 ready" in job.objective.text,"late invitation"):
			return false
		if w.grid_action()!="queue" or w.busy():
			return false
	if role=="a":
		await create_timer(0.5).timeout
		await _shortcut()
		if not w.launch or w.grid_action()!="":
			return false
	elif role=="host":
		if not await _wait(func(): return w.grid_action()=="pair","manual pair available"):
			return false
		await create_timer(0.4).timeout
		if net.grid.live() or not "Start pair" in w.launch.line:
			return false
		await _shortcut()
	else:
		if not await _wait(func(): return net.grid.ready_count==2,"both rivals waiting"):
			return false
		net.grid.start_pair()
		if net.grid.live():
			return false
	if not await _wait(func(): return net.grid.live(),"heat one"):
		return false
	var grid = net.grid
	if grid.lanes.size()!=2 or grid.ready_count!=0 or grid.lanes.has(net.peer.get_unique_id())!=(role!="b"):
		return false
	if role=="b":
		await create_timer(0.5).timeout
		if w.busy() or transfer.seated or pad.buttons.has(KEY_Z) or not "race in progress" in job.objective.text:
			return false
		# Free roam remains playable while the two racers run.
		await _tap(KEY_E)
		await create_timer(0.4).timeout
		if not transfer.seated or car.freeze:
			return false
		await _tap(KEY_E)
	else:
		_gas(true)
	var saw_split := false
	for i in 2200:
		await physics_frame
		if not grid.live():
			break
		if "200 m" in grid.standings():
			saw_split = true
	if role!="b":
		_gas(false)
	if grid.live() or grid.times.has(grid.DNF) or grid.times.size()!=2:
		return false
	if not saw_split or not _sector_table():
		return false
	print(role," classification ",grid.times)
	if role=="b":
		if w.busy() or transfer.seated or w.launch_best or job.ksh or job.reputation:
			return false
		if not await _wait(func(): return pad.buttons.has(KEY_Z),"touch queue restored"):
			return false
		transfer.controls._pause(true)
		var panel = main.get_node("DriveSettings").convoy
		panel.show()
		await process_frame
		if not "Final" in panel.grid_line.text or not grid.standings() in panel.grid_line.text:
			return false
		print("Spectator ",panel.grid_line.text)
		transfer.controls._pause(false)
		await process_frame
		await _shortcut()
	else:
		if w.result!="FINISH" or w.launch_best!=grid.times[w.launch.lane-1]:
			return false
		if not await _wait(func(): return grid.ready_count==1,"third driver queues"):
			return false
		await _tap(KEY_T)
	if not await _wait(func(): return grid.heat==2 and w.launch and w.launch.lane>0,"full rematch"):
		return false
	if grid.lanes.size()!=3 or grid.times!=[0,0,0] or not _clean_grid():
		return false
	await create_timer(0.5).timeout
	await _tap(KEY_Q)
	if not await _wait(func(): return not grid.live(),"withdrawals"):
		return false
	await create_timer(0.4).timeout
	return grid.times.count(grid.DNF)==3 and not w.busy() and not w.traffic.course_closed
