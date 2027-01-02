extends "res://tests/ShiftRun.gd"

func _initialize() -> void:
	slot = "user://pad-%d.json" % OS.get_process_id()
	var invalid := ConfigFile.new()
	invalid.set_value("drive","Reverse",7)
	invalid.save(path)
	await _load_drive()
	var ok := await _exercise()
	if ok:
		stage = "reload reverse setting"
		transfer.controls._pause(false)
		await _cleanup()
		await _load_drive()
		ok = transfer.lift_first and "Lift first" in prefs.caption(prefs.REVERSE)
		if ok:
			ok = await _toggle(prefs.REVERSE) and not transfer.lift_first
	if ok:
		ok = await _recall()
	if not ok:
		push_error("Pad failed at %s pedal %.2f steer %.3f" % [stage,car._pedal,car._turn])
	paused = false
	await _cleanup()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		print("PAD_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _axis(axis: JoyAxis,value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _button(button: JoyButton,down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap_pad(button: JoyButton) -> void:
	_button(button,true)
	_button(button,false)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _straight(speed: float) -> void:
	job.events._place_car(Vector3(60,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*speed
	await _ticks(8)

func _exercise() -> bool:
	stage = "offline controller keypad and cancellation"
	var panel = prefs.convoy
	_tap_pad(JOY_BUTTON_START)
	_tap_pad(JOY_BUTTON_Y)
	await process_frame
	if not paused or not panel.visible or not panel.address.is_empty() or not panel.join_button.disabled:
		return false
	_tap_pad(JOY_BUTTON_Y)
	_tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
	if panel.address!="." or panel.join_button.has_focus() or not panel.join_button.disabled:
		return false
	_tap_pad(JOY_BUTTON_X)
	_tap_pad(JOY_BUTTON_B)
	if not paused or panel.visible or not panel.address.is_empty() or job.convoy.peer:
		return false
	if not touch and not prefs.convoy_button.has_focus():
		return false
	prefs.mixer.show()
	_tap_pad(JOY_BUTTON_Y)
	if panel.visible or not prefs.mixer.visible:
		return false
	_tap_pad(JOY_BUTTON_START)
	await _ticks(4)
	if paused or transfer.seated or job.jobs.busy():
		return false
	stage = "on foot and stick dead zone"
	var foot := []
	transfer.controls.foot_input.connect(func(v,sprint,jump): foot.append([v,sprint,jump]))
	_axis(JOY_AXIS_LEFT_X,0.1)
	_axis(JOY_AXIS_TRIGGER_RIGHT,1)
	await _ticks(3)
	if foot.is_empty() or foot.back()[0]!=Vector2.ZERO:
		return false
	_axis(JOY_AXIS_TRIGGER_RIGHT,0)
	_axis(JOY_AXIS_LEFT_X,0)
	_axis(JOY_AXIS_LEFT_Y,-0.6)
	_button(JOY_BUTTON_LEFT_STICK,true)
	await _ticks(3)
	if not foot.back()[1] or foot.back()[0].y>=-0.3 or foot.back()[0].y<=-0.9:
		return false
	_axis(JOY_AXIS_LEFT_Y,0)
	_button(JOY_BUTTON_LEFT_STICK,false)
	stage = "entry, pause and camera"
	_tap_pad(JOY_BUTTON_Y)
	await _ticks(12)
	if not transfer.seated or "Y" not in transfer.hint():
		return false
	_tap_pad(JOY_BUTTON_START)
	if not paused:
		return false
	_tap_pad(JOY_BUTTON_START)
	if paused:
		return false
	var length: float = transfer.rig.arm.spring_length
	_tap_pad(JOY_BUTTON_RIGHT_STICK)
	_axis(JOY_AXIS_RIGHT_X,0.65)
	await _ticks(3)
	_axis(JOY_AXIS_RIGHT_X,0)
	if transfer.rig.manual_orbit<=0 or transfer.rig.arm.spring_length==length:
		return false
	job.police.set_physics_process(false)
	job.police.life.set_physics_process(false)
	stage = "stick Y isolated and trigger noise"
	await _straight(20)
	_axis(JOY_AXIS_LEFT_Y,-1)
	_axis(JOY_AXIS_TRIGGER_RIGHT,0.04)
	await _ticks(3)
	if car._pedal!=0:
		return false
	_axis(JOY_AXIS_LEFT_Y,0)
	stage = "partial throttle and steering"
	_axis(JOY_AXIS_TRIGGER_RIGHT,0.53)
	_axis(JOY_AXIS_LEFT_X,0.58)
	await _ticks(15)
	print("Half input ",car._pedal," turn ",car._turn)
	if absf(car._pedal-0.5)>0.01 or car._turn<=0 or car._turn>=0.51:
		return false
	stage = "boost and drift"
	_button(JOY_BUTTON_A,true)
	await _ticks(4)
	if not car.boosting:
		return false
	_button(JOY_BUTTON_A,false)
	_button(JOY_BUTTON_X,true)
	await _ticks(4)
	if not car.drifting:
		return false
	_button(JOY_BUTTON_X,false)
	_axis(JOY_AXIS_LEFT_X,0)
	_axis(JOY_AXIS_TRIGGER_RIGHT,0)
	stage = "both paddles"
	await _straight(13)
	box.change_mode(true,car.forward_speed())
	_tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _ticks(14)
	if box.gear!=1:
		return false
	_tap_pad(JOY_BUTTON_LEFT_SHOULDER)
	if box.gear!=0:
		return false
	box.change_mode(false,car.forward_speed())
	stage = "brake modulation"
	var speeds := []
	for strength in [0.0,0.53,1.0]:
		await _straight(32)
		_axis(JOY_AXIS_TRIGGER_LEFT,strength)
		await _ticks(60)
		speeds.append(car.forward_speed())
		_axis(JOY_AXIS_TRIGGER_LEFT,0)
	print("Speeds after coast, half and full brake ",speeds)
	if speeds[0]-speeds[1]<2 or speeds[1]-speeds[2]<2:
		return false
	stage = "gas and brake overlap"
	await _straight(32)
	if touch:
		_finger(1,pad.buttons[KEY_SHIFT][0].get_center(),true)
		_finger(2,pad.buttons[KEY_S][0].get_center(),true)
	else:
		Input.action_press("move_forward")
		Input.action_press("move_back")
	await _ticks(60)
	print("Overlap speed ",car.forward_speed())
	if absf(car.forward_speed()-speeds[2])>0.1 or car.boosting or not car.get_node("Bodywork").brake_lights.visible:
		return false
	await _ticks(210)
	if absf(car.forward_speed())>0.1:
		return false
	if touch:
		_finger(1,Vector2.ZERO,false)
		_finger(2,Vector2.ZERO,false)
	else:
		Input.action_release("move_forward")
		Input.action_release("move_back")
	stage = "delay before reverse"
	_axis(JOY_AXIS_TRIGGER_LEFT,1)
	await _ticks(10)
	if car.forward_speed() < -0.1:
		return false
	await _ticks(45)
	_axis(JOY_AXIS_TRIGGER_LEFT,0)
	if car.forward_speed()>=-0.5:
		return false
	stage = "opt in to lift first"
	if transfer.lift_first or not await _toggle(prefs.REVERSE) or not transfer.lift_first:
		return false
	stage = "hold service brake after stop"
	await _straight(12)
	_pedal(KEY_S,true)
	await _ticks(180)
	print("Held brake from 12 m/s, speed after 3 s ",car.forward_speed()," m/s")
	if absf(car.forward_speed())>0.1 or not "Lift to reverse" in hud.boost.text or not car.get_node("Bodywork").brake_lights.visible:
		return false
	_pedal(KEY_S,false)
	await _ticks(4)
	if transfer.reverse_blocked or "Lift to reverse" in hud.boost.text:
		return false
	stage = "second press selects reverse"
	_pedal(KEY_S,true)
	await _ticks(48)
	_pedal(KEY_S,false)
	print("Reverse after lift ",car.forward_speed()," m/s")
	if car.forward_speed()>-0.5:
		return false
	stage = "held trigger across pause"
	await _straight(12)
	_axis(JOY_AXIS_TRIGGER_LEFT,1)
	await _ticks(130)
	transfer.controls._pause(true)
	await process_frame
	transfer.controls._pause(false)
	await _ticks(60)
	_axis(JOY_AXIS_TRIGGER_LEFT,0)
	if absf(car.forward_speed())>0.1:
		return false
	if touch:
		stage = "one thumb, lift in coast band, manual gears"
		await _straight(12)
		box.change_mode(true,car.forward_speed())
		pad.one_thumb = true
		_finger(3,pad.PAD+Vector2(0,76),true)
		await _ticks(180)
		if not transfer.reverse_blocked or absf(car.forward_speed())>0.1:
			return false
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = pad.PAD
		root.push_input(drag,true)
		await _ticks(5)
		drag.position.y += 76
		root.push_input(drag,true)
		await _ticks(48)
		_finger(3,Vector2.ZERO,false)
		print("One-thumb reverse after neutral ",car.forward_speed()," m/s")
		if car.forward_speed()>-0.5:
			return false
		box.change_mode(false,car.forward_speed())
	stage = "recovery hold and exit"
	await _straight(0)
	await _ticks(36)
	var requests := []
	transfer.controls.recovery_requested.connect(func(): requests.append(true))
	_button(JOY_BUTTON_DPAD_DOWN,true)
	await _ticks(110)
	if not requests.is_empty():
		return false
	await _ticks(20)
	_button(JOY_BUTTON_DPAD_DOWN,false)
	if requests.size()!=1:
		return false
	await _ticks(35)
	_tap_pad(JOY_BUTTON_Y)
	await _ticks(12)
	if transfer.seated:
		return false
	stage = "active controller removed"
	Input.joy_connection_changed.emit(0,false)
	return paused and transfer.controls.pad_device==-1

func _call_car(down: bool) -> void:
	if touch:
		_finger(6,pad.buttons[KEY_R][0].get_center(),down)
	elif "--keyboard" in OS.get_cmdline_user_args():
		var key := InputEventKey.new()
		key.physical_keycode = KEY_R
		key.pressed = down
		root.push_input(key,true)
	else:
		_button(JOY_BUTTON_DPAD_DOWN,down)

func _recall() -> bool:
	player = job.player
	stage = "garage recall on foot"
	job.police.life.set_physics_process(false)
	job.events._place_car(Vector3(60,0.64,-1700),0,false)
	await _ticks(60)
	if touch:
		for down in [true,false]:
			_finger(5,pad.buttons[0][0].get_center(),down)
	var start: Vector3 = player.position
	var away: Vector3 = car.position
	car.configure(17,car.upgrades)
	var cash: int = job.ksh
	if job.jobs.can_open() or "Recall" not in transfer.hint():
		return false
	stage = "mission and pursuit block recall"
	var step: int = job.step
	job.step = 1
	if transfer.controls.can_recall():
		return false
	job.step = step
	job.police._dispatch("Test",job.district.highway.lanes[0],Vector2(60,1700))
	if job.police.patrols.is_empty() or transfer.controls.can_recall():
		return false
	job.police._reset()
	stage = "release early and leave garage during hold"
	_call_car(true)
	await _ticks(60)
	if "Recalling" not in transfer.hint():
		return false
	_call_car(false)
	_call_car(true)
	await _ticks(70)
	if car.position.distance_to(away)>0.1:
		return false
	player.position = start+Vector3(0,0,-30)
	await _ticks(3)
	player.position = start
	await _ticks(130)
	_call_car(false)
	if car.position.distance_to(away)>0.1:
		return false

	stage = "occupied bays"
	player.position = job.story.GARAGE + Vector3.UP*0.05
	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	obstacle.add_child(shape)
	obstacle.position = job.district.get_node("RecoverySpawn").global_position + Vector3.UP
	main.add_child(obstacle)
	await _ticks(8)
	_call_car(true)
	await _ticks(130)
	_call_car(false)
	if car.position.distance_to(away)>0.1 or "blocked" not in hud.prompt.text:
		return false
	stage = "alternate bay clear"
	obstacle.queue_free()
	await _ticks(3)
	_call_car(true)
	await _ticks(130)
	_call_car(false)
	print("Alternate bay ",car.position," pedestrian ",player.position)
	if not job.jobs.can_open() or car.position.distance_to(job.district.get_node("RecoverySpawn").global_position)>1:
		return false

	stage = "garage recall and checkpoint"
	job.events._place_car(away,0,false)
	player.position = start
	await _ticks(45)
	_call_car(true)
	await _ticks(130)
	_call_car(false)
	var saved: Dictionary = job.store.load_slot()
	print("Recalled from ",away," to ",car.position," prompt ",hud.prompt.text)
	if not job.jobs.can_open() or transfer.seated or player.position.distance_to(start)>0.2:
		return false
	if saved.get("mode")!="foot" or saved.ksh!=cash or saved.damage!=17 or absf(saved.car[2]+85)>0.1:
		return false
	stage = "drive recalled car"
	await _enter()
	return transfer.seated
