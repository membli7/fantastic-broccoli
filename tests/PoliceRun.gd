extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/police-test-%d.json" % OS.get_process_id()
	await _scene()
	var passed := await _police_test()
	await _cleanup()
	if passed:
		print("POLICE_OK")
	else:
		push_error("Police test failed at "+stage)
	quit(0 if passed else 1)

func _police_test() -> bool:
	var job = main.get_node("BeforeKickoff")
	var police = job.police
	var effects = car.get_node("DriveEffects")
	await _enter()
	job.ksh = 150
	stage = "occupied crossing"
	var walker = police.life.walkers[0].body
	var origin: Vector3 = walker.position
	walker.position = Vector3(62,0,-106)
	if police._violation(Vector2(57,106),Vector2(0,6),0,Vector2.UP,0.01)!="Failed to yield":
		return false
	walker.position = origin
	stage = "legal travel"
	job.events._place_car(Vector3(57,0.64,-148),0,false)
	car.linear_velocity = Vector3(0,0,-10)
	car.drive(0,0.5,false)
	for i in 60:
		await physics_frame
	if not police.patrols.is_empty():
		return false
	stage = "speeding"
	car.linear_velocity = Vector3(0,0,-16)
	car.drive(0,1,false)
	for i in 60:
		await physics_frame
	if police.patrols.size()!=1 or police.reason!="Speeding":
		return false
	stage = "boost and repair during pursuit"
	Input.action_press("sprint")
	transfer._drive(0,1,false)
	await _key(KEY_G)
	Input.action_release("sprint")
	if not car.boosting or not effects.flame.visible or car.nitro>=1 or not job.story.mobile:
		return false
	transfer._drive(0,1,false)
	car.configure(10,2)
	job.ksh += 20
	await _key(KEY_3)
	if car.boosting or car.damage!=0 or car.upgrades!=2 or job.ksh!=150 or police.patrols.size()!=1:
		return false
	stage = "drift during pursuit"
	transfer._drive(1,1,true)
	for i in 8:
		await physics_frame
	if not car.drifting or car.boosting or police.patrols.size()!=1:
		return false
	if effects.flame.visible or effects.written<2 or not effects.smoke[0].emitting or not effects.smoke[1].emitting:
		return false
	var old_mark: Transform3D = effects.rubber.get_instance_transform(0)
	stage = "pull over"
	car.park()
	for i in 4:
		await physics_frame
	if effects.smoke[0].emitting or effects.smoke[1].emitting or old_mark!=effects.rubber.get_instance_transform(0):
		return false
	for i in 780:
		await physics_frame
		if police.patrols.is_empty():
			break
	if not police.patrols.is_empty() or job.ksh!=50:
		print(police.banner.text," balance ",job.ksh)
		return false
	stage = "wrong way"
	job.events._place_car(Vector3(63,0.64,-224),0,false)
	car.linear_velocity = Vector3(0,0,-8)
	car.drive(0,0.55,false)
	for i in 110:
		await physics_frame
	if police.patrols.size()!=1 or police.reason!="Wrong way":
		return false
	stage = "interceptor"
	police.pressure = police.BACKUP_AT-0.05
	for i in 12:
		await physics_frame
	if police.patrols.size()!=2:
		return false
	stage = "roadblock"
	police.pressure = police.BLOCK_AT-0.05
	for i in 12:
		await physics_frame
	if police.patrols.size()!=3 or not police.roadblock or police.lamps.size()!=6:
		return false
	if police.roadblock.body.position.distance_to(car.position)<55:
		return false
	stage = "roadblock release"
	police.block_time = 0.05
	for i in 6:
		await physics_frame
	if police.roadblock or police.patrols.size()!=3:
		return false
	stage = "evade"
	job.events._place_car(Vector3(330,0.64,-175),0,true)
	for i in 150:
		await physics_frame
	if police.escape_progress<0.25:
		return false
	stage = "interceptor reacquires alone"
	police.patrols[1].place(Vector3(330,0.64,-156),0)
	for i in 6:
		await physics_frame
	if police.escape_progress!=0 or police.last_seen.distance_to(car.position)>2:
		return false
	stage = "escape on foot"
	job.events._place_car(Vector3(48,0.64,-85),0,false)
	for i in 30:
		await physics_frame
	transfer.request()
	for i in 6:
		await physics_frame
	if transfer.seated or police.patrols.size()!=3:
		return false
	for i in 300:
		await physics_frame
	if not police.patrols.is_empty() or not police.lamps.is_empty() or job.ksh!=50:
		return false
	stage = "second pursuit and escape by car"
	await _enter()
	police._dispatch("Speeding",police.life.lanes[0],Vector2(330,200))
	for i in 440:
		await physics_frame
	if police.patrols.size()!=1 or police.pressure!=0:
		return false
	for i in 60:
		await physics_frame
	if not police.patrols.is_empty():
		return false
	stage = "delivery repairs and insufficient funds"
	if effects.written!=0 or effects.rubber.visible_instance_count!=0:
		return false
	job.step = 2
	car.configure(30,2)
	await _key(KEY_G)
	await _key(KEY_3)
	if car.damage!=30 or job.ksh!=50:
		return false
	job.ksh = 60
	await _key(KEY_G)
	await _key(KEY_3)
	if car.damage!=0 or job.ksh!=0 or job.step!=2:
		return false
	stage = "closed race"
	police.life.closed = true
	car.linear_velocity = Vector3(0,0,-16)
	for i in 90:
		await physics_frame
	return police.patrols.is_empty()


