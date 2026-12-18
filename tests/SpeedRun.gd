extends SceneTree

func _initialize() -> void:
	var track := StaticBody3D.new()
	var surface := CollisionShape3D.new()
	surface.shape = BoxShape3D.new()
	surface.shape.size = Vector3(40,1,1200)
	surface.position.y = -0.5
	track.add_child(surface)
	var night := Node.new()
	night.name = "Midnight"
	track.add_child(night)
	root.add_child(track)
	await physics_frame
	var passed := true
	for parts in [0,1]:
		var car = preload("res://vehicles/Hatchback.tscn").instantiate()
		car.position = Vector3(0,0.64,0)
		track.add_child(car)
		car.configure(0,parts)
		for i in 30:
			await physics_frame
		car.drive(0,1,false)
		var to_fifty := 0.0
		for i in 1200:
			await physics_frame
			if to_fifty==0 and car.forward_speed()*3.6>=50:
				to_fifty = (i+1)/60.0
		var peak: float = car.forward_speed()*3.6
		var start: Vector3 = car.position
		car.park()
		for i in 240:
			await physics_frame
		var metres := start.distance_to(car.position)
		print("Engine upgrade ",parts," 0-50 km/h ",to_fifty," s, 20 s speed ",peak," km/h, stopping distance ",metres," m")
		passed = passed and to_fifty>0 and to_fifty<4 and peak>78 and metres<40 and car.linear_velocity.length()<0.1
		car.drive(0,1,false,true)
		for i in 210:
			await physics_frame
		passed = passed and not car.boosting and car.nitro<0.01
		car.park()
		for i in 810:
			await physics_frame
		passed = passed and car.nitro==1
		car.position = Vector3(0,0.64,0)
		car.linear_velocity = Vector3(0,0,-peak/3.6)
		car.drive(0,1,false,true)
		for i in 175:
			await physics_frame
		print("Nitro speed ",car.forward_speed()*3.6," km/h")
		passed = passed and car.boosting and car.forward_speed()*3.6>peak+20
		car.drive(0,1,true,true)
		for i in 2:
			await physics_frame
		passed = passed and not car.boosting
		car.queue_free()
		await process_frame
	if passed:
		print("SPEED_OK")
	quit(0 if passed else 1)

