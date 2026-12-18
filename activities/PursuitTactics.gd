extends RefCounted

const Road = preload("res://world/Highway.gd")
var warning := ""
var strip: Node3D
var strip_direction := 0.0
var strip_life := 0.0
var previous := PackedVector3Array()
var next_strip := 31.0
var ram_time := 0.0
var cooldown := 0.0
var attacker
var blocker
var committed_x := 0.0
var side := 1.0

func reset() -> void:
	_remove_strip()
	next_strip = 31
	warning = ""
	attacker = null
	blocker = null
	ram_time = 0
	cooldown = 0

func _middle(car: RigidBody3D) -> float:
	var center := Road.WEST if car.position.x<Road.CENTER else Road.EAST
	return center-5*signf(car.basis.z.z)

func straight(car: RigidBody3D) -> bool:
	var north := -car.position.z
	return north>560 and north<Road.BEND-300 and absf(car.basis.z.z)>0.96 \
		and absf(car.position.x-_middle(car))<5 and car.forward_speed()>32

func clear_approach(traffic, at: Vector3, direction: float, speed: float) -> bool:
	for vehicle in traffic.fleet:
		var body: RigidBody3D = vehicle.body
		var gap := (at.z-body.position.z)*direction
		var closing := speed+body.linear_velocity.z*direction
		if absf(at.x-body.position.x)<2.4 and gap>=0 and gap<12+maxf(0,closing)*5:
			return false
	return true

func update(police, dt: float, spotted: bool) -> void:
	var car: RigidBody3D = police.job.car
	warning = ""
	for unit in police.patrols:
		unit.tactic = ""
	cooldown = maxf(0,cooldown-dt)
	if strip:
		_watch(police,dt)
	if not spotted or police.roadblock or police.patrols.size()<2 or not straight(car) or strip:
		attacker = null
		blocker = null
		ram_time = 0
		return
	if police.pressure>=next_strip and police.patrols.size()==3 and car.forward_speed()>39:
		if _deploy(police):
			next_strip = police.pressure+19
			attacker = null
			ram_time = 0
			return
		next_strip = police.pressure+1
	_coordinate(police,car,dt)

func _coordinate(police, car: RigidBody3D, dt: float) -> void:
	var direction := signf(car.basis.z.z)
	var pace := -car.linear_velocity.z*direction
	var middle := _middle(car)
	var rear
	var closest := 95.0
	var screening := false
	for unit in police.patrols:
		var body: RigidBody3D = unit.body
		var gap := (body.position.z-car.position.z)*direction
		if body.basis.z.z*direction<0.92 or absf(body.position.x-middle)>6:
			continue
		if gap<0 and gap> -145:
			# The lead car matches the driver's lane, then squeezes the gap.
			unit.tactic = "screen"
			if gap< -36 or blocker!=unit:
				blocker = unit
				var predicted := car.position.x+car.linear_velocity.x*0.35
				committed_x = middle+(2.5 if predicted>=middle else -2.5)
			unit.target_x = committed_x
			unit.target_speed = pace-clampf((-gap-8)*0.38,1.5,10)
			screening = true
		elif unit==blocker and gap>=0 and _merging_conflict(police,body):
			unit.tactic = "screen"
			unit.target_x = committed_x
			unit.target_speed = pace-12
		elif gap>=0 and gap<closest and body.linear_velocity.z*direction< -pace+12:
			closest = gap
			rear = unit
	if screening:
		warning = "Box-in   /   Slip past the lead car"
	if not rear or rear!=attacker:
		ram_time = 0
		attacker = null
	if not rear:
		return
	if cooldown<=0 and closest<18 and not attacker:
		attacker = rear
		ram_time = 5.0
		cooldown = 11
		# Attack from the inside, pushing towards the nearer lane edge.
		side = -1 if car.position.x>middle else 1
	rear.tactic = "contain"
	rear.target_x = car.position.x
	rear.target_speed = pace+clampf((closest-10)*0.52,-5,9)
	if attacker:
		ram_time -= dt
		var strike := ram_time<3.8
		rear.tactic = "ram" if strike else "flank"
		rear.target_x = clampf(car.position.x+side*(0.85 if strike else 2.4),middle-4.5,middle+4.5)
		rear.target_speed = pace+(8 if strike else 2)
		warning = "Ram from %s   /   Dodge!" % ("left" if side*direction<0 else "right")
		if strike and car in rear.body.get_colliding_bodies():
			# One lateral shove on confirmed contact, with recoil on the patrol.
			var shove := Vector3.LEFT*side*car.mass*3.8
			car.apply_impulse(shove,car.basis.z*0.65)
			rear.body.apply_central_impulse(-shove)
		if ram_time<=0 or rear.body.get_contact_count()>0:
			attacker = null
			ram_time = 0

func _merging_conflict(police, body: RigidBody3D) -> bool:
	for other in police.patrols:
		if other.body!=body and absf(body.position.z-other.body.position.z)<32:
			return true
	return false

func _deploy(police) -> bool:
	var car: RigidBody3D = police.job.car
	var middle := _middle(car)
	strip_direction = signf(car.basis.z.z)
	var x := middle+(2.5 if car.position.x>middle else -2.5)
	var at := Vector3(x,0.06,car.position.z-strip_direction*car.forward_speed()*5)
	if -at.z<500 or -at.z>Road.BEND-200 or not police.life.motorway.open_passage(at,5):
		return false
	strip = Node3D.new()
	police.job.district.add_child(strip)
	strip.position = at
	strip_life = 9
	var shell = car.get_node("Bodywork")
	var bar := BoxMesh.new()
	bar.size = Vector3(3,0.08,0.42)
	shell.part(strip,bar,Vector3.ZERO,Color("ff6029"))
	var spike := CylinderMesh.new()
	spike.top_radius = 0
	spike.bottom_radius = 0.085
	spike.height = 0.23
	spike.radial_segments = 5
	for i in 15:
		shell.part(strip,spike,Vector3((i-7)*0.2,0.15,0),Color("fff3bd"))
	var signpost := Label3D.new()
	signpost.text = "▼"
	signpost.font_size = 52
	signpost.modulate = Color("ff7438")
	signpost.position.y = 1.15
	signpost.layers = 2
	signpost.no_depth_test = true
	signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	signpost.fixed_size = true
	signpost.pixel_size = 0.0008
	strip.add_child(signpost)
	for wheel in car.rays:
		previous.append(wheel.global_position)
	return true

func _watch(police, dt: float) -> void:
	var car: RigidBody3D = police.job.car
	var gap := (car.position.z-strip.position.z)*strip_direction
	strip_life -= dt
	var center := Road.WEST if strip.position.x<Road.CENTER else Road.EAST
	var dodge := "LEFT" if (strip.position.x-center)*strip_direction> -5 else "RIGHT"
	warning = "Spikes   %d m   /   Move %s" % [maxi(0,roundi(gap)),dodge]
	# Sweep each tyre across the strip so it cannot skip between physics ticks.
	for i in previous.size():
		var wheel: RayCast3D = car.rays[i]
		var a := previous[i]
		var b := wheel.global_position
		previous[i] = b
		if a.z==b.z or absf(a.z-b.z)>4 or not wheel.is_colliding():
			continue
		var t := (strip.position.z-a.z)/(b.z-a.z)
		if t>=0 and t<=1 and absf(lerpf(a.x,b.x,t)-strip.position.x)<=1.5:
			car.configure(car.damage+15,car.upgrades)
			car.puncture = 6
			police._clear_chain()
			police._callout("Tyres hit   /   G then 3 to repair")
			_remove_strip()
			return
	if gap< -3 or strip_life<=0:
		_remove_strip()

func _remove_strip() -> void:
	if is_instance_valid(strip):
		strip.queue_free()
	strip = null
	previous.clear()
	warning = ""
