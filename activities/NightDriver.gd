extends RefCounted

const MODEL = preload("res://vehicles/Hatchback.tscn")
const CREWS := ["REDLINE","PHANTOM","KINGSWAY"]
const COLORS := ["f42a42","a272ff","ffbb31"]
var body: RigidBody3D
var crew: int
var path: Curve2D
var offset := 0.0
var finished := false
var time := 0.0
var side: float
var seen := Vector3.ZERO
var unseen := 0.0
var jam := 0.0
var reverse := 0.0
var pass_timer := 0.0
var tag := Label3D.new()
var pursuit_speed := 15.5
var motorway := false
var city_limit := 0.0
var city_braking := 0.0
var city_grip := 0.0
var traffic
var siren: AudioStreamPlayer3D
var lenses: Array[StandardMaterial3D] = []
var flash_side := 0
var direct_sight := false
var sight_velocity := Vector3.ZERO
var search_role := -1
var tactic := ""
var target_x := 0.0
var target_speed := 0.0
var pursuit_target: RigidBody3D

func highway_mode(active: bool) -> void:
	if active==motorway:
		return
	motorway = active
	if active:
		city_limit = body.spec.speed_limit
		city_braking = body.spec.braking
		city_grip = body.spec.grip
		body.spec.braking = 11
		body.spec.grip = 1.14
		body.gearbox = preload("res://vehicles/SupraDrive.gd").new()
		body.linear_damp = 0
		body.spec.speed_limit = 76 if pursuit_speed>40 else 71
	else:
		body.gearbox = null
		body.linear_damp = 0.04
		body.spec.speed_limit = city_limit
		body.spec.braking = city_braking
		body.spec.grip = city_grip

func _init(district: Node, route: Curve2D, id: int, lane: float, patrol := false, coupe := false) -> void:
	path = route
	crew = id
	side = lane
	body = preload("res://vehicles/Supra.tscn").instantiate() if coupe else MODEL.instantiate()
	if patrol:
		traffic = district.get_node("StreetLife").motorway
	body.ai_controlled = true
	body.race_rival = not patrol
	body.get_node("Bodywork").paint = Color("edf4ff" if patrol else COLORS[id])
	district.add_child(body)
	body.configure(0,[1,4,2][id])
	body.spec.speed_limit = [17.0,16.5,19.5][id]
	tag.text = "POLICE" if patrol else CREWS[id]
	tag.modulate = Color.WHITE if patrol else Color(COLORS[id])
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.layers = 2
	tag.position.y = 2.3
	tag.font_size = 40
	tag.visibility_range_end = 58
	body.add_child(tag)

func place(at: Vector3, yaw: float) -> void:
	body.global_transform = Transform3D(Basis(Vector3.UP,yaw),at)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.prior = Vector3.ZERO
	body.park()
	body.sleeping = false

func point() -> Vector2:
	return Vector2(body.position.x,-body.position.z)

func look(target: Vector3, host: Node3D) -> bool:
	var eye := body.position+Vector3.UP*0.52
	var delta := target-eye
	if delta.length()>(250 if motorway else 76) or (delta.length()>10 and -body.basis.z.dot(delta.normalized())<0.12):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye,target,5)
	query.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider!=host:
		return false
	seen = target
	if host is RigidBody3D:
		sight_velocity = host.linear_velocity
	else:
		sight_velocity = Vector3.ZERO
	return true

func signals(dt: float, clock: float, index: int, host: Node3D, steady: bool) -> void:
	var phase := fmod(clock+index*0.13,0.64)
	var pulse := fmod(phase,0.32)
	flash_side = 0 if steady or pulse>0.21 or (pulse>0.08 and pulse<0.13) else (-1 if phase<0.32 else 1)
	for i in lenses.size():
		lenses[i].emission_energy_multiplier = 1.0 if steady else (3.2 if flash_side==2*i-1 else 0.18)
	if siren:
		var to_listener := body.global_position.direction_to(host.global_position)
		var closing := to_listener.dot(body.linear_velocity-host.velocity) if host is CharacterBody3D else to_listener.dot(body.linear_velocity-host.linear_velocity)
		var pitch := (1.0+0.035*index)*343.0/(343.0-clampf(closing,-75,75))
		siren.pitch_scale = lerpf(siren.pitch_scale,pitch,1-exp(-dt*9))
		siren.attenuation_filter_cutoff_hz = 19000 if direct_sight else 2400

func _blocked(shift: float, length: float) -> bool:
	var eye := body.position+body.basis.x*shift
	var ray := PhysicsRayQueryParameters3D.create(eye,eye-body.basis.z*length,5)
	ray.exclude = [body.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func tick(dt: float, chase: bool, visible: bool, elapsed: float) -> void:
	var p := point()
	var end := path.get_baked_length()
	var near := path.get_closest_offset(p)
	if near<offset+24 or chase:
		offset = maxf(offset,near)
	if not chase and offset>=end-0.01 and not finished:
		finished = true
		time = elapsed
	# Drivers continue through the timing line to leave the bridge clear.
	var ahead := minf(near+8.5,end)
	var tangent := path.sample_baked(ahead)-path.sample_baked(maxf(0,ahead-1))
	var normal := Vector2(-tangent.y,tangent.x).normalized()
	var speed := body.linear_velocity.length()
	var goal := path.sample_baked(ahead)
	var limit: float = [13.4,13.0,15.2][crew]
	if chase:
		var last := Vector2(seen.x,-seen.z)
		unseen = 0 if visible else unseen+dt
		if not visible and motorway and unseen<1.6:
			# Continue along the last observed heading through short occlusions.
			last += Vector2(sight_velocity.x,-sight_velocity.z)*minf(1.6,unseen+0.55)
		if search_role>=0 and not visible and unseen>=1.6:
			# Fan out along the last reported route, without querying the hidden car.
			var middle := path.get_closest_offset(last)
			var reach := minf(1.0,(unseen-1.6)/2.0)
			var sweep: float = [0.0,1.0,-1.0][search_role]*(55 if motorway else 19)
			last = path.sample_baked(clampf(middle+sweep*reach,0,end))
		elif unseen>=8:
			# Sweep the road on either side of the last observation.
			var middle := path.get_closest_offset(last)
			var direction := 1 if crew%2 else -1
			last = path.sample_baked(clampf(middle+direction*12*cos((unseen-8)*0.45),0,end))
		if visible or p.distance_to(last)<25 or near>end-2 or near>=path.get_closest_offset(last):
			goal = last
		limit = pursuit_speed if visible else (24.0 if motorway and search_role>=0 and unseen<2.5 else 10.0)
		if tactic!="":
			# Aim along the straight even when screening a car behind us.
			goal = Vector2(target_x,p.y+signf(body.basis.z.z)*maxf(10,speed*0.46))
			limit = minf(body.spec.speed_limit,target_speed)
		elif visible:
			var gap := p.distance_to(last)
			limit = minf(limit,maxf(0,gap-5.8)*1.15)
			if motorway:
				var lead := pursuit_target if pursuit_target else body.get_node("../../Hatchback") as RigidBody3D
				var pace := maxf(0,lead.linear_velocity.dot(-body.basis.z))
				var clearance := gap-7-0.32*pace
				limit = minf(body.spec.speed_limit,sqrt(maxf(0,pace*pace+15*clearance)))
				if p.y>4150 and body.basis.z.z>0:
					limit = minf(limit,sqrt(625+15*maxf(0,4500-p.y)))
			if gap<6.1:
				body.park()
				return
		if tactic=="" and not visible and p.distance_to(last)<5:
			body.park()
			return
	elif finished:
		goal += Vector2(35,0)
		if p.x>252:
			body.park()
			return
	else:
		pass_timer = maxf(0,pass_timer-dt)
		if _blocked(0,6+speed*0.55) and pass_timer<=0:
			if not _blocked(side*1.7,15):
				pass_timer = 2.7
			else:
				limit = 4
		var lane := side*(-1 if pass_timer>0 else 1)
		if crew==0 and pass_timer<=0:
			var player_car := body.get_node("../../Hatchback") as Node3D
			var tail := body.to_local(player_car.global_position)
			if tail.z>5 and tail.z<12 and absf(tail.x)<6:
				lane = clampf(side-tail.x*0.45,-3,3)
		goal += normal*lane
		var bend := path.sample_baked(minf(end,ahead+13))-path.sample_baked(ahead)
		if bend.length()>1 and absf(tangent.angle_to(bend))>0.17:
			limit = [8.5,10.2,8.0][crew]
	# On the straights, aim through the gap between slower cars. Match
	# their speed if a collision has left the passing gap obstructed.
	if motorway and (visible or tactic!="") and speed>12 and p.y<4400 and absf(body.basis.z.z)>0.94:
		var direction := signf(body.basis.z.z)
		var middle := (60.0 if p.x<195 else 330.0)-5.0*direction
		var bypass := false
		for hazard in traffic.hazards:
			if hazard is RigidBody3D and absf(hazard.basis.z.z)<0.5 and absf(hazard.position.x-middle)<6 and absf(hazard.position.z+p.y)<150:
				bypass = true
				var to_block: float = (-hazard.position.z-p.y)*direction
				if to_block> -5:
					var open_side := signf(middle-hazard.position.x)
					var offset_x := open_side*1.15*(1-smoothstep(45,105,to_block))
					goal = Vector2(middle+offset_x,p.y+direction*speed*0.6)
				break
		for v in traffic.fleet:
			if bypass:
				break
			var other: RigidBody3D = v.body
			var separation := (-other.position.z-p.y)*direction
			if separation< -6 or separation>speed*2.0 or absf(other.position.x-middle)>4:
				continue
			if absf(other.position.x-middle)<2.2:
				var pace := maxf(0,-other.linear_velocity.z*direction)
				limit = minf(limit,sqrt(maxf(0,pace*pace+15*(separation-8))))
			elif tactic=="screen" and absf(goal.x-other.position.x)<1.9:
				var pace := maxf(0,-other.linear_velocity.z*direction)
				limit = minf(limit,sqrt(maxf(0,pace*pace+15*(separation-8))))
			elif absf(goal.x-other.position.x)<1.9 and (tactic!="" or absf(p.x-other.position.x)<1.75):
				goal = Vector2(middle,p.y+direction*speed*0.75)
	var heading := Vector2(-body.basis.z.x,body.basis.z.z)
	var error := heading.angle_to(goal-p)
	if absf(error)>0.33:
		limit = minf(limit,7.8)
	jam = jam+dt if speed<0.7 else 0.0
	if jam>1.3:
		reverse = 2.4
		pass_timer = 5.8
		jam = 0
	if reverse>0:
		reverse -= dt
		body.drive(clampf(error*2,-1,1),-1,false)
	else:
		var push: bool = tactic!="" and limit>speed+1 and speed<body.spec.speed_limit-0.5
		var steer := -error*2.55
		if motorway and speed>25 and p.y<4400 and absf(body.basis.z.z)>0.94 and (visible or tactic!=""):
			var correction := clampf(goal.x-p.x,-1.6,1.6)*0.036-body.linear_velocity.x*0.027
			steer = correction*signf(body.basis.z.z)+body.angular_velocity.y*0.19
		body.drive(clampf(steer,-1,1),clampf((limit-speed)*0.67,-1,1),false,push)
