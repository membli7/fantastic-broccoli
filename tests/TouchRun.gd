extends "res://tests/DistrictRun.gd"

var pad

func _initialize() -> void:
	slot = "user://touch-%d.json" % OS.get_process_id()
	await _scene()
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
	pad = main.find_child("TouchDrive",true,false)
	var initial_mode: bool = pad.one_thumb if pad else false
	var ok := await _test()
	if ok:
		ok = await _stick_test()
	if is_instance_valid(pad) and pad.one_thumb!=initial_mode:
		pad.one_thumb = initial_mode
		pad._save_settings()
	paused = false
	await _cleanup()
	if ok:
		print("TOUCH_OK")
	else:
		push_error("Touch failure at "+stage)
	quit(0 if ok else 1)

func _touch(index: int,pos: Vector2,down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = down
	root.push_input(event,true)

func _tap(key: int) -> void:
	var pos: Vector2 = pad.buttons[key][0].get_center()
	_touch(7,pos,true)
	_touch(7,pos,false)
	for i in 5:
		await process_frame

func _test() -> bool:
	stage = "overlay"
	if not pad or paused:
		return false
	var w = main.get_node("BeforeKickoff").jobs
	stage = "on-foot stick"
	_touch(0,pad.PAD+Vector2(0,-76),true)
	if not Input.is_action_pressed("move_forward"):
		return false
	_touch(0,Vector2.ZERO,false)
	if Input.is_action_pressed("move_forward"):
		return false
	stage = "Night Stakes crew confirmation"
	await _tap(KEY_U)
	if not w.menu or w.page!=5:
		return false
	w.job.ksh = 200
	await _tap(KEY_3)
	await _tap(KEY_4)
	await _tap(KEY_1)
	var confirm: Vector2 = pad.buttons[KEY_ENTER][0].get_center()
	for i in 2:
		_touch(7,confirm,true)
		_touch(7,confirm,false)
	for i in 5:
		await process_frame
	print("Two crew confirmation taps, page ",w.page," job ",w.index," crew ",w.race.league.partner)
	if w.index==10 or w.job.ksh!=200 or w.race.bet!=1 or w.page!=5 or w.race.league.partner!=0 or pad.buttons[KEY_ENTER][0].has_point(confirm):
		return false
	stage = "Night Stakes forfeit and board"
	var start: Vector2 = pad.buttons[KEY_ENTER][0].get_center()
	_touch(7,start,true)
	_touch(7,start,false)
	# Another finger hits Stake before physics accepts Start Race.
	await _tap(KEY_3)
	if w.index!=10 or w.job.ksh!=100 or pad.buttons.has(KEY_T) or not pad.buttons.has(KEY_F):
		return false
	await _tap(KEY_Q)
	if w.result!="" or w.race.forfeit<=0:
		return false
	await _tap(KEY_Q)
	if w.result!="RACE LOST" or pad.buttons.has(KEY_T):
		return false
	await _tap(KEY_B)
	if not w.menu or w.page!=5:
		return false
	await _tap(KEY_B)
	stage = "territories"
	await _tap(KEY_B)
	if not w.menu:
		return false
	await _tap(KEY_D)
	await _tap(KEY_5)
	if not w.frontier_open:
		return false
	await _tap(KEY_B)
	stage = "enter"
	await _tap(KEY_E)
	for i in 12:
		await physics_frame
	if not transfer.seated:
		return false
	stage = "simultaneous steering, throttle and nitro"
	_touch(0,pad.PAD+Vector2(40,0),true)
	_touch(1,pad.buttons[KEY_W][0].get_center(),true)
	_touch(2,pad.buttons[KEY_SHIFT][0].get_center(),true)
	for i in 8:
		await physics_frame
	if car._turn<=0 or car._pedal<=0 or not car.boosting:
		return false
	_touch(2,Vector2.ZERO,false)
	if Input.is_action_pressed("sprint") or not Input.is_action_pressed("move_forward"):
		return false
	stage = "open and close More without lifting off"
	for i in 2:
		await _tap(0)
		print("More ",pad.extra," steering ",car._turn," pedal ",car._pedal," fingers ",pad.fingers)
		if car._turn<=0 or car._pedal<=0 or not Input.is_action_pressed("move_forward"):
			return false
	stage = "slide from gas to brake and nitro"
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = pad.buttons[KEY_S][0].get_center()
	root.push_input(drag,true)
	if not Input.is_action_pressed("move_back") or Input.is_action_pressed("move_forward"):
		return false
	drag.position = pad.buttons[KEY_SHIFT][0].get_center()
	root.push_input(drag,true)
	if Input.is_action_pressed("move_back") or not Input.is_action_pressed("move_forward") or not Input.is_action_pressed("sprint"):
		return false
	stage = "camera drag"
	var rig = main.get_node("CameraRig")
	_touch(4,Vector2(660,325),true)
	drag.index = 4
	drag.relative = Vector2(30,0)
	root.push_input(drag,true)
	_touch(4,drag.position,false)
	if rig.manual_orbit<=0:
		return false
	stage = "pause and resume"
	await _tap(KEY_ESCAPE)
	if not paused or Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_right"):
		return false
	stage = "camera preferences"
	var prefs = main.get_node("DriveSettings")
	var original = prefs.choices[2]
	await _tap(-12)
	if prefs.choices[2]==original or not paused:
		return false
	await _tap(-12)
	stage = "phone graphics profiles"
	var initial: int = pad.quality
	for i in 3:
		await _tap(-3)
		if not paused or pad.quality!=(initial+i+1)%3 or main.get_node("World/District/Sun").shadow_enabled!=(pad.quality==2):
			return false
	await _tap(KEY_ESCAPE)
	if paused:
		return false
	stage = "focus loss"
	_touch(3,pad.buttons[KEY_S][0].get_center(),true)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	return not Input.is_action_pressed("move_back") and pad.fingers.is_empty()

func _slide_stick(offset: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = pad.PAD+offset
	root.push_input(drag,true)

func _stick_test() -> bool:
	stage = "stick mode and graphics saved together"
	await _tap(KEY_ESCAPE)
	if not pad.one_thumb:
		await _tap(pad.STICK_MODE)
	var quality: int = pad.quality
	await _tap(-3)
	await _tap(KEY_ESCAPE)
	await _cleanup()
	await _scene()
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
	pad = main.find_child("TouchDrive",true,false)
	if not pad.one_thumb or pad.quality!=(quality+1)%3:
		return false
	stage = "walking unaffected"
	_touch(0,pad.PAD+Vector2(0,-76),true)
	if not Input.is_action_pressed("move_forward") or transfer.controls.touch_pedal!=0:
		return false
	_touch(0,Vector2.ZERO,false)
	await _tap(KEY_E)
	for i in 12:
		await physics_frame
	if not transfer.seated:
		return false
	stage = "driving HUD clearance"
	var boost = main.get_node("YardHUD").boost
	print("Stick readout ",pad.READOUT," boost ",boost.get_global_rect())
	if pad.READOUT.intersects(boost.get_global_rect()) or "SHIFT" in boost.text:
		return false
	stage = "proportional gas with independent steering"
	var job = main.get_node("BeforeKickoff")
	job.police.life.motorway.course_closed = true
	job.events._place_car(Vector3(330,0.64,-500),0,false)
	_touch(0,pad.PAD+Vector2(4,-45.6),true)
	for i in 30:
		await physics_frame
	print("Stick at 60% travel, pedal ",car._pedal," steer ",car._turn)
	if absf(car._pedal-0.5)>0.01 or car._turn!=0:
		return false
	_slide_stick(Vector2(-76,-76))
	for i in 15:
		await physics_frame
	if car._turn> -0.8 or car._pedal!=1:
		return false
	stage = "coast band"
	_slide_stick(Vector2(40,10))
	for i in 8:
		await physics_frame
	if car._turn<=0 or car._pedal!=0:
		return false
	stage = "partial brake and nitro overlap"
	_slide_stick(Vector2(0,45.6))
	_touch(1,pad.buttons[KEY_SHIFT][0].get_center(),true)
	for i in 8:
		await physics_frame
	if absf(car._pedal+0.5)>0.01 or car.boosting or not transfer.controls.hold_stop:
		return false
	_touch(0,Vector2.ZERO,false)
	for i in 8:
		await physics_frame
	if not car.boosting or car._pedal<=0 or transfer.controls.hold_stop:
		return false
	_touch(1,Vector2.ZERO,false)
	stage = "focus and pause release all axes"
	_touch(0,pad.PAD+Vector2(60,-76),true)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if transfer.controls.touch_pedal!=0 or Input.is_action_pressed("move_right"):
		return false
	_touch(0,pad.PAD+Vector2(0,-76),true)
	await _tap(KEY_ESCAPE)
	if not paused or transfer.controls.touch_pedal!=0 or not pad.fingers.is_empty():
		return false
	await _tap(pad.STICK_MODE)
	for i in 2:
		await _tap(-3)
	await _tap(KEY_ESCAPE)
	_touch(0,pad.PAD+Vector2(0,-76),true)
	for i in 6:
		await physics_frame
	_touch(0,Vector2.ZERO,false)
	return not pad.one_thumb and car._pedal==0 and pad.quality==quality
