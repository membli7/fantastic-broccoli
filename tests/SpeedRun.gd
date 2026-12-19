extends SceneTree

func _initialize() -> void:
	var track := StaticBody3D.new()
	var surface := CollisionShape3D.new()
	surface.shape = BoxShape3D.new()
	surface.shape.size = Vector3(400,1,10000)
	surface.position.y = -0.5
	track.add_child(surface)
	var night := Node.new()
	night.name = "Midnight"
	track.add_child(night)
	root.add_child(track)
	await physics_frame
	var passed := true
	for parts in [0,1]:
		var car = preload("res://vehicles/Supra.tscn").instantiate()
		car.position = Vector3(0,0.64,0)
		track.add_child(car)
		car.configure(0,parts)
		for i in 30:
			await physics_frame
		car.drive(0,1,false)
		var splits := []
		var targets := [60*0.44704,100/3.6,100*0.44704,130*0.44704,150*0.44704]
		for i in 3000:
			await physics_frame
			if splits.size()<targets.size() and car.forward_speed()>=targets[splits.size()]:
				splits.append((i+1)/60.0)
		var peak: float = car.forward_speed()*3.6
		print("Upgrade ",parts," 60 mph, 100 km/h, 100/130/150 mph ",splits," peak km/h ",peak)
		passed = passed and splits.size()==5 and car.gearbox.gear==5
		if parts==0:
			passed = passed and absf(peak-257.5)<2 and absf(splits[0]-4.6)<0.3 and absf(splits[2]-11.1)<0.6
		else:
			passed = passed and peak>265
		car.park()
		while car.forward_speed()>70*0.44704:
			await physics_frame
		var start: Vector3 = car.position
		for i in 240:
			await physics_frame
		var metres := start.distance_to(car.position)
		print("70 mph stop ",metres," m")
		passed = passed and absf(metres-48.77)<2 and car.linear_velocity.length()<0.1
		car.drive(0,1,false,true)
		for i in 210:
			await physics_frame
		passed = passed and not car.boosting and car.nitro<0.01
		car.park()
		for i in 810:
			await physics_frame
		passed = passed and car.nitro==1
		car.position = Vector3(0,0.64,0)
		car.linear_velocity = Vector3(0,0,-30)
		car.drive(0,1,false,true)
		for i in 175:
			await physics_frame
		print("Nitro speed ",car.forward_speed()*3.6," km/h")
		passed = passed and car.boosting and car.forward_speed()*3.6>150
		car.drive(0,1,true,true)
		for i in 2:
			await physics_frame
		passed = passed and not car.boosting
		car.queue_free()
		await process_frame
	for entry in [20.0,30.0]:
		for side in [-1,1]:
			var regular := await _corner(track,entry,side,false)
			var slide := await _corner(track,entry,side,true)
			print("Entry ",entry," side ",side," normal ",regular," drift ",slide)
			passed = passed and slide.x>regular.x+0.25 and slide.y>entry*0.65 and absf(slide.z)<1.5
	var engine := preload("res://vehicles/SupraSound.gd").new()
	var audio_car := preload("res://vehicles/Supra.tscn").instantiate()
	track.add_child(audio_car)
	audio_car.add_child(engine)
	for i in 180:
		engine.gearbox.advance(35.0,1.0/60)
		engine.update(1.0/60,35.0,1.0,true,false)
	passed = passed and engine.gearbox.gear==2 and engine.pressure>0.95 and engine.motor.pitch_scale>2.0
	engine.update(1.0/60,35.0,0.0,false,false)
	passed = passed and engine.valve.playing
	track.queue_free()
	await process_frame
	await process_frame
	if passed:
		print("SPEED_OK")
	quit(0 if passed else 1)


func _corner(track: Node, entry: float, side: int, drift: bool) -> Vector3:
	var car = preload("res://vehicles/Supra.tscn").instantiate()
	car.position = Vector3(0,0.64,0)
	track.add_child(car)
	for i in 30:
		await physics_frame
	car.linear_velocity = Vector3(0,0,-entry)
	car.drive(side,1,drift)
	for i in 90:
		await physics_frame
	var v: Vector3 = car.linear_velocity
	var angle := atan2(side*v.x,-v.z)
	var valid: bool = car.drifting==drift and car.contacts==4 and car.basis.y.y>0.95
	if drift:
		valid = valid and v.dot(car.basis.x)*side < -3
	car.drive(0,1,false)
	for i in 60:
		await physics_frame
	var lateral: float = car.linear_velocity.dot(car.basis.x)
	valid = valid and not car.drifting and car.forward_speed()>0
	car.queue_free()
	await process_frame
	return Vector3(angle,v.length(),lateral) if valid else Vector3(NAN,NAN,NAN)

