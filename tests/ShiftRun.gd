extends "res://tests/DistrictRun.gd"

var touch := "--touch" in OS.get_cmdline_user_args()
var path := "user://manual-%d.cfg" % OS.get_process_id()
var job
var prefs
var pad
var box
var hud

func _initialize() -> void:
	slot = "user://manual-%d.json" % OS.get_process_id()
	await _load_drive()
	var ok := await _test()
	if not ok:
		push_error("Shift failure at %s   gear %d   speed %.2f   %s" % [stage,box.gear+1,car.forward_speed(),hud.speed.text])
	paused = false
	Input.action_release("move_forward")
	Input.action_release("move_back")
	await _cleanup()
	# Give the real-time mixer time to release stopped streams under fixed FPS.
	var deadline := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<deadline:
		await process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		print("SHIFT_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _load_drive() -> void:
	main = preload("res://Main.tscn").instantiate()
	job = main.get_node("BeforeKickoff")
	job.slot = slot
	prefs = main.get_node("DriveSettings")
	prefs.path = path
	transfer = main.get_node("Transfer")
	main.get_node("Session/GameInput").pause_on_focus_loss = false
	hud = main.get_node("YardHUD")
	root.add_child(main)
	await process_frame
	car = transfer.car
	box = car.gearbox
	for i in 30:
		await physics_frame
	pad = main.find_child("TouchDrive",true,false)

func _finger(id: int,at: Vector2,down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = down
	root.push_input(event,true)

func _shift(key: int) -> void:
	for down in [true,false]:
		if touch:
			_finger(2,pad.buttons[key][0].get_center(),down)
		else:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.pressed = down
			root.push_input(event,true)

func _drag_to(key: int) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = pad.buttons[key][0].get_center()
	root.push_input(drag,true)

func _pedal(key: int,down: bool) -> void:
	if touch:
		_finger(1,pad.buttons[key][0].get_center(),down)
	else:
		var action := "move_forward" if key==KEY_W else "move_back"
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)

func _toggle(setting := 7) -> bool:
	transfer.controls._pause(true)
	for i in 3:
		await process_frame
	var bounds := Rect2(0,0,1280,720)
	if touch:
		for key in pad.buttons:
			var rect: Rect2 = pad.buttons[key][0]
			if not bounds.encloses(rect):
				return false
			for other in pad.buttons:
				if other!=key and rect.intersects(pad.buttons[other][0]):
					return false
		for down in [true,false]:
			_finger(4,pad.buttons[-10-setting][0].get_center(),down)
	else:
		for button in prefs.buttons[0].get_parent().get_children():
			if not bounds.encloses(button.get_global_rect()):
				return false
		for down in [true,false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = prefs.buttons[setting].get_global_rect().get_center()
			mouse.pressed = down
			root.push_input(mouse,true)
	await process_frame
	transfer.controls._pause(false)
	for i in 4:
		await physics_frame
	return true

func _test() -> bool:
	stage = "automatic default and settings"
	if box.manual or not await _toggle() or not box.manual:
		return false
	stage = "reload"
	await _cleanup()
	await _load_drive()
	if not box.manual:
		return false
	stage = "launch from rest"
	await _enter()
	job.police.life.motorway.course_closed = true
	if not job.police.life.engine:
		job.police.life._soundscape()
	job.events._place_car(Vector3(327.5,0.64,-450),0,false)
	for i in 24:
		await physics_frame
	_shift(KEY_L)
	if box.gear!=0 or box.feedback!="TOO EARLY":
		return false
	_pedal(KEY_W,true)
	for i in 230:
		await physics_frame
	print("Held first %.2f km/h   " % (car.forward_speed()*3.6),hud.speed.text)
	if box.gear!=0 or absf(car.forward_speed()-16)>0.2 or not "UP" in hud.speed.text or not "RPM" in hud.speed.text:
		return false
	if touch and pad.buttons[KEY_L][0].intersects(hud.speed.get_global_rect()):
		return false
	stage = "first upshift and audio"
	var engine = job.police.life.engine
	var before: float = engine.motor.pitch_scale
	if touch:
		_drag_to(KEY_L)
	else:
		_shift(KEY_L)
	_shift(KEY_K)
	if box.gear!=1 or box.shift_time<=0:
		return false
	for i in 26:
		await physics_frame
	if touch:
		_drag_to(KEY_L)
		_drag_to(KEY_W)
		if box.gear!=1:
			return false
	print("Motor pitch %.2f → %.2f" % [before,engine.motor.pitch_scale])
	if engine.motor.pitch_scale>=before or engine.gearbox!=box or car._pedal<=0:
		return false
	stage = "unsafe downshift"
	_shift(KEY_K)
	if box.gear!=1 or box.feedback!="BRAKE FIRST":
		return false
	for i in 4:
		await physics_frame
	if not "BRAKE FIRST" in hud.speed.text:
		return false
	stage = "pull to sixth"
	for i in 1800:
		await physics_frame
		if box.gear<5 and car.forward_speed()>=box.ratio_speed()*0.95:
			if touch:
				_drag_to(KEY_L)
				_drag_to(KEY_W)
			else:
				_shift(KEY_L)
		if box.gear==5 and car.forward_speed()>66:
			break
	print("Top pass %.2f km/h   M%d" % [car.forward_speed()*3.6,box.gear+1])
	if box.gear!=5 or car.forward_speed()<66:
		return false
	_pedal(KEY_W,false)
	stage = "lift and safe downshift"
	var entry: float = car.forward_speed()
	for i in 60:
		await physics_frame
	if entry-car.forward_speed()<2.5 or box.gear!=5:
		return false
	print("Lift-off deceleration %.2f m/s²" % (entry-car.forward_speed()))
	_pedal(KEY_S,true)
	if touch:
		_drag_to(KEY_K)
		_drag_to(KEY_S)
	else:
		_shift(KEY_K)
	if box.gear!=4 or not Input.is_action_pressed("move_back"):
		return false
	stage = "braking to rest"
	for i in 520:
		await physics_frame
		if car.forward_speed() < -0.6:
			break
	if box.gear!=0 or car.forward_speed()>-0.6:
		return false
	_shift(KEY_L)
	_pedal(KEY_S,false)
	if box.gear!=0:
		return false
	stage = "back to automatic"
	if not await _toggle() or box.manual or "RPM" in hud.speed.text or (touch and pad.buttons.has(KEY_L)):
		return false
	return true
