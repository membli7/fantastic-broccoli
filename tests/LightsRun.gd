extends "res://tests/ShiftRun.gd"

func _initialize() -> void:
	slot = "user://lights-%d.json" % OS.get_process_id()
	path = "user://lights-%d.cfg" % OS.get_process_id()
	var initial := ConfigFile.new()
	initial.set_value("drive","Headlights",99)
	initial.set_value("drive","Frame limit",1)
	initial.save(path)
	await _load_drive()
	var ok := await _exercise()
	if not ok:
		push_error("Lights failed at %s, mode %d, reach %.2f" % [stage,job.lights.mode,job.lights.reach])
	paused = false
	await _cleanup()
	DirAccess.remove_absolute(path)
	if ok:
		print("LIGHTS_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _cycle_beams() -> void:
	if not touch:
		await _key(KEY_I)
		return
	transfer.controls._pause(true)
	for i in 3:
		await process_frame
	for down in [true,false]:
		_finger(2,pad.buttons[-19][0].get_center(),down)
	transfer.controls._pause(false)
	for i in 3:
		await process_frame

func _range_is(metres: float) -> bool:
	var lamps = car.get_node("Bodywork").beams
	return lamps.size()==2 and is_equal_approx(lamps[0].spot_range,metres) and is_equal_approx(lamps[1].spot_range,metres)

func _exercise() -> bool:
	stage = "invalid preference"
	if job.lights.mode!=0 or not _range_is(35):
		return false
	await _enter()
	stage = "auto on an open stretch"
	job.events._place_car(Vector3(55,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*36
	for i in 12:
		await physics_frame
	var life = job.police.life
	if life.motorway.fleet.is_empty():
		return false
	life.set_physics_process(false)
	for vehicle in life.motorway.fleet:
		vehicle.body.freeze = true
		vehicle.body.global_position = Vector3(80,0,-2000)
	var lead: RigidBody3D = life.motorway.fleet[0].body
	for i in 90:
		await physics_frame
	if not _range_is(85):
		return false
	stage = "dip and hold"
	lead.global_position = car.global_position+Vector3.FORWARD*65
	for i in 20:
		await physics_frame
	if not _range_is(35):
		return false
	lead.global_position.x += 16
	for i in 18:
		await physics_frame
	if not _range_is(35):
		return false
	stage = "recover on clear road"
	for i in 65:
		await physics_frame
	if not _range_is(85):
		return false
	print("Beams open 85 m, lead 35 m, held 35 m, clear 85 m")
	stage = "fixed low"
	await _cycle_beams()
	for i in 16:
		await physics_frame
	if job.lights.mode!=1 or not _range_is(35):
		return false
	stage = "high reload"
	await _cycle_beams()
	await _cleanup()
	await _load_drive()
	if job.lights.mode!=2 or Engine.max_fps!=45 or not _range_is(35):
		return false
	await _enter()
	# Step the controller between physics frames so all four models see identical inputs.
	stage = "shell changes, directional aim and damage"
	for id in [0,1,2,3,0]:
		car.select_model(id)
		car.linear_velocity = -car.global_basis.z*10
		car.configure(85,0)
		var lamps = car.get_node("Bodywork").beams
		for sign_y in [-1,1]:
			car.angular_velocity = Vector3.UP*sign_y
			for i in 30:
				job.lights.tick(job,1.0/60)
			if not _range_is(85) or lamps[0].visible or lamps[1].light_energy!=3:
				return false
			if lamps[1].rotation_degrees.y*sign_y<5 or lamps[1].spot_angle!=18:
				return false
		car.configure(0,0)
	stage = "reverse"
	car.linear_velocity = car.global_basis.z*10
	for i in 16:
		job.lights.tick(job,1.0/60)
	return _range_is(35) and job.lights.aim==0
