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

func _both_driving() -> bool:
	if net.riders.size()!=2:
		return false
	for rider in net.riders.values():
		if not rider.driving or not rider.shell or rider.wheels.size()!=4:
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

func _exercise() -> bool:
	stage = "offline"
	if net.peer or not net.riders.is_empty():
		return false
	net.join("999.2.1.1")
	if net.peer:
		return false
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
		await _press(panel.join_button)
	if not net.peer:
		return false
	await _press(panel.keys.back())
	if panel.visible or not paused:
		return false
	transfer.controls._pause(false)
	if not await _wait(func(): return net.riders.size()==2,"two remote players"):
		return false
	for rider in net.riders.values():
		if rider.driving or rider.runner==null:
			return false
	await create_timer(0.4).timeout
	var index := ["host","a","b"].find(role)
	car.workshop.builds[0][0] = index+1
	car.workshop.builds[0][1] = index
	car.apply_build()
	await _enter()
	if not await _wait(_both_driving,"both remote cars"):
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
	for i in 80:
		car.drive(0.0,1.0,false)
		await physics_frame
	car.drive(0.0,0.0,true)
	stage = "real vehicle movement"
	for id in initial:
		if not net.riders.has(id) or net.riders[id].position.distance_to(initial[id])<2:
			return false
	print(role," verified movement of both cars")
	main.get_node("BeforeKickoff").events._place_car(_spot(index),0,true)
	if not await _wait(_at_meet,"distinct highway positions and visibility"):
		return false
	if role=="b":
		await create_timer(0.25).timeout
		paused = true
		await create_timer(0.6,true).timeout
		paused = false
		net.leave()
		return not net.peer and net.riders.is_empty()
	if not await _wait(func(): return net.riders.values().any(func(r): return r.away),"peer pause"):
		return false
	if not await _wait(func(): return net.riders.size()==1,"client departure"):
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
	return net.riders.is_empty() and transfer.seated and not paused
