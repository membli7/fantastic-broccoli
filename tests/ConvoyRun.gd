extends "res://tests/DistrictRun.gd"

var net
var role: String
var deadline: int

func _initialize() -> void:
	role = OS.get_cmdline_user_args()[0]
	slot = "user://convoy-%d.json" % OS.get_process_id()
	await _scene()
	net = main.get_node("Convoy")
	var ok := await _exercise()
	if not ok:
		push_error("%s failed at %s (%s, %d peers)" % [role,stage,net.status,net.riders.size()])
	await _cleanup()
	if ok:
		print("CONVOY_OK ",role)
	quit(0 if ok else 1)

func _wait(check: Callable,description: String) -> bool:
	stage = description
	deadline = Time.get_ticks_msec()+12000
	while not check.call():
		if Time.get_ticks_msec()>deadline:
			return false
		await process_frame
	print(role," verified ",stage)
	return true

func _both_driving(expected := 2) -> bool:
	if net.riders.size()!=expected:
		return false
	for rider in net.riders.values():
		if not rider.driving or not rider.shell or rider.wheels.size()!=4:
			return false
	return true

func _trim_matches() -> bool:
	if not _both_driving():
		return false
	for rider in net.riders.values():
		var index: int = [10,21,32].find(rider.appearance)
		if index<0 or rider.shell.enamel.get_shader_parameter("livery")!=index+1:
			return false
		if rider.shell.enamel.get_shader_parameter("striped")!=(index==1):
			return false
		var kit = rider.shell.kit
		if kit.get_child_count()!=(3 if index==0 else 4):
			return false
		for part in kit.get_children():
			if part is Light3D:
				return false
		var pool = kit.get_child(0 if index==0 else 1)
		if not pool.mesh is PlaneMesh or pool.mesh.material.get_shader_parameter("tint")!=Color(car.workshop.LIGHTS[index+1]):
			return false
	return true

func _at_meet() -> bool:
	if net.riders.size()!=2:
		return false
	for rider in net.riders.values():
		var index: int = [10,21,32].find(rider.appearance)
		if not rider.visible or index<0 or not rider.position.is_equal_approx(_spot(index)):
			return false
	return true

func _spot(index: int) -> Vector3:
	return Vector3(60,0.64,-1700-index*30)

func _press(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true,false]:
		if role=="b":
			var touch := InputEventScreenTouch.new()
			touch.pressed = down
			touch.position = center
			root.push_input(touch,true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = center
			root.push_input(click,true)
	await process_frame

func _looks_match() -> bool:
	var expected := [1,2,3]
	expected.erase(player.runner.code)
	for rider in net.riders.values():
		expected.erase(rider.runner.code)
	return expected.is_empty() and net.riders.size()==2

func _outfit(index: int) -> bool:
	stage = "change style while connected"
	transfer.controls._pause(true)
	var prefs = main.get_node("DriveSettings")
	var editor = prefs.wardrobe
	editor.path = slot+".look"
	await process_frame
	if role=="b":
		var pad = main.find_child("TouchDrive",true,false)
		for down in [true,false]:
			var touch := InputEventScreenTouch.new()
			touch.position = pad.buttons[-5][0].get_center()
			touch.pressed = down
			root.push_input(touch,true)
	else:
		await _press(prefs.wardrobe_button)
	await process_frame
	if not editor.is_visible_in_tree():
		return false
	await _press(editor.reset_button)
	for step in index+1:
		await _press(editor.next[0])
	await _press(editor.save_button)
	if editor.visible or player.runner.code!=index+1:
		return false
	DirAccess.remove_absolute(editor.path)
	transfer.controls._pause(false)
	if not await _wait(_looks_match,"two distinct remote outfits"):
		return false
	# An out-of-range update or a forged identity cannot replace the model.
	var id: int = net.riders.keys()[0]
	var original: int = net.riders[id].runner.code
	var now := Time.get_ticks_msec()+1000
	net._accept_style(id if net.hosting else 1,id,999999,now)
	net._accept_style(0,id,0,now)
	return net.riders[id].runner.code==original

func _pedal_touch(pad,key: int,down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1 if key==KEY_W else 2
	event.position = pad.buttons[key][0].get_center()
	event.pressed = down
	root.push_input(event,true)

func _sprint(index: int) -> bool:
	var job = main.get_node("BeforeKickoff")
	# Exercise real car physics with distinct entry speeds on an empty test road.
	job.police.life.set_physics_process(false)
	await create_timer(0.4).timeout
	stage = "A1 flying start"
	job.events._place_car(Vector3(55,0.64,-630),0,false)
	car.linear_velocity = Vector3.FORWARD*[64,42,54][index]
	car.drive(0,1,false)
	var manual := role=="b" and OS.get_environment("CONVOY_MANUAL")=="1"
	if manual:
		car.gearbox.change_mode(true,car.forward_speed())
		if car.gearbox.gear!=4:
			return false
		var pad = main.find_child("TouchDrive",true,false)
		pad.layout.clear()
		pad._refresh()
		transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
		_pedal_touch(pad,KEY_W,true)
	for tick in 700:
		await physics_frame
		if manual and tick==180:
			var pad = main.find_child("TouchDrive",true,false)
			_pedal_touch(pad,KEY_L,true)
			_pedal_touch(pad,KEY_L,false)
			if car.gearbox.gear!=5 or not Input.is_action_pressed("move_forward"):
				return false
			print("b shifted M5 to M6 during the timed run")
		if job.sprint.last_ms:
			break
	if manual:
		_pedal_touch(main.find_child("TouchDrive",true,false),KEY_W,false)
		transfer.controls.process_mode = Node.PROCESS_MODE_DISABLED
		if car.gearbox.gear!=5:
			return false
	if job.sprint.last_ms==0 or net.scores.get(net.peer.get_unique_id())!=job.sprint.last_ms:
		return false
	car.park()
	if not await _wait(func(): return net.scores.size()==3,"three Ridge finishes"):
		return false
	stage = "LAN standings"
	var times := []
	for id in net.scores:
		var driver: int = index if id==net.peer.get_unique_id() else [10,21,32].find(net.riders[id].appearance)
		times.append(Vector2i(driver,net.scores[id]))
	times.sort()
	print(role," classification ",times," ",net.standings())
	if not (times[0].y<times[2].y and times[2].y<times[1].y):
		return false
	if not "YOU" in net.standings() or job.objective.size.x>580:
		return false
	# A stranger cannot submit a better score in the name of the host.
	net._accept_score(999,1,3500)
	return net.scores[1]==times[0].y

func _pad_tap(code: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame

func _connect_pad() -> bool:
	var panel = main.get_node("DriveSettings").convoy
	var controls = transfer.controls
	var mode: int = controls.process_mode
	controls.process_mode = Node.PROCESS_MODE_ALWAYS
	stage = "open Night Convoy by controller"
	await _pad_tap(JOY_BUTTON_START)
	await _pad_tap(JOY_BUTTON_Y)
	if not paused or not panel.is_visible_in_tree() or not panel.host_button.has_focus():
		return false
	if not panel.pad_help.visible or not Rect2(0,0,1280,720).encloses(panel.pad_help.get_global_rect()):
		return false
	if role!="host":
		stage = "controller address entry"
		# Host → 3 → 2 → 1. Correct a typo and enter the loopback address.
		for i in 3:
			await _pad_tap(JOY_BUTTON_DPAD_LEFT)
		if not panel.keypad[0].has_focus():
			return false
		await _pad_tap(JOY_BUTTON_A)
		await _pad_tap(JOY_BUTTON_X)
		if panel.address!="" or not panel.join_button.disabled:
			return false
		for key in [JOY_BUTTON_A,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,
				JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,
				JOY_BUTTON_A,JOY_BUTTON_Y,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT,
				JOY_BUTTON_A,JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_Y]:
			await _pad_tap(key)
		if panel.address!="127.0.0." or not panel.join_button.disabled:
			return false
		for i in 3:
			await _pad_tap(JOY_BUTTON_DPAD_UP)
		await _pad_tap(JOY_BUTTON_DPAD_LEFT)
		await _pad_tap(JOY_BUTTON_A)
		await _pad_tap(JOY_BUTTON_RIGHT_SHOULDER)
		if panel.address!="127.0.0.1" or not panel.join_button.has_focus() or net.peer:
			return false
	stage = "controller host or join"
	await _pad_tap(JOY_BUTTON_A)
	if not net.peer or net.hosting!=(role=="host") or not panel.keys.back().has_focus():
		return false
	await _pad_tap(JOY_BUTTON_B)
	if not paused or panel.visible:
		return false
	await _pad_tap(JOY_BUTTON_START)
	controls.process_mode = mode
	print(role," verified controller LAN, session ",net.session)
	return not paused and not transfer.seated and net.session==1

func _connect_lan(expected := 2) -> bool:
	stage = "offline"
	if net.peer or not net.riders.is_empty():
		return false
	net.join("999.2.1.1")
	if net.peer:
		return false
	if role!="b" and OS.get_environment("CONVOY_PAD")=="1":
		if not await _connect_pad():
			return false
		return await _wait(func(): return net.riders.size()==expected,"remote player count "+str(expected))
	stage = "pause menu"
	transfer.controls._pause(true)
	var prefs = main.get_node("DriveSettings")
	var panel = prefs.convoy
	await process_frame
	if role=="b":
		var pad = main.find_child("TouchDrive",true,false)
		for down in [true,false]:
			var touch := InputEventScreenTouch.new()
			touch.position = pad.buttons[-4][0].get_center()
			touch.pressed = down
			root.push_input(touch,true)
	else:
		await _press(prefs.convoy_button)
	await process_frame
	if not panel.is_visible_in_tree():
		return false
	stage = "host / join buttons"
	if role=="host":
		await _press(panel.host_button)
	else:
		for digit in "127.0.0.1":
			for key in panel.keypad:
				if key.text==digit:
					await _press(key)
		if panel.address!="127.0.0.1":
			return false
		if role=="b":
			# Both taps arrive before the next idle frame.
			for i in 2:
				for down in [true,false]:
					var tap := InputEventScreenTouch.new()
					tap.index = i
					tap.position = panel.join_button.get_global_rect().get_center()
					tap.pressed = down
					root.push_input(tap,true)
		else:
			await _press(panel.join_button)
	if not net.peer or net.session!=1:
		return false
	await _press(panel.keys.back())
	if panel.visible or not paused:
		return false
	transfer.controls._pause(false)
	return await _wait(func(): return net.riders.size()==expected,"remote player count "+str(expected))

# Suppress periodic host broadcasts while ENet and client inputs keep running.
func _gap(timeout: bool) -> bool:
	stage = "host silence after Ridge finishes"
	var session: int = net.session
	var board: String = net.standings()
	var riders: Dictionary = net.riders.duplicate()
	await create_timer(0.8).timeout
	if role=="host":
		if timeout:
			net.elapsed = -8
			return await _wait(func(): return net.clients.is_empty(),"clients leave after timeout")
		net.elapsed = -2.3
		await create_timer(2.8).timeout
	else:
		if not await _wait(func(): return not net.peer or Time.get_ticks_msec()-net.last_seen.get(1,0)>1800,"host gap"):
			return false
		var last: int = net.last_seen.get(1,0)
		print(role," gap ",net.status," scores ",net.scores.size())
		if not net.peer or net.scores.size()!=3:
			return false
		if net.riders.values().any(func(r): return r.visible) or not "Waiting for host" in net.status:
			return false
		if timeout:
			if not await _wait(func(): return not net.peer,"five-second timeout"):
				return false
			var elapsed := Time.get_ticks_msec()-last
			print(role," offline after ",elapsed," ms")
			return elapsed>=net.TIMEOUT and "timed out" in net.status and net.riders.is_empty() and net.scores.is_empty() and transfer.seated
		if not await _wait(func(): return net.last_seen.get(1,0)>last,"fresh poses after gap"):
			return false
		if net.status!="Connected" or net.riders.values().any(func(r): return r.first):
			return false
	return net.session==session and net.riders==riders and net.standings()==board

func _exercise() -> bool:
	if not await _connect_lan():
		return false
	for rider in net.riders.values():
		if rider.driving or rider.runner==null:
			return false
	await create_timer(0.4).timeout
	var index := ["host","a","b"].find(role)
	if not await _outfit(index):
		return false
	await create_timer(0.5).timeout
	car.workshop.builds[0][0] = index+1
	car.workshop.builds[0][1] = index
	car.workshop.builds[0][2] = index
	car.workshop.builds[0][4] = index+1
	car.workshop.liveries[0] = index+1
	car.upgrades = 8 if index==1 else 0
	car.apply_build()
	await _enter()
	if not await _wait(_both_driving,"both remote cars"):
		return false
	if not await _wait(_trim_matches,"both liveries, stripes, kits and unlit glow"):
		return false
	var remote: int = net.riders.keys()[0]
	var checked_rider = net.riders[remote]
	var original: int = checked_rider.trim
	var now: int = checked_rider.last_trim+500
	net._accept_trim(0,remote,0,now)
	net._accept_trim(remote if net.hosting else 1,remote,600,now)
	checked_rider.apply_trim(0,checked_rider.last_trim+10)
	if checked_rider.trim!=original or not _trim_matches():
		return false
	stage = "distinct remote paint and rims"
	var styles := [10,21,32]
	styles.erase(styles[index])
	for rider in net.riders.values():
		styles.erase(rider.appearance)
	if not styles.is_empty():
		return false
	var initial := {}
	for id in net.riders:
		initial[id] = net.riders[id].position
	await create_timer(0.4).timeout
	# Pose updates arrive at 20 Hz. Sample throughout the drive and allow
	# slower clients to catch up. Never count the highway teleport as travel.
	var moved := {}
	for i in 200:
		car.drive(0.0,1.0 if i<80 else 0.0,i>=80)
		await physics_frame
		for id in initial:
			if net.riders.has(id):
				var distance: float = net.riders[id].position.distance_to(initial[id])
				if distance>=2 and distance<100:
					moved[id] = true
		if i>=80 and moved.size()==2:
			break
	car.drive(0.0,0.0,true)
	stage = "real vehicle movement"
	if moved.size()!=2:
		return false
	print(role," verified movement of both cars")
	await create_timer(0.5).timeout
	main.get_node("BeforeKickoff").events._place_car(_spot(index),0,true)
	if not await _wait(_at_meet,"distinct highway positions and visibility"):
		return false
	if not await _sprint(index):
		return false
	var gap := OS.get_environment("CONVOY_GAP")
	if gap=="timeout":
		return await _gap(true)
	if gap=="1" and not await _gap(false):
		return false
	if role=="b":
		await create_timer(1.2).timeout
		paused = true
		await create_timer(0.6,true).timeout
		paused = false
		net.leave()
		return not net.peer and net.riders.is_empty() and net.scores.is_empty()
	if not await _wait(func(): return net.riders.values().any(func(r): return r.away),"peer pause"):
		return false
	if not await _wait(func(): return net.riders.size()==1,"client departure"):
		return false
	if net.scores.size()!=2:
		return false
	if role=="host":
		await create_timer(0.5).timeout
		net.leave()
	else:
		if not await _wait(func(): return not net.peer,"host departure"):
			return false
		stage = "unanswered join timeout"
		net.join("127.0.0.1")
		# Advance just the local deadline, without waiting five seconds.
		net.started -= 5100
		await process_frame
		await process_frame
		if not net.status.contains("timed out") or net.peer:
			return false
	return net.riders.is_empty() and net.scores.is_empty() and transfer.seated and not paused
