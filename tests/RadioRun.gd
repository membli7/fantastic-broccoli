extends "res://tests/PadRun.gd"

func _initialize() -> void:
	slot = "user://radio-pad-%d.json" % OS.get_process_id()
	await _load_drive()
	var ok := await _stakes()
	if ok:
		ok = await _radio_test()
	if ok:
		ok = await _finish_stakes()
	if not ok:
		push_error("Radio failed at %s, job %d, row %d, %s" % [stage,job.jobs.index,job.jobs.radio_cursor,job.jobs.summary])
	paused = false
	await _cleanup()
	if ok:
		print("RADIO_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _press_pad(code: JoyButton) -> void:
	_tap_pad(code)
	await _ticks(5)

func _radio_test() -> bool:
	var w = job.jobs
	stage = "open, wrap and cancel"
	await _press_pad(JOY_BUTTON_DPAD_UP)
	if not w.menu or not w.pad_radio() or w.radio_cursor!=0:
		return false
	await _press_pad(JOY_BUTTON_DPAD_UP)
	if w.radio_cursor!=6:
		return false
	await _press_pad(JOY_BUTTON_B)
	if w.busy() or transfer.seated:
		return false
	var font := ThemeDB.fallback_font
	for id in [0,1,2,3,16,17,18]:
		stage = "dispatch %d" % id
		await _press_pad(JOY_BUTTON_DPAD_UP)
		await _press_pad(JOY_BUTTON_DPAD_DOWN)
		if not w.pad_radio() or w.RADIO_JOBS[w.radio_cursor]!=id:
			return false
		if font.get_string_size(w.board.pad_tip(id),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>706:
			return false
		await _press_pad(JOY_BUTTON_A)
		if w.index!=id or not transfer.seated or not car.freeze or w.menu:
			return false
		await _press_pad(JOY_BUTTON_BACK)
		if w.busy() or transfer.seated or w.traffic.course_closed or not w.can_open():
			return false
	print("Dispatched all seven jobs and returned on foot")
	stage = "seated launch and pause"
	await _press_pad(JOY_BUTTON_Y)
	await _ticks(8)
	if not transfer.seated:
		return false
	await _press_pad(JOY_BUTTON_DPAD_UP)
	for i in 2:
		await _press_pad(JOY_BUTTON_DPAD_UP)
	await _press_pad(JOY_BUTTON_A)
	if not w.duel:
		return false
	_button(JOY_BUTTON_B,true)
	if not w.duel.trigger:
		return false
	_tap_pad(JOY_BUTTON_START)
	_button(JOY_BUTTON_B,false)
	if not paused or w.duel.trigger:
		return false
	_tap_pad(JOY_BUTTON_START)
	stage = "clear drone duel"
	_button(JOY_BUTTON_B,true)
	_axis(JOY_AXIS_TRIGGER_RIGHT,1)
	var shots := 0
	var beam := false
	var saw_hint := false
	for frame in 2800:
		await physics_frame
		if w.result!="":
			break
		if not w.running():
			continue
		var duel = w.duel
		if duel.beam.visible and not beam:
			shots += 1
		beam = duel.beam.visible
		saw_hint = saw_hint or "Hold B" in w.goal
		# Steer with the analog stick through normal input, chassis and tyre physics.
		var steering: float = (duel.target_x-car.position.x)*0.038-car.linear_velocity.x*0.042+car.angular_velocity.y*0.19
		var stick := clampf(steering/car.steering_range(car.forward_speed()),-1,1)
		_axis(JOY_AXIS_LEFT_X,signf(stick)*0.16+stick*0.84)
	_axis(JOY_AXIS_LEFT_X,0)
	_axis(JOY_AXIS_TRIGGER_RIGHT,0)
	_button(JOY_BUTTON_B,false)
	print(w.result," ",w.summary," shots ",shots)
	if w.result!="JOB COMPLETE" or shots!=9 or not saw_hint or job.ksh!=800 or job.reputation!=10:
		return false
	stage = "retry, lose, return to board"
	await _press_pad(JOY_BUTTON_A)
	if not w.duel or w.duel.trigger or w.duel.shield!=3:
		return false
	await _ticks(1050)
	if w.result!="JOB FAILED":
		return false
	await _press_pad(JOY_BUTTON_DPAD_UP)
	if not w.menu or w.radio_cursor!=4 or not w.pad_radio():
		return false
	await _press_pad(JOY_BUTTON_B)
	return transfer.seated and not w.busy() and job.ksh==800 and job.reputation==10

func _stakes() -> bool:
	var w = job.jobs
	var r = w.race
	stage = "race board on foot"
	await _press_pad(JOY_BUTTON_DPAD_LEFT)
	if not w.menu or w.page!=5 or r.bet!=0:
		return false
	stage = "pause on the race board"
	_tap_pad(JOY_BUTTON_START)
	if not paused:
		return false
	_tap_pad(JOY_BUTTON_START)
	await _press_pad(JOY_BUTTON_DPAD_UP)
	if r.crew!=1:
		return false
	for i in 2:
		await _press_pad(JOY_BUTTON_DPAD_UP)
	await _press_pad(JOY_BUTTON_X)
	await _press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	if r.crew!=0 or w.index!=-1 or r.message.is_empty() or job.ksh!=0:
		return false
	await _press_pad(JOY_BUTTON_B)
	if w.busy():
		return false
	stage = "roster wrap, cancel and confirm"
	await _press_pad(JOY_BUTTON_DPAD_LEFT)
	if r.bet!=0:
		return false
	await _press_pad(JOY_BUTTON_Y)
	await _press_pad(JOY_BUTTON_DPAD_UP)
	if w.page!=6 or r.league.choice!=-1:
		return false
	await _press_pad(JOY_BUTTON_B)
	await _press_pad(JOY_BUTTON_Y)
	_tap_pad(JOY_BUTTON_A)
	await _press_pad(JOY_BUTTON_A)
	if w.page!=5 or not w.menu or r.league.partner!=0:
		return false
	await _press_pad(JOY_BUTTON_LEFT_SHOULDER)
	if not r.league.lead:
		return false
	stage = "crew start and boost"
	await _press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	if w.index!=10 or not r.league.mate or not transfer.seated:
		return false
	await _press_pad(JOY_BUTTON_B)
	if r.league.used:
		return false
	await _ticks(182)
	await _press_pad(JOY_BUTTON_B)
	if not r.league.used or not "View" in w.status():
		return false
	stage = "forfeit guard and return on foot"
	await _press_pad(JOY_BUTTON_BACK)
	if w.result!="" or r.forfeit<=0:
		return false
	await _press_pad(JOY_BUTTON_BACK)
	if w.result!="RACE LOST":
		return false
	await _press_pad(JOY_BUTTON_DPAD_LEFT)
	if w.page!=5 or not w.menu:
		return false
	await _press_pad(JOY_BUTTON_Y)
	await _press_pad(JOY_BUTTON_DPAD_UP)
	await _press_pad(JOY_BUTTON_A)
	if r.league.partner!=-1:
		return false
	await _press_pad(JOY_BUTTON_B)
	print("Controller crew grid, boost, forfeit and solo selection passed")
	return not transfer.seated and not w.busy()

func _finish_stakes() -> bool:
	var w = job.jobs
	var r = w.race
	stage = "controller car choice and single wager"
	w.auction.owned = 9
	await _press_pad(JOY_BUTTON_DPAD_LEFT)
	await _press_pad(JOY_BUTTON_DPAD_DOWN)
	if r.ride!=3:
		return false
	stage = "controller race workshop"
	await _press_pad(JOY_BUTTON_DPAD_RIGHT)
	if w.page!=4 or w.board.shown!=3 or not w.pad_races():
		return false
	await _press_pad(JOY_BUTTON_DPAD_LEFT)
	await _press_pad(JOY_BUTTON_DPAD_UP)
	await _press_pad(JOY_BUTTON_DPAD_RIGHT)
	if w.tune_cursor!=7 or car.workshop.draft[0]!=8 or w.board.shown_livery!=1:
		return false
	await _press_pad(JOY_BUTTON_A)
	await _press_pad(JOY_BUTTON_DPAD_DOWN)
	await _press_pad(JOY_BUTTON_DPAD_RIGHT)
	await _press_pad(JOY_BUTTON_B)
	if w.page!=5 or w.tune_cursor!=0 or car.workshop.builds[3][0]!=8 or car.workshop.liveries[3]!=1:
		return false
	if car.model!=0 or car.workshop.builds[0]!=car.workshop.BASE or job.ksh!=800:
		return false
	stage = "single wager after fitting"
	await _press_pad(JOY_BUTTON_X)
	_tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	if w.index!=10 or car.model!=3 or job.ksh!=700:
		return false
	stage = "controller Bridge Sprint finish"
	_axis(JOY_AXIS_TRIGGER_RIGHT,1)
	_button(JOY_BUTTON_A,true)
	for i in 3500:
		await physics_frame
		if w.result!="":
			break
		if w.running():
			var steer: float = (r.CENTER[0]-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
			var stick := clampf(steer/car.steering_range(car.forward_speed()),-1,1)
			_axis(JOY_AXIS_LEFT_X,signf(stick)*0.16+stick*0.84)
	_axis(JOY_AXIS_LEFT_X,0)
	_axis(JOY_AXIS_TRIGGER_RIGHT,0)
	_button(JOY_BUTTON_A,false)
	print("Controller Bridge ",w.result," at ms ",r.gate_times," KSh ",job.ksh," ",w.summary)
	if w.result!="RACE WON" or r.gate_times.size()!=3 or r.times[0]!=r.gate_times.back() or job.ksh!=1050:
		return false
	await _press_pad(JOY_BUTTON_B)
	return transfer.seated and not w.busy() and car.model==0
