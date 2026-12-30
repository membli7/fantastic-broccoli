extends "res://tests/DistrictRun.gd"

var pad

func _initialize() -> void:
	slot = "user://touch-%d.json" % OS.get_process_id()
	await _scene()
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
	pad = main.find_child("TouchDrive",true,false)
	var ok := await _test()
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
