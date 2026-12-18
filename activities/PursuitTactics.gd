extends RefCounted

const Road = preload("res://world/Highway.gd")
var warning := ""
var strip: Node3D
var strip_direction := 0.0
var strip_life := 0.0
var previous := PackedVector3Array()
var struck := 0
var closing := 0.0
var strike_x := 0.0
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
	if cooldown<=0 and closest<18 and not attacker and rear.direct_sight:
		attacker = rear
		ram_time = 5.0
		cooldown = 11
		# Attack from the inside, pushing towards the nearer lane edge.
		side = -1 if car.position.x>middle else 1
	rear.tactic = "contain"
	rear.target_x = car.position.x
	rear.target_speed = pace+clampf((closest-10)*0.52,-5,9)
	if attacker:
		# Radio reports can guide a chase, but a ram needs a clear approach.
		if not rear.direct_sight or not _clear_flank(police.life.motorway,car,rear.body,side):
			attacker = null
			ram_time = 0
			return
		ram_time -= dt
		var strike := ram_time<3.8
		rear.tactic = "ram" if strike else "flank"
		# Commit to a line for the final run. A late dodge can make us miss.
		if not strike or closest>9:
			strike_x = car.position.x+clampf(car.linear_velocity.x*0.25,-1,1)+side*0.85
		rear.target_x = clampf(strike_x if strike else car.position.x+side*2.4,middle-4.5,middle+4.5)
		rear.target_speed = pace+(8 if strike else 2)
		warning = "Ram from %s   /   Dodge!" % ("left" if side*direction<0 else "right")
		if strike and car in rear.body.get_colliding_bodies():
			var offset := car.to_local(rear.body.global_position)
			var shove := ram_impulse(car,offset,closing)
			car.apply_impulse(shove,car.basis.z*1.25)
			rear.body.apply_central_impulse(-shove)
		closing = (rear.body.linear_velocity-car.linear_velocity).dot(-car.basis.z)
		if ram_time<=0 or rear.body.get_contact_count()>0:
			attacker = null
			ram_time = 0

func _clear_flank(traffic, car: RigidBody3D, rear: RigidBody3D, flank: float) -> bool:
	var lane_x := car.position.x+flank*1.75
	var direction := signf(car.basis.z.z)
	for vehicle in traffic.fleet:
		var other: RigidBody3D = vehicle.body
		if absf(other.position.x-lane_x)>1.9:
			continue
		var ahead := (rear.position.z-other.position.z)*direction
		var closing_speed := (other.linear_velocity.z-rear.linear_velocity.z)*direction
		if ahead> -5 and ahead<7+maxf(0,closing_speed)*0.85:
			return false
	return true

func ram_impulse(car: RigidBody3D, offset: Vector3, approach: float) -> Vector3:
	# The solver handles the bumper impact. Only an offset rear hit adds a turn.
	if offset.z<1.5 or approach<=0:
		return Vector3.ZERO
	var leverage := smoothstep(0.12,1.15,absf(offset.x))
	return -car.basis.x*signf(offset.x)*car.mass*leverage*minf(3.6,approach*0.66)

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
	var clearance := absf(car.position.x-strip.position.x)
	var action := "Hold lane" if clearance>2.8 else "Move "+dodge
	warning = "Spikes   %d m   /   %s" % [maxi(0,roundi(gap)),action]
	var hits := 0
	# Sweep each tyre across the strip so it cannot skip between physics ticks.
	for i in previous.size():
		var wheel: RayCast3D = car.rays[i]
		var a := previous[i]
		var b := wheel.global_position
		previous[i] = b
		if struck & (1<<i) or a.z==b.z or absf(a.z-b.z)>4 or not wheel.is_colliding():
			continue
		var t := (strip.position.z-a.z)/(b.z-a.z)
		if t>=0 and t<=1 and absf(lerpf(a.x,b.x,t)-strip.position.x)<=1.5:
			hits |= 1<<i
	if hits:
		struck |= hits
		var wear := 0
		for i in previous.size():
			if hits & (1<<i):
				wear += 4
		# Preserve the full-strip damage cap even if the rear axle hits later.
		car.configure(car.damage+wear-int(struck==15),car.upgrades)
		car.hit_tyres(hits)
		police._clear_chain()
		police._callout("Tyres hit   /   G then 3 to repair")
	if struck==15 or gap< -3 or strip_life<=0:
		_remove_strip()

func _remove_strip() -> void:
	if is_instance_valid(strip):
		strip.queue_free()
	strip = null
	struck = 0
	previous.clear()
	warning = ""
