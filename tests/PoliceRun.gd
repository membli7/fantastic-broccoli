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
	if police.unit:
		return false
	stage = "speeding"
	car.linear_velocity = Vector3(0,0,-16)
	car.drive(0,1,false)
	for i in 60:
		await physics_frame
	if not police.unit or police.reason!="Speeding":
		return false
	stage = "pull over"
	car.park()
	for i in 780:
		await physics_frame
		if not police.unit:
			break
	if police.unit or job.ksh!=50:
		print(police.banner.text," balance ",job.ksh)
		return false
	stage = "wrong way"
	job.events._place_car(Vector3(63,0.64,-192),0,false)
	car.linear_velocity = Vector3(0,0,-8)
	car.drive(0,0.55,false)
	for i in 110:
		await physics_frame
	if not police.unit or police.reason!="Wrong way":
		return false
	stage = "evade"
	job.events._place_car(Vector3(330,0.64,-175),0,true)
	for i in 510:
		await physics_frame
	if police.unit or job.ksh!=50:
		return false
	stage = "closed race"
	police.life.closed = true
	car.linear_velocity = Vector3(0,0,-16)
	for i in 90:
		await physics_frame
	return police.unit==null

