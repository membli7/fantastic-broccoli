extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/pursuit-test-%d.json" % OS.get_process_id()
	await _scene()
	await _enter()
	var passed := await _attacks()
	if passed:
		passed = await _escape(55,795,0,1090)
	if passed:
		passed = await _escape(335,2410,PI,2170)
	await _cleanup()
	if passed:
		print("PURSUIT_OK")
	else:
		push_error("Pursuit failed at "+stage)
	quit(0 if passed else 1)

func _escape(x: float, north: float, yaw: float, portal: float) -> bool:
	await _scene()
	await _enter()
	var job = main.get_node("BeforeKickoff")
	var police = job.police
	var traffic = police.life.motorway
	stage = "air dispatch at "+str(north)
	job.events._place_car(Vector3(x,0.64,-north),yaw,false)
	car.linear_velocity = Vector3(0,0,-45*cos(yaw))
	car.drive(0,0.35,false)
	traffic.last_focus = Vector2(x,north)
	traffic.refresh = 30
	var lane = police.highway.lane_at(traffic.last_focus)
	police._dispatch("Speeding",lane,traffic.last_focus)
	if not police._spawn(lane,traffic.last_focus,60,false):
		return false
	for i in 12:
		await physics_frame
	if not police.air or not police.air.tracking:
		return false
	# Isolate the aircraft from ground sightings after dispatch.
	for i in police.patrols.size():
		police.patrols[i].place(Vector3(55+i*5,0.64,-3620),0)
	stage = "air-only sighting"
	for i in 75:
		await physics_frame
		if not police.air or not police.air.tracking or police.escape_progress>0:
			return false
	stage = "break aerial sight at "+str(portal)
	var covered := false
	for i in 1050:
		traffic.last_focus = Vector2(x,-car.position.z)
		await physics_frame
		if (-car.position.z-portal)*cos(yaw)>3:
			if police.air and police.air.tracking:
				return false
			covered = true
		if police.patrols.is_empty():
			print("Air escape via ",portal," at ",car.position)
			return covered and not police.air and not job.transfer.rig.air_view
	return false

func _attacks() -> bool:
	var job = main.get_node("BeforeKickoff")
	var police = job.police
	var ai = police.tactics
	var traffic = police.life.motorway
	stage = "Roadblock guidance in both directions"
	var marker := Node3D.new()
	main.add_child(marker)
	for direction in [1,-1]:
		var lane_x: float = 60.0-2.5*direction
		var road = police.highway.lane_at(Vector2(lane_x,1200))
		if not police._spawn(road,Vector2(lane_x,1200),150,true):
			return false
		marker.position = Vector3(lane_x,0,-1200)
		if not police._block_warning(marker).contains("Move LEFT"):
			return false
		marker.position.x -= 5*direction
		if not police._block_warning(marker).contains("Hold lane"):
			return false
		police._reset()
	marker.free()
	await physics_frame
	stage = "rear contact geometry"
	if ai.ram_impulse(car,Vector3(0,0,4),6)!=Vector3.ZERO or ai.ram_impulse(car,Vector3(1,0,4),-2)!=Vector3.ZERO:
		return false
	if ai.ram_impulse(car,Vector3(1,0,4),6).length()<=ai.ram_impulse(car,Vector3(1,0,4),2).length():
		return false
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
	stage = "traffic blocks a ram"
	var obstacle := RigidBody3D.new()
	obstacle.position = Vector3(54.3,0.64,-1215)
	var blocked: bool = not ai._clear_flank({"fleet":[{"body":obstacle}]},car,rear.body,1)
	obstacle.free()
	if not blocked:
		return false
	stage = "box and ram"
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
	var front_first := false
	for i in 340:
		traffic.last_focus = Vector2(car.position.x,-car.position.z)
		await physics_frame
		front_first = front_first or car.flat_mask==3
		if car.flat_mask==15:
			break
	print("Spike hit ",car.damage," puncture ",car.puncture)
	if not front_first or car.puncture<=0 or car.damage!=15 or ai.strip:
		return false
	stage = "repair puncture"
	job.ksh = 100
	await _key(KEY_G)
	await _key(KEY_3)
	if car.flat_mask or car.puncture>0 or car.damage!=0 or job.ksh!=70:
		return false
	stage = "dodge through open lane"
	traffic.last_focus = Vector2(55,-car.position.z+170)
	if not ai._deploy(police):
		return false
	var strip_z: float = ai.strip.position.z
	var clear_warning := false
	print("Dodge target ",ai.strip.position," from ",car.position)
	for i in 370:
		traffic.last_focus = Vector2(car.position.x,-car.position.z)
		var target := lerpf(57.5,52.5,smoothstep(0,150,i))
		var correction := (target-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
		car.drive(correction,1,false)
		await physics_frame
		clear_warning = clear_warning or ai.warning.contains("Hold lane")
		if car.position.z<strip_z-4:
			break
	print("Dodge reached ",car.position," damage ",car.damage," ",ai.warning)
	if not clear_warning or ai.strip or car.damage!=0 or car.position.z>=strip_z:
		return false
	stage = "escape cleanup"
	if not ai._deploy(police):
		return false
	police._reset()
	if ai.strip or ai.warning!="" or ai.attacker:
		return false
	stage = "clip the edge with right tyres only"
	police.set_physics_process(false)
	job.events._place_car(Vector3(56.25,0.64,-2570),0,false)
	car.linear_velocity = Vector3(0,0,-42)
	car.drive(0,0.45,false)
	traffic.refresh = 18
	traffic.last_focus = Vector2(56,2570)
	if not ai._deploy(police):
		return false
	for i in 350:
		await physics_frame
		if not ai.strip:
			break
		ai._watch(police,1.0/60)
	if car.flat_mask!=5 or car.damage!=8:
		return false
	for i in 42:
		await physics_frame
	print("Edge hit ",car.tyre_warning()," lateral speed ",car.linear_velocity.x)
	if car.linear_velocity.x<=0.05:
		return false
	car.park()
	for i in 360:
		await physics_frame
	return car.flat_mask==0 and car.puncture==0
