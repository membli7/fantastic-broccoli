extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/pursuit-test-%d.json" % OS.get_process_id()
	await _scene()
	await _enter()
	var passed := await _attacks()
	await _cleanup()
	if passed:
		print("PURSUIT_OK")
	else:
		push_error("Pursuit failed at "+stage)
	quit(0 if passed else 1)

func _attacks() -> bool:
	var job = main.get_node("BeforeKickoff")
	var police = job.police
	var ai = police.tactics
	var traffic = police.life.motorway
	stage = "box and ram"
	job.events._place_car(Vector3(52.5,0.64,-1220),0,false)
	car.linear_velocity = Vector3(0,0,-44)
	car.drive(0,0.35,false)
	traffic.refresh = 30
	traffic.last_focus = Vector2(52.5,1330)
	var lane = police.highway.lanes[0]
	police._dispatch("Speeding",lane,Vector2(52.5,1220))
	if not police._spawn(lane,Vector2(52.5,1220),60,false,true):
		return false
	var rear = police.patrols[0]
	var lead = police.patrols[1]
	rear.place(Vector3(52.5,0.64,-1208),0)
	rear.body.linear_velocity = car.linear_velocity
	var box := false
	var ram := false
	var hit := false
	for i in 300:
		await physics_frame
		box = box or (lead.tactic=="screen" and rear.tactic=="flank" and lead.target_speed<car.forward_speed())
		ram = ram or rear.tactic=="ram"
		if ram and car.get_contact_count()>0 and car.position.distance_to(rear.body.position)<5:
			hit = true
			break
	print("Box ",box," ram ",ram," contact ",hit," rear ",rear.body.position," car ",car.position)
	if not (box and ram and hit):
		return false
	for i in 6:
		await physics_frame
	print("After impact ",car.linear_velocity)
	if car.linear_velocity.x>= -0.5:
		return false
	police._reset()
	stage = "spike deployment and impact"
	await _scene()
	await _enter()
	job = main.get_node("BeforeKickoff")
	police = job.police
	ai = police.tactics
	traffic = police.life.motorway
	job.events._place_car(Vector3(57.5,0.64,-1520),0,false)
	traffic.refresh = 20
	traffic.last_focus = Vector2(57.5,1700)
	car.linear_velocity = Vector3(0,0,-71)
	car.drive(0,1,false)
	lane = police.highway.lanes[0]
	police._dispatch("Speeding",lane,Vector2(57.5,1520))
	for gap in [60,95]:
		if not police._spawn(lane,Vector2(57.5,1520),gap,false):
			return false
	police.pressure = 32
	for i in 6:
		await physics_frame
	if not ai.strip or not ai.warning.contains("LEFT") or car.position.distance_to(ai.strip.position)<320:
		return false
	for i in 340:
		traffic.last_focus = Vector2(car.position.x,-car.position.z)
		await physics_frame
		if car.puncture>0:
			break
	print("Spike hit ",car.damage," puncture ",car.puncture)
	if car.puncture<=0 or car.damage!=15 or ai.strip:
		return false
	stage = "repair puncture"
	job.ksh = 100
	await _key(KEY_G)
	await _key(KEY_3)
	if car.puncture>0 or car.damage!=0 or job.ksh!=70:
		return false
	stage = "dodge through open lane"
	traffic.last_focus = Vector2(55,-car.position.z+170)
	if not ai._deploy(police):
		return false
	var strip_z: float = ai.strip.position.z
	print("Dodge target ",ai.strip.position," from ",car.position)
	for i in 370:
		traffic.last_focus = Vector2(car.position.x,-car.position.z)
		var target := lerpf(57.5,52.5,smoothstep(0,150,i))
		var correction := (target-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
		car.drive(correction,1,false)
		await physics_frame
		if car.position.z<strip_z-4:
			break
	print("Dodge reached ",car.position," damage ",car.damage," ",ai.warning)
	if ai.strip or car.damage!=0 or car.position.z>=strip_z:
		return false
	stage = "escape cleanup"
	if not ai._deploy(police):
		return false
	police._reset()
	return not ai.strip and ai.warning=="" and not ai.attacker
