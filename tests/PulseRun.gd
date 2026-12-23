extends "res://tests/DistrictRun.gd"

var touch := "--touch" in OS.get_cmdline_user_args()
var pad
var job
var w

func _initialize() -> void:
	slot = "user://pulse-run-%d.json" % OS.get_process_id()
	await _scene()
	_bind()
	var ok := await _test()
	if not ok:
		push_error("Pulse failure at "+stage+" "+w.status() if w.index>=0 else "Pulse failure at "+stage)
	paused = false
	await _cleanup()
	# The audio mixer uses wall time even when fixed FPS runs ahead of it.
	var drain_until := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<drain_until:
		await process_frame
	if ok:
		print("PULSE_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _bind() -> void:
	job = main.get_node("BeforeKickoff")
	w = job.jobs
	pad = main.find_child("TouchDrive",true,false)

func _send(key: int,down: bool) -> void:
	if touch:
		var tap := InputEventScreenTouch.new()
		tap.index = 1 if key==KEY_F else 2
		tap.position = pad.buttons[key][0].get_center() if down else Vector2.ZERO
		tap.pressed = down
		root.push_input(tap,true)
	else:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event,true)

func _tap(key: int) -> void:
	_send(key,true)
	_send(key,false)
	for i in 5:
		await physics_frame

func _start() -> bool:
	await _tap(KEY_B)
	if not w.menu or w.page!=0:
		return false
	await _tap(KEY_5)
	return w.index==w.PULSE and w.duel and w.traffic.course_closed and transfer.seated

func _win() -> bool:
	stage = "full driving pass"
	_send(KEY_F,true)
	if touch:
		transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
		var stick := InputEventScreenTouch.new()
		stick.index = 3
		stick.pressed = true
		stick.position = pad.PAD
		root.push_input(stick,true)
	var beams := 0
	var last_beam := false
	var saw_cooling := false
	var dodged := false
	var warnings := 0
	var last_warning := false
	for frame in 2800:
		await physics_frame
		if w.result!="":
			break
		if not w.running():
			continue
		var duel = w.duel
		if duel.beam.visible and not last_beam:
			beams += 1
		last_beam = duel.beam.visible
		if duel.warning and not last_warning:
			if not duel.zone.visible or not "DODGE" in w.goal:
				return false
			warnings += 1
		last_warning = duel.warning
		saw_cooling = saw_cooling or duel.ammo==0
		dodged = dodged or duel.dodges>0
		if not w.traffic.fleet.is_empty() or not job.police.patrols.is_empty():
			return false
		# Normal steering, suspension, traction and engine, with no in-run teleports.
		var x: float = duel.target_x
		var steer := (x-car.position.x)*0.038-car.linear_velocity.x*0.042+car.angular_velocity.y*0.19
		if touch:
			var drag := InputEventScreenDrag.new()
			drag.index = 3
			var control := clampf(steer/car.steering_range(car.forward_speed()),-1,1)
			drag.position = pad.PAD+Vector2(76*(0.13*signf(control)+0.87*control),0)
			root.push_input(drag,true)
		else:
			car.drive(steer,clampf((39-car.forward_speed())*0.4,-1,1),false)
		if frame%150==0:
			print("t %.2f x %.2f target %.2f " % [w.time,car.position.x,x],w.goal," ",w.meter)
	_send(KEY_F,false)
	for i in 3:
		await physics_frame
	print(w.result," ",w.summary," beams ",beams," warnings ",warnings," dodged ",dodged)
	return w.result=="JOB COMPLETE" and beams==9 and warnings>0 and dodged and saw_cooling and not w.duel and not Input.is_action_pressed("move_forward")

func _test() -> bool:
	stage = "menu and countdown"
	if not await _start():
		return false
	var font := ThemeDB.fallback_font
	if font.get_string_size(w.board.BRIEFS[w.PULSE],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x>706 or font.get_string_size(w.board.TIPS[w.PULSE],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>706:
		return false
	if w.duel.sounds.size()!=3:
		return false
	for i in 3:
		var samples: PackedByteArray = w.duel.sounds[i].stream.data
		if samples.size()!=[3528,6616,5292][i] or samples.count(0)==samples.size():
			return false
	stage = "stationary lock and pause"
	_send(KEY_F,true)
	if not w.duel.trigger or (touch and not Input.is_action_pressed("move_forward")):
		return false
	for i in 210:
		await physics_frame
	if w.duel.hp!=2 or w.duel.ammo!=3:
		return false
	var before: float = w.time
	transfer.controls._pause(true)
	for i in 12:
		await process_frame
	if w.time!=before or w.duel.trigger or Input.is_action_pressed("move_forward"):
		return false
	transfer.controls._pause(false)
	await process_frame
	stage = "repair overlay"
	_send(KEY_F,true)
	await _tap(KEY_G)
	if not job.story.mobile or w.duel.trigger or Input.is_action_pressed("move_forward"):
		return false
	_send(KEY_F,false)
	await _tap(KEY_G)
	if job.story.mobile:
		return false
	stage = "shield loss"
	for i in 850:
		await physics_frame
		if w.result!="":
			break
	if w.result!="JOB FAILED" or not "Shield depleted" in w.summary or w.duel or job.ksh or job.reputation or w.pulse_best or car.damage:
		return false
	stage = "retry"
	await _tap(KEY_T)
	if not w.duel or w.duel.shield!=3 or w.duel.trigger or w.gates.get_child_count()!=1:
		return false
	if not await _win():
		return false
	stage = "reward and vehicle return"
	var record: int = w.pulse_best
	if not w.traffic.course_closed or job.ksh!=800 or job.reputation!=10 or record<900:
		return false
	await _tap(KEY_Q)
	if transfer.seated or w.index!=-1 or w.traffic.course_closed or not w.can_open() or w.gates.get_child_count():
		return false
	stage = "reload record"
	await _reload()
	_bind()
	if job.ksh!=800 or job.reputation!=10 or w.pulse_best!=record:
		return false
	if not await _start() or not await _win():
		return false
	stage = "no duplicate payout"
	if job.ksh!=800 or job.reputation!=10:
		return false
	await _tap(KEY_T)
	stage = "leave while holding fire"
	_send(KEY_F,true)
	await _tap(KEY_Q)
	if w.duel or w.traffic.course_closed or Input.is_action_pressed("move_forward") or not w.can_open():
		return false
	stage = "payout rollback"
	if not await _start():
		return false
	w.pulse_best = 0
	w.countdown = 0
	job.store.locked = true
	w._finish(true,"Test")
	return w.pulse_best==0 and job.ksh==800 and job.reputation==10 and "cancelled" in w.summary
