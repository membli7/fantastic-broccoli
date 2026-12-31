extends "res://tests/ShiftRun.gd"

const Bench = preload("res://vehicles/Workshop.gd")

func _initialize() -> void:
	slot = "user://tune-%d.json" % OS.get_process_id()
	path = "user://tune-%d.cfg" % OS.get_process_id()
	await _load_drive()
	var ok := await _garage()
	if ok:
		ok = await _race_build()
	if ok:
		ok = await _road()
	if not ok:
		push_error("Handling tune failed at "+stage)
	for action in ["move_right","move_left","move_forward","move_back","handbrake"]:
		Input.action_release(action)
	await _cleanup()
	if ok:
		print("TUNE_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _tap(key: int) -> void:
	if touch:
		for down in [true,false]:
			_finger(3,pad.buttons[key][0].get_center(),down)
		for i in 5:
			await physics_frame
	else:
		await _key(key)

func _garage() -> bool:
	stage = "optional settings"
	var old := Bench.new()
	old.load_record({"handling":[2,99,-1,"1"],"liveries":[4,5,-1,"2"]})
	if old.liveries!=[4,0,0,0] or old.handling!=[2,0,0,0]:
		return false
	for data in [{},{"handling":true},{"handling":[1,2]},{"handling":[1.5,INF,null,{}]}]:
		old.load_record(data)
		if old.liveries!=[0,0,0,0] or old.handling!=[0,0,0,0]:
			return false
	stage = "crew board and back"
	await _tap(KEY_U)
	await _tap(KEY_4)
	await _tap(KEY_2)
	if job.jobs.page!=6 or job.jobs.race.league.choice!=1:
		return false
	await _tap(KEY_Q)
	await _tap(KEY_Q)
	await _tap(KEY_B)
	stage = "garage rival selection"
	var before: int = job.story.crew
	await _tap(KEY_G)
	await _tap(KEY_2)
	if not job.story.menu or job.story.crew!=(before+1)%3:
		return false
	stage = "preview and cancel"
	var bench = car.workshop
	await _tap(KEY_V)
	if not job.jobs.menu or job.jobs.page!=4 or (touch and pad.buttons[KEY_ENTER][1]!="FIT BUILD"):
		return false
	for pattern in [1,2,3,4,0,1]:
		await _tap(KEY_8)
		if bench.preview_livery!=pattern or job.jobs.board.display_body.enamel.get_shader_parameter("livery")!=pattern or bench.liveries[0]:
			return false
	await _tap(KEY_7)
	if bench.preview_handling!=1 or car.handling.name!="Street":
		return false
	await _tap(KEY_Q)
	await _tap(KEY_V)
	if bench.preview_livery or bench.preview_handling:
		return false
	stage = "unaffordable bundle"
	await _tap(KEY_8)
	await _tap(KEY_7)
	await _tap(KEY_4)
	await _tap(KEY_ENTER)
	if not "Need" in bench.message or bench.handling[0] or job.ksh:
		return false
	stage = "failed save rollback"
	job.ksh = 350
	job.store.path = slot+"/missing"
	await _tap(KEY_ENTER)
	job.store.path = slot
	if bench.liveries[0] or not "failed" in bench.message or bench.handling[0] or bench.preview_handling!=1 or job.ksh!=350 or bench.builds[0]!=bench.BASE:
		return false
	stage = "retry paid bundle"
	await _tap(KEY_ENTER)
	if car.handling.name!="Touring" or job.ksh or bench.builds[0][3]!=1:
		return false
	for i in 3:
		await _tap(KEY_4)
	stage = "refit stock and switch models"
	await _tap(KEY_ENTER)
	if car.handling.name!="Touring" or job.ksh or bench.builds[0]!=[0,0,0,0,0,1]:
		return false
	await _tap(KEY_B)
	for model in [1,2,3,0]:
		car.select_model(model)
		if car.get_node("Bodywork").enamel.get_shader_parameter("livery")!=(1 if model==0 else 0):
			return false
		if car.handling.name!=("Touring" if model==0 else "Street"):
			return false
	stage = "save reload"
	main.queue_free()
	await process_frame
	await process_frame
	await _load_drive()
	if car.workshop.liveries!=[1,0,0,0] or car.get_node("Bodywork").enamel.get_shader_parameter("livery")!=1 or car.workshop.builds[0][5]!=1 or car.workshop.handling!=[1,0,0,0] or car.handling.name!="Touring":
		return false
	await _tap(KEY_B)
	await _tap(KEY_V)
	for i in [2,3,0]:
		await _tap(KEY_7)
		await _tap(KEY_ENTER)
		if car.handling.name!=Bench.HANDLING[i].name or job.ksh:
			return false
	await _tap(KEY_B)
	return not job.jobs.busy() and car.handling.name=="Street"

func _race_build() -> bool:
	stage = "selected race car preview"
	var w = job.jobs
	var bench = car.workshop
	w.auction.owned = 9
	job.ksh = 900
	var original: Array = bench.builds[0].duplicate()
	var limit: float = car.spec.speed_limit
	await _tap(KEY_U)
	await _tap(KEY_2)
	await _tap(KEY_3)
	await _tap(KEY_4)
	await _tap(KEY_V)
	if w.page!=4 or w.board.shown!=3:
		return false
	await _tap(KEY_Q)
	if w.page!=6:
		return false
	await _tap(KEY_Q)
	await _tap(KEY_V)
	print("Race ride ",w.race.ride," showroom ",w.board.shown," street car ",car.model)
	if w.page!=4 or w.race.ride!=3 or w.board.shown!=3 or car.model!=0:
		return false
	if touch and ("ENGINE" not in pad.buttons[KEY_4][1] or pad.buttons.has(KEY_SPACE)):
		return false
	var proposed: float = car.tuned_limit(1,3)
	stage = "race build rollback"
	for key in [KEY_1,KEY_4,KEY_6,KEY_7,KEY_8]:
		await _tap(key)
	if job.ksh!=900 or bench.builds[3]!=Bench.BASE or w.board.shown_livery!=1:
		return false
	w.ops.loan[0] = 3
	await _tap(KEY_ENTER)
	w.ops.loan[0] = -1
	if job.ksh!=900 or "unavailable" not in bench.message or bench.builds[3]!=Bench.BASE:
		return false
	job.store.path = slot+"/missing"
	await _tap(KEY_ENTER)
	job.store.path = slot
	if job.ksh!=900 or bench.builds[3]!=Bench.BASE or bench.kits[3] or bench.unlocked[3] or bench.liveries[3] or bench.handling[3]:
		return false
	stage = "race build retry and free refit"
	for i in 2:
		await _tap(KEY_ENTER)
		if job.ksh or not bench.message.begins_with("Saved") or bench.builds[3]!=[1,0,0,1,0,1]:
			return false
	if bench.builds[0]!=original or car.model!=0 or car.spec.speed_limit!=limit or car.handling.name!="Street":
		return false
	await _tap(KEY_Q)
	if w.page!=5 or w.race.ride!=3 or w.race.bet!=1:
		return false
	stage = "insufficient cash after fitting"
	await _tap(KEY_ENTER)
	if w.index!=-1 or not "Insufficient" in w.race.message or job.ksh:
		return false
	for i in range(1,w.race.STAKES.size()):
		await _tap(KEY_3)
	stage = "race launch with build"
	await _tap(KEY_ENTER)
	if w.index!=10 or car.model!=3 or car.handling.name!="Touring" or car.spec.speed_limit!=proposed:
		return false
	print("Race limiter ",car.spec.speed_limit," m/s, handling ",car.handling.name," KSh ",job.ksh)
	for i in 3:
		await _tap(KEY_Q)
	if w.busy() or car.model!=0 or car.spec.speed_limit!=limit:
		return false
	stage = "race build reload"
	main.queue_free()
	await process_frame
	await process_frame
	await _load_drive()
	bench = car.workshop
	return bench.builds[0]==original and bench.builds[3]==[1,0,0,1,0,1] and bench.kits[3]==1 and bench.handling[3]==1 and bench.liveries[3]==1 and job.ksh==0

func _straight(speed: float) -> void:
	job.events._place_car(Vector3(60,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*speed
	for i in 8:
		await physics_frame

func _steer(dir: int,down: bool) -> void:
	if touch:
		_finger(6,pad.PAD+Vector2(dir*76,0),down)
	else:
		var action := "move_right" if dir>0 else "move_left"
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)

func _handbrake(down: bool) -> void:
	if touch:
		_finger(2,pad.buttons[KEY_SPACE][0].get_center(),down)
	elif down:
		Input.action_press("handbrake")
	else:
		Input.action_release("handbrake")

func _road() -> bool:
	await _enter()
	job.police.set_physics_process(false)
	job.police.life.set_physics_process(false)
	var throttle := []
	var shift := []
	var angle := []
	var top: float = car.spec.speed_limit
	for mode in 4:
		car.workshop.handling[car.model] = mode
		var name: String = car.handling.name
		stage = name+" throttle"
		await _straight(32)
		_pedal(KEY_W,true)
		for i in 3:
			await physics_frame
		throttle.append(car._pedal)
		_pedal(KEY_W,false)
		_pedal(KEY_S,true)
		await physics_frame
		if car._pedal!=-1 or car.spec.speed_limit!=top:
			return false
		_pedal(KEY_S,false)
		stage = name+" steering"
		await _straight(55)
		_steer(1,true)
		for i in 15:
			await physics_frame
		_steer(1,false)
		for i in 75:
			await physics_frame
		shift.append(car.position.x-60)
		stage = name+" controlled slide"
		var peak := 0.0
		for direction in [-1,1]:
			await _straight(32)
			_steer(direction,true)
			_handbrake(true)
			for i in 22:
				await physics_frame
			if not car.drifting or not name in hud.boost.text or not "°" in hud.boost.text:
				return false
			var slip := rad_to_deg(atan2(absf(car.linear_velocity.dot(car.global_basis.x)),car.forward_speed()))
			if direction==1 and absf(peak-slip)>0.3:
				return false
			peak = slip
			_handbrake(false)
			_steer(direction,false)
			for i in 50:
				await physics_frame
			if car.drifting or absf(car.angular_velocity.y)>0.2 or absf(car.linear_velocity.dot(car.global_basis.x))>1:
				return false
		angle.append(peak)
		print("%s   pedal %.2f   lateral %.3f m   drift %.2f°" % [name,throttle[mode],shift[mode],peak])
	stage = "distinct profiles"
	return throttle[1]<throttle[0] and throttle[0]<throttle[2] and shift[1]<shift[0]-0.25 and shift[2]>shift[0]+0.1 and angle[1]<angle[0]-1 and angle[3]>angle[0]+1
