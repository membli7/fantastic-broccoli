extends "res://tests/PulseRun.gd"

var saw_rival := false
var saw_best := false

func _initialize() -> void:
	slot = "user://weave-%d.json" % OS.get_process_id()
	await _scene()
	_bind()
	var args := OS.get_cmdline_user_args()
	var role := args[0] if args.size()>0 and args[0] in ["host","a","b"] else ""
	var ok := await _course() if role.is_empty() else await _convoy(role)
	if not ok:
		push_error("Weave failure at "+stage+" "+w.summary)
	paused = false
	await _cleanup()
	if ok:
		if role!="":
			print("CONVOY_OK ",role)
		print("WEAVE_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _steer(value: float) -> void:
	if touch:
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = pad.PAD+Vector2(76*(0.13*signf(value)+0.87*value),0)
		root.push_input(drag,true)
	else:
		for dir in [-1,1]:
			var action := "move_right" if dir>0 else "move_left"
			if value*dir>0:
				Input.action_press(action,absf(value))
			else:
				Input.action_release(action)

func _pedal(key: int,down: bool) -> void:
	if touch:
		_send(key,down)
	else:
		var action := "handbrake" if key==KEY_SPACE else "move_forward"
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)

func _swipe(key: int) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = pad.buttons[key][0].get_center()
	root.push_input(drag,true)

func _drive_course(mask: int) -> bool:
	transfer.controls.process_mode = Node.PROCESS_MODE_ALWAYS
	var stick := InputEventScreenTouch.new()
	stick.index = 3
	stick.pressed = true
	if touch:
		stick.position = pad.PAD
		root.push_input(stick,true)
	var pedal := 0
	var section := -1
	var release_seen := false
	var swipes := 0
	for frame in 2400:
		await physics_frame
		if w.result!="":
			break
		if not w.running():
			continue
		var track = w.weave
		var gap: String = w.board.weave_gap()
		if w.weave_online() and job.convoy.weave_target>0:
			if not gap.begins_with("LAN rival %d" % job.convoy.weave_target):
				return false
			saw_rival = true
		elif w.weave_best:
			if not gap.begins_with("Best %d" % w.weave_best):
				return false
			saw_best = true
		elif not gap.is_empty():
			return false
		release_seen = release_seen or w.meter.begins_with("RELEASE")
		if (job.hud.radar and job.hud.radar.visible) or (job.hud.mirror and job.hud.mirror.visible):
			return false
		if not w.traffic.fleet.is_empty() or not job.police.patrols.is_empty():
			return false
		if section!=track.zone:
			section = track.zone
			print("Strip ",section," x %.2f speed %.1f " % [car.position.x,car.forward_speed()],w.points," pts ",w.ticker)
		var offset: float = -car.position.z-track.FIRST-track.zone*track.SPACING
		var sliding: bool = (mask & (1<<track.zone))!=0 and offset>=0 and offset<9
		var steer := clampf((326-car.position.x)*0.18-car.linear_velocity.x*0.33+car.angular_velocity.y*0.5,-1,1)
		if sliding:
			steer = 1 if track.zone%2==0 else -1
		_steer(steer if touch else signf(steer) if absf(steer)>0.15 else 0.0)
		var wanted := KEY_SPACE if sliding else (KEY_W if car.forward_speed()<34 else 0)
		if touch and pedal and wanted and pedal!=wanted:
			_swipe(wanted)
			pedal = wanted
			swipes += 1
		elif pedal!=wanted:
			if pedal:
				_pedal(pedal,false)
			pedal = wanted
			if pedal:
				_pedal(pedal,true)
	if pedal:
		_pedal(pedal,false)
	_steer(0)
	if touch:
		if mask and not swipes:
			return false
		stick.pressed = false
		root.push_input(stick,true)
	for i in 6:
		await physics_frame
	print(w.result," %.2f s  " % w.time,w.summary)
	return (not mask or release_seen) and w.result!="" and not w.weave and w.traffic.course_closed and not w.gates.get_child_count()

func _course() -> bool:
	stage = "target comparison"
	if w.Weave.chase_text(1500,2000,1500)!="LAN rival 1500   /   Tied":
		return false
	if w.Weave.chase_text(1499,1500,0)!="Best 1500   /   2 to beat":
		return false
	if w.Weave.chase_text(1501,3000,1500)!="LAN rival 1500   /   Ahead by 1":
		return false
	var longest: String = w.Weave.chase_text(0,0,w.Weave.MAX_SCORE)
	if ThemeDB.fallback_font.get_string_size(longest,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>290:
		return false
	stage = "legacy and malformed records"
	for bad in [{},{"weave_best":-1},{"weave_best":true},{"weave_best":1.5},{"weave_best":4411}]:
		w.load_record(bad)
		if w.weave_best:
			return false
	stage = "start"
	await _tap(KEY_B)
	await _tap(KEY_7)
	if not w.weave or not transfer.seated:
		return false
	stage = "course assets and pause"
	if touch:
		_send(KEY_W,true)
		_swipe(KEY_SPACE)
		if not Input.is_action_pressed("handbrake") or Input.is_action_pressed("move_forward"):
			return false
		_swipe(KEY_W)
		if Input.is_action_pressed("handbrake") or not Input.is_action_pressed("move_forward"):
			return false
		_send(KEY_W,false)
		if Input.is_action_pressed("move_forward"):
			return false
	if w.gates.get_child_count()!=7 or not w.traffic.course_closed:
		return false
	for i in 6:
		var strip = w.gates.get_child(i)
		if strip.get_child_count()!=1 or strip.get_child(0).mesh.get_faces().size()!=720:
			return false
	var font := ThemeDB.fallback_font
	if font.get_string_size(w.board.BRIEFS[w.WEAVE],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x>706 or font.get_string_size(w.board.TIPS[w.WEAVE],HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>706:
		return false
	var left: float = w.countdown
	transfer.controls._pause(true)
	for i in 8:
		await process_frame
	if w.countdown!=left:
		return false
	transfer.controls._pause(false)
	await process_frame
	stage = "straight run"
	if not await _drive_course(0) or w.result!="JOB FAILED" or w.points or job.ksh or w.weave_best:
		return false
	stage = "retry and failed write"
	await _tap(KEY_T)
	if not w.weave or w.weave.zone or w.gates.get_child_count()!=7:
		return false
	job.store.path = slot+"/missing"
	var finished := await _drive_course(63)
	job.store.path = slot
	if not finished or not "Save failed" in w.summary or w.weave_best or job.ksh or job.reputation:
		return false
	stage = "six linked strips"
	await _tap(KEY_T)
	if not await _drive_course(63) or w.result!="JOB COMPLETE" or not "6 / 6" in w.summary:
		return false
	var best: int = w.weave_best
	if job.ksh!=650 or job.reputation!=10 or best<=1050:
		return false
	stage = "restore garage and reload"
	await _tap(KEY_Q)
	if transfer.seated or w.traffic.course_closed or not w.can_open():
		return false
	await _reload()
	_bind()
	if w.weave_best!=best or job.ksh!=650 or job.reputation!=10:
		return false
	stage = "four strips and no repeat reward"
	await _tap(KEY_B)
	await _tap(KEY_7)
	if not await _drive_course(15) or w.result!="JOB COMPLETE" or not "4 / 6" in w.summary:
		return false
	if not saw_best or w.weave_best!=best or w.points>=best or job.ksh!=650 or job.reputation!=10:
		return false
	stage = "board and leave"
	await _tap(KEY_B)
	if not w.menu or w.traffic.course_closed or w.weave:
		return false
	await _tap(KEY_7)
	await _tap(KEY_Q)
	return w.can_open() and not w.weave and not w.traffic.course_closed and not w.gates.get_child_count()

func _until(condition: Callable) -> bool:
	var end := Time.get_ticks_msec()+12000
	while not condition.call():
		if Time.get_ticks_msec()>end:
			return false
		await process_frame
	return true

func _convoy(role: String) -> bool:
	stage = role+" join"
	var net = job.convoy
	if role=="host":
		net.host()
	else:
		net.join("127.0.0.1")
	if not await _until(func(): return net.riders.size()==2):
		return false
	stage = role+" session boundaries"
	# A prior session, another driver's ID or an impossible score must be ignored.
	var remote: int = net.riders.keys()[0]
	net.submit_weave(4000,net.session-1)
	net._accept_weave(0,remote,4000)
	net._accept_weave(remote if net.hosting else 1,remote,4411)
	net._accept_weave(remote if net.hosting else 1,remote,1)
	if not net.weave_scores.is_empty():
		return false
	# An existing personal best must not populate the session board or pay again.
	if role=="a":
		w.weave_best = 3000
	if role=="b":
		await create_timer(4.0).timeout
	stage = role+" drift pass"
	await _tap(KEY_B)
	await _tap(KEY_7)
	var mask := 63 if role=="host" else (15 if role=="a" else 31)
	if not w.weave_online() or not await _drive_course(mask) or w.result!="JOB COMPLETE":
		return false
	var own: int = net.peer.get_unique_id()
	if net.weave_scores.get(own)!=w.points or (role=="b" and not saw_rival):
		return false
	if role=="a":
		if job.ksh or job.reputation or w.weave_best!=3000:
			return false
	elif job.ksh!=650 or job.reputation!=10 or w.weave_best!=w.points:
		return false
	stage = role+" session standings"
	if not await _until(func(): return net.weave_scores.size()==3):
		return false
	net.submit_weave(400,net.session)
	var scores: Array = net.weave_scores.values()
	scores.sort()
	scores.reverse()
	if net.weave_scores[own]!=w.points or not net.scores.is_empty() or not "YOU" in net.weave_board:
		return false
	var position := ["host","b","a"].find(role)
	if scores[position]!=w.points or net.weave_target!=scores[1 if role=="host" else 0]:
		return false
	if net.weave_board.split("    •    ")[position]!="YOU  %d" % w.points:
		return false
	print(role," classification ",scores," ",net.weave_board)
	transfer.controls._pause(true)
	var panel = main.get_node("DriveSettings").convoy
	panel.show()
	await process_frame
	if not net.weave_board in panel.drift.text or panel.drift.get_rect().end.y>720:
		return false
	panel.hide()
	transfer.controls._pause(false)
	stage = role+" session cleanup"
	if role=="b":
		await create_timer(1.8).timeout
		net.leave()
	else:
		if not await _until(func(): return net.weave_scores.size()==2):
			return false
		if net.weave_scores.values().has(scores[1]) or net.weave_board.split("    •    ").size()!=2:
			return false
		if role=="host":
			await create_timer(0.8).timeout
			net.leave()
		elif not await _until(func(): return not net.peer):
			return false
	if not net.weave_scores.is_empty() or net.weave_target or net.weave_board!="" or w.weave_online():
		return false
	await _tap(KEY_Q)
	return w.can_open() and not w.traffic.course_closed and not transfer.seated
