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
	if not police.patrols.is_empty():
		return false
	await _cleanup()
	await _scene()
	await _enter()
	return await _highway()

func _highway() -> bool:
	var job = main.get_node("BeforeKickoff")
	var police = job.police
	stage = "A1 full throttle during pursuit"
	job.events._place_car(Vector3(55,0.64,-302),0,false)
	car.configure(0,0)
	car.drive(0,1,false)
	var peak := 0.0
	var heat := 0
	var original = null
	var traffic = police.life.motorway
	var passed := {}
	var heading_back := false
	var block_at := INF
	for i in 3700:
		await physics_frame
		if police.roadblock:
			block_at = -police.roadblock.body.position.z
		var remaining := block_at+car.position.z
		var x := 55.0
		if remaining<130 and remaining> 10:
			x = 53.1
		for v in traffic.fleet:
			var ahead: float = car.position.z-v.body.position.z
			if absf(ahead)<1.2:
				if v.index<2:
					passed[v.body.get_instance_id()] = true
				else:
					heading_back = true
			if v.index==0 and ahead> -10 and ahead<45:
				x = maxf(x,55)
		var steer := (x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
		car.drive(clampf(steer,-1,1),1,false)
		if not police.patrols.is_empty():
			if not original:
				original = police.patrols[0]
			if original!=police.patrols[0]:
				return false
			heat = maxi(heat,police.patrols.size())
			if police.escape_progress==0:
				peak = maxf(peak,car.linear_velocity.length()*3.6)
		if i%600==599:
			print("Highway ",car.position," speed ",car.linear_velocity.length()*3.6," ",police.banner.text)
		if -car.position.z>3700:
			break
	print("Chase peak ",peak," heat ",heat," damage ",car.damage," overtakes ",passed.size())
	if peak<256 or heat<3 or car.damage>0 or passed.size()<4 or not heading_back:
		return false
	stage = "highway checkpoint"
	car.park()
	for i in 500:
		await physics_frame
	if not job.checkpoint():
		return false
	var saved := car.position
	print("Highway stop ",saved," damage ",car.damage)
	await _reload()
	if not transfer.seated or car.position.distance_to(saved)>1:
		return false
	stage = "north bend and A2 return"
	var lane: Curve2D = main.get_node("World/District").highway.lanes[0]
	for i in 15000:
		var point := Vector2(car.position.x,-car.position.z)
		if point.x>300 and point.y<310:
			print("A2 city return ",point," damage ",car.damage)
			if car.damage!=0:
				return false
			return await _traffic_stop()
		var progress := lane.get_closest_offset(point)
		var goal := lane.sample_baked(minf(progress+15,lane.get_baked_length()))
		var tangent := lane.sample_baked(progress+14).direction_to(goal)
		goal += Vector2(-tangent.y,tangent.x)*0.5
		if point.y<340:
			goal = Vector2(334.5,270)
		var forward := Vector2(-car.basis.z.x,car.basis.z.z)
		var error := forward.angle_to(goal-point)
		var target := 21.0 if point.y>4450 else 28.0
		if point.y<400:
			target = 10
		car.drive(clampf(-error*3,-1,1),clampf((target-car.linear_velocity.length())*0.85,-1,1),false)
		await physics_frame
	print("Route stalled at ",car.position)
	return false

func _traffic_stop() -> bool:
	stage = "highway queue behind parked Supra"
	var job = main.get_node("BeforeKickoff")
	var traffic = job.police.life.motorway
	job.events._place_car(Vector3(52.5,0.64,-1800),0,false)
	var saw_braking := false
	var stopped := false
	var passing := false
	for i in 1250:
		await physics_frame
		for v in traffic.fleet:
			var gap: float = v.body.position.z-car.position.z
			if v.index==0 and gap>0 and gap<100:
				saw_braking = saw_braking or (v.brake.visible and v.body.linear_velocity.length()>4)
				stopped = stopped or (gap>5 and gap<12 and v.body.linear_velocity.length()<0.4)
			if v.index==1 and absf(gap)<3 and v.body.linear_velocity.length()>15:
				passing = true
		if stopped and passing and saw_braking:
			return car.damage==0 and traffic.fleet.size()<=traffic.MAX_ACTIVE
	print("Brake ",saw_braking," stopped ",stopped," passing ",passing)
	return false



