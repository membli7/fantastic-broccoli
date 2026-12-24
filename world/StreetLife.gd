extends Node3D

# Coordinates use the district's east / north convention.
const CROSSINGS := [Vector2(60,106), Vector2(60,275), Vector2(330,249)]
const PAINT := ["167d80","db5037","e6a827","504b88"]
var buses: Array[Dictionary] = []
var motorway := preload("res://world/HighwayTraffic.gd").new()
var lanes: Array[Curve2D] = []
var walkers: Array[Dictionary] = []
var materials := {}
var rounded_person := preload("res://core/Coachwork.gd").rounded(Vector3.ONE,0.34)
var van_meshes := {}
var crowd_mesh := MultiMesh.new()
const SupraSound = preload("res://vehicles/SupraSound.gd")
var engine: SupraSound
var impact: AudioStreamPlayer3D
var previous_velocity := Vector3.ZERO
var squeal: AudioStreamPlayer3D
var car: RigidBody3D
var player: CharacterBody3D
var crossing_count := 0
var yields := 0
var closed := false

func race_closure(value: bool) -> void:
	closed = value
	if not closed:
		return
	# Stage traffic on the southern service road while the grid forms.
	for i in buses.size():
		var bus: Dictionary = buses[i]
		var lane: Curve2D = bus.lane
		bus.at = lane.get_closest_offset(Vector2(125+(i%4)*48,70))
		_pose(bus)
		bus.body.linear_velocity = Vector3.ZERO
		bus.body.angular_velocity = Vector3.ZERO

func _ready() -> void:
	car = get_node("../../Hatchback")
	player = get_node("../../Player")
	motorway.setup(self,get_parent().highway)
	var route: PackedVector2Array = get_parent().route
	for direction in [1,-1]:
		var lane := Curve2D.new()
		lanes.append(lane)
		for i in route.size()+1:
			var j: int = i*direction
			var a := route[posmod(j-direction,route.size())]
			var b := route[posmod(j+direction,route.size())]
			var tangent := (b-a).normalized()
			lane.add_point(route[posmod(j,route.size())]+Vector2(-tangent.y,tangent.x)*3)
		for i in 4:
			var offset := lane.get_baked_length()*i/4.0 + (42 if direction == 1 else 71)
			var bus := {"body":_traffic_vehicle(i),"lane":lane,"at":offset,"limit":8.6+i*0.35}
			buses.append(bus)
			_pose(bus)
	for i in 2:
		var parked := _van(i+2)
		parked.position = Vector3(46,0,-271-22*i)
		parked.rotation.y = PI*i
		get_parent().block(46,271+22*i,1.2,2.1,2.4,5.3,Color.TRANSPARENT,true)
	for c in CROSSINGS:
		for side in [-1,1]:
			var p: Vector2 = c+Vector2(side*8,0)
			var q: Vector2 = c-Vector2(side*8,0)
			_walker([p+Vector2(0,side*12),p,q,q-Vector2(0,side*12),q,p])
	for x in [52,68,322,338]:
		_walker([Vector2(x,139),Vector2(x,218)])
	_batch_walkers()
	if DisplayServer.get_name() != "headless":
		_soundscape()

func _part(parent: Node3D, pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		materials[tint] = mat
	var mesh := MeshInstance3D.new()
	mesh.mesh = rounded_person
	mesh.material_override = materials[tint]
	mesh.position = pos
	mesh.scale = size
	mesh.visibility_range_end = 180
	parent.add_child(mesh)
	return mesh

func _bodywork(i: int) -> MultiMesh:
	if van_meshes.has(i):
		return van_meshes[i]
	var van := Node3D.new()
	_part(van,Vector3(0,1,0),Vector3(2.1,1.35,5.3),PAINT[i])
	_part(van,Vector3(0,1.88,0),Vector3(2.04,0.93,5.12),"183349")
	_part(van,Vector3(0,2.37,0.10),Vector3(2.12,0.16,5.11),"fff3d0")
	_part(van,Vector3(0,1.31,0),Vector3(2.13,0.18,5.33),"ffc326")
	for z in [-1,1]:
		_part(van,Vector3(0,0.434,z*2.676),Vector3(2.07,0.18,0.12),"20232b")
		_part(van,Vector3(0,0.676,z*2.672),Vector3(0.52,0.14,0.044),"eabe39" if z>0 else "f3f0de")
	for s in [-1,1]:
		_part(van,Vector3(s*1.122,1.69,-2.09),Vector3(0.18,0.31,0.16),"17212a")
		_part(van,Vector3(s*0.879,2.537,0),Vector3(0.077,0.086,4.48),"242932")
		_part(van,Vector3(s*1.057,0.75,0),Vector3(0.053,0.087,4.99),"e5ddbd")
		_part(van,Vector3(s*1.016,1.97,0.081),Vector3(0.036,0.04,4.77),"131d2c")
		for j in 5:
			_part(van,Vector3(s*1.008,1.88,j-2),Vector3(0.05,0.91,0.08),"fff3d0").rotation.z = s*0.038
		for z in [-1,1]:
			_part(van,Vector3(0.74*s,0.82,z*2.66),Vector3(0.39,0.24,0.08),"ff5233" if z>0 else "fff4bd")
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://vehicles/Transit.gdshader")
	var boxes := preload("res://core/Coachwork.gd").rounded(Vector3.ONE,0.055)
	boxes.surface_set_material(0,paint)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = boxes
	batch.instance_count = van.get_child_count()
	for j in batch.instance_count:
		var piece := van.get_child(j) as MeshInstance3D
		batch.set_instance_transform(j,piece.transform)
		batch.set_instance_color(j,piece.material_override.albedo_color)
	van.free()
	van_meshes[i] = batch
	return batch

func _van(i: int) -> Node3D:
	var van := MultiMeshInstance3D.new()
	van.multimesh = _bodywork(i)
	add_child(van)
	var wheels := Node3D.new()
	van.add_child(wheels)
	for s in [-1,1]:
		for z in [-1.75,1.75]:
			for tire in [true,false]:
				var rim := CylinderMesh.new()
				rim.height = 0.29 if tire else 0.30
				rim.top_radius = 0.38 if tire else 0.235
				rim.bottom_radius = rim.top_radius
				rim.radial_segments = 16
				var disc := _part(wheels,Vector3(s*0.96,0.38,z),Vector3.ONE,"111518" if tire else "98a4ad")
				disc.mesh = rim
				disc.rotation.z = PI/2
			for j in 6:
				var a := j*TAU/6
				var hole := _part(wheels,Vector3(s*1.116,0.38+0.154*cos(a),z+0.154*sin(a)),Vector3(0.018,0.062,0.072),"171b22")
				hole.rotation.x = a
	preload("res://core/RigidVisual.gd").combine(wheels,86)
	var shade := MeshInstance3D.new()
	var patch := PlaneMesh.new()
	patch.size = Vector2(3.4,7.78)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://vehicles/GroundShade.gdshader")
	patch.material = finish
	shade.mesh = patch
	shade.position.y = 0.057
	shade.visibility_range_end = 62
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	van.add_child(shade)
	var board := Label3D.new()
	board.text = ["11  SOKO","24  DARAJA","08  JUA","37  UWANJA"][i]
	board.font_size = 48
	board.pixel_size = 0.004
	board.position = Vector3(0,2.13,-2.43)
	board.rotation = Vector3(0,PI,0)
	board.rotate_object_local(Vector3.RIGHT,0.217)
	board.visibility_range_end = 60
	van.add_child(board)
	return van

func _traffic_vehicle(i: int, van := true) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = 2350.0
	body.collision_layer = 4
	body.collision_mask = 7
	body.continuous_cd = true
	body.can_sleep = false
	# The traffic lanes are flat. Allow planar impact momentum and yaw.
	body.axis_lock_linear_y = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.13,2.22,5.34)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 1.34
	body.add_child(collider)
	add_child(body)
	if van:
		_van(i).reparent(body,false)
	var lamps := Node3D.new()
	lamps.name = "BrakeLights"
	body.add_child(lamps)
	for side in [-1,1]:
		_part(lamps,Vector3(side*0.74,0.82,2.71),Vector3(0.4,0.25,0.03),"ff1505")
	materials["ff1505"].emission_enabled = true
	materials["ff1505"].emission = Color("ff1505")
	materials["ff1505"].emission_energy_multiplier = 2.0
	lamps.hide()
	return body

func _steer(bus: Dictionary, target: float, dt: float) -> void:
	var body: RigidBody3D = bus.body
	var lane: Curve2D = bus.lane
	var forward := -body.global_basis.z
	var speed := body.linear_velocity.dot(forward)
	var right := body.global_basis.x
	var aim := lane.sample_baked(fposmod(bus.at+5.5,lane.get_baked_length()))
	var heading := Vector3(aim.x,body.position.y,-aim.y)-body.position
	var error := forward.signed_angle_to(heading,Vector3.UP)
	var turn := clampf(error*2.4,-0.75,0.75)
	body.angular_velocity.y = move_toward(body.angular_velocity.y,turn,dt*2.8)
	var drive := clampf((target-speed)*3.0,-7.5,2.1)
	body.get_node("BrakeLights").visible = drive < -0.8 or target < 0.2
	var grip := clampf(-body.linear_velocity.dot(right)*7.0,-6.0,6.0)
	body.apply_central_force((forward*drive+right*grip).limit_length(8.0)*body.mass)

func _safe_speed(distance: float, lead_speed: float) -> float:
	# Reserve a reaction gap and brake at 4 m/s² behind a slower vehicle.
	if distance <= 0:
		return 0
	return minf(distance*1.2+lead_speed,sqrt(lead_speed*lead_speed+8.0*distance))

func _walker(points: Array) -> void:
	var body := Node3D.new()
	add_child(body)
	var i := walkers.size()
	var limbs := build_person(body,i)
	var start: Vector2 = points[0].lerp(points[1],0.08*i)
	body.position = Vector3(start.x,0.055,-start.y)
	walkers.append({"body":body,"path":points,"next":1,"limbs":limbs,"stride":0.0,"pace":1.22+i*0.033})

func build_person(body: Node3D, i: int) -> Array:
	_part(body,Vector3(0,1.13,0),Vector3(0.49,0.67,0.32),PAINT[i%4])
	_part(body,Vector3(0,1.64,0),Vector3(0.27,0.34,0.28),"884933" if i%2 else "573022")
	_part(body,Vector3(0,1.82,0),Vector3(0.29,0.14,0.31),"261827")
	var limbs := []
	for s in [-1,1]:
		limbs.append(_part(body,Vector3(0.13*s,0.43,0),Vector3(0.19,0.86,0.25),"193149"))
		limbs.append(_part(body,Vector3(0.31*s,1.1,0),Vector3(0.13,0.63,0.17),PAINT[i%4]))
	return limbs

func _batch_walkers() -> void:
	# Keep the animated joint transforms, but submit all ten walkers together.
	var batch := MultiMeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	rounded_person.surface_set_material(0,paint)
	crowd_mesh.mesh = rounded_person
	crowd_mesh.transform_format = MultiMesh.TRANSFORM_3D
	crowd_mesh.use_colors = true
	var count := 0
	for w in walkers:
		w.first = count
		w.parts = w.body.get_children()
		count += w.parts.size()
	crowd_mesh.instance_count = count
	for w in walkers:
		for i in w.parts.size():
			var part := w.parts[i] as MeshInstance3D
			crowd_mesh.set_instance_color(w.first+i,part.material_override.albedo_color)
			part.mesh = null
		_update_pose(w)
	batch.multimesh = crowd_mesh
	add_child(batch)

func _update_pose(w: Dictionary) -> void:
	for i in w.parts.size():
		crowd_mesh.set_instance_transform(w.first+i,w.body.transform*w.parts[i].transform)

func _point(body: Node3D) -> Vector2:
	return Vector2(body.position.x,-body.position.z)

func crossing_occupied(crossing: Vector2) -> bool:
	for walker in walkers:
		if _point(walker.body).distance_to(crossing)<7.98:
			return true
	return false

func _pose(bus: Dictionary) -> void:
	var lane: Curve2D = bus.lane
	var p := lane.sample_baked(bus.at)
	var ahead := lane.sample_baked(fposmod(bus.at+0.5,lane.get_baked_length()))-p
	bus.body.position = Vector3(p.x,0.02,-p.y)
	bus.body.rotation.y = atan2(-ahead.x,ahead.y)

# A saved position can coincide with a default traffic spawn. Move only
# the traffic at load time, before the first visible physics step.
func clear_restored_positions() -> void:
	for bus in buses:
		var lane: Curve2D = bus.lane
		for attempt in 10:
			var clear: bool = bus.body.position.distance_to(car.position)>7 and bus.body.position.distance_to(player.position)>5
			for racer in get_parent().get_children():
				if racer is RigidBody3D and bus.body.position.distance_to(racer.position)<7:
					clear = false
			if clear:
				break
			bus.at = fposmod(bus.at+12.0,lane.get_baked_length())
			_pose(bus)

func _physics_process(dt: float) -> void:
	motorway.tick(dt)
	var auto := _point(car)
	var foot := _point(player)
	for w in walkers:
		var p := _point(w.body)
		var goal: Vector2 = w.path[w.next]
		var crossing := absf(goal.x-p.x)>0.01
		var step := p.direction_to(goal)
		if p.distance_to(foot)<1.3 and step.dot(foot-p)>0:
			continue
		if p.distance_to(auto+Vector2(car.linear_velocity.x,-car.linear_velocity.z)*0.4)<3 and step.dot(auto-p)>0:
			continue
		if crossing and absf(goal.x-p.x)>15.9:
			var wait := false
			for bus in buses:
				if p.distance_to(_point(bus.body)) < 10:
					wait = true
			if wait or auto.distance_to(p)<10:
				continue
			crossing_count += 1
		p = p.move_toward(goal,w.pace*dt)
		w.body.position = Vector3(p.x,0.055,-p.y)
		w.body.rotation.y = atan2(-step.x,step.y)
		w.stride += dt*8
		for j in 4:
			w.limbs[j].rotation.x = sin(w.stride)*0.44*(1 if j in [0,3] else -1)
		if p == goal:
			w.next = (w.next+1)%w.path.size()
	for bus in buses:
		bus.at = bus.lane.get_closest_offset(_point(bus.body))
	for bus in buses:
		var lane: Curve2D = bus.lane
		var target: float = bus.limit
		var p := _point(bus.body)
		if closed and p.y>110:
			target = 0
		var dir := p.direction_to(lane.sample_baked(fposmod(bus.at+1,lane.get_baked_length())))
		for other in buses:
			if other.lane == lane and other.body != bus.body:
				var gap := fposmod(other.at-bus.at,lane.get_baked_length())
				var lead := maxf(0,other.body.linear_velocity.dot(-other.body.global_basis.z))
				target = minf(target,_safe_speed(gap-7.5-0.75*lead,lead))
		for obstacle in [auto,foot]:
			var delta: Vector2 = obstacle-p
			if absf(dir.cross(delta)) < 2.7 and dir.dot(delta)>0:
				var lead := maxf(0,dir.dot(Vector2(car.linear_velocity.x,-car.linear_velocity.z))) if obstacle == auto else 0.0
				target = minf(target,_safe_speed(dir.dot(delta)-6.5-0.8*lead,lead))
		for c in CROSSINGS:
			var distance := dir.dot(c-p)
			if distance > 0 and distance < 22 and absf(dir.cross(c-p)) < 5:
				for w in walkers:
					if _point(w.body).distance_to(c)<7.98:
						target = minf(target,maxf(0,distance-5))
						yields += 1
		_steer(bus,target,dt)
	if engine:
		var speed := car.linear_velocity.length()
		engine.gearbox = car.gearbox
		var motor_speed := absf(car.forward_speed()) if engine.gearbox.manual else speed
		engine.update(dt,motor_speed,car._pedal,car.boosting,car.drifting)
		squeal.volume_db = clampf(-38+absf(car.linear_velocity.dot(car.global_basis.x))*10,-60,-10) if speed>3 else -70
		var change := (car.linear_velocity-previous_velocity).length()
		if change>1.4 and car.get_contact_count()>0 and not impact.playing:
			impact.volume_db = clampf(linear_to_db(change/12.0),-22,-2)
			impact.pitch_scale = clampf(1.25-change*0.03,0.7,1.2)
			impact.play()
		previous_velocity = car.linear_velocity

func _process(_delta: float) -> void:
	# Only upload joint transforms once per displayed frame.
	for w in walkers:
		_update_pose(w)

# Original seamless mono PCM loops, generated once per process.
static var loops := {}
func _loop(kind: int) -> AudioStreamWAV:
	if loops.has(kind):
		return loops[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 528+kind
	var data := PackedByteArray()
	var frames := 4410 if kind == 3 else 44100
	data.resize(frames*2)
	var low := 0.0
	var slow := 0.0
	for i in frames:
		var t := TAU*i/11025.0
		low = lerpf(low,rng.randf_range(-1,1),0.24)
		slow = lerpf(slow,low,0.045)
		var sample := slow*2.2+low*0.18+0.08*sin(64*t)
		if kind == 1:
			sample = (low-slow+0.08*sin(375*t+5*sin(3*t)))*(0.95+0.45*sin(t*0.5))
		elif kind == 2:
			sample = 0.33*sin(55*t)+0.19*sin(110*t)+0.13*sin(165*t)+0.26*slow
		elif kind == 3:
			sample = (low*2.4+0.65*sin(78*t)+0.25*sin(213*t))*exp(-t*2.6)
		elif kind == 4:
			sample = rng.randf_range(-0.35,0.35)+low*0.3
		elif kind == 5:
			sample = 0.23*sin(917*t+4*sin(9*t))+0.28*low
		elif kind == 6:
			var phase := 760*t+300*sin(0.5*t)
			sample = 0.36*sin(phase)+0.10*sin(2*phase)+0.035*sin(3*phase)
		elif kind == 7:
			sample = 0.76*low+0.32*slow+0.16*sin(74*t)+0.08*sin(148*t)
		elif kind == 8:
			var blades := pow(0.5+0.5*cos(22*t+0.4*sin(2*t)),4)
			sample = (0.24*sin(66*t)+0.14*sin(110*t)+0.55*slow)*(0.22+blades)+0.04*sin(416*t)
		data.encode_s16(i*2,int(clampf(sample,-1,1)*30000*minf(1,minf(i,frames-1-i)/90.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 11025
	stream.data = data
	if kind != 3:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = frames
	loops[kind] = stream
	return stream

func _soundscape() -> void:
	car.max_contacts_reported = 8
	impact = AudioStreamPlayer3D.new()
	impact.bus = &"Vehicle"
	impact.stream = _loop(3)
	impact.unit_size = 7
	car.add_child(impact)
	squeal = AudioStreamPlayer3D.new()
	squeal.bus = &"Vehicle"
	squeal.stream = _loop(5)
	squeal.volume_db = -70
	car.add_child(squeal)
	squeal.play()
	var bed := AudioStreamPlayer.new()
	bed.bus = &"Traffic"
	bed.stream = _loop(0)
	bed.volume_db = -21
	add_child(bed)
	bed.play()
	engine = SupraSound.new()
	car.add_child(engine)
	for body in [self]+buses.map(func(b): return b.body):
		var sound := AudioStreamPlayer3D.new()
		var crowd: bool = body == self
		sound.bus = &"Traffic"
		sound.stream = _loop(1 if crowd else 2)
		sound.max_distance = 105 if crowd else 48
		sound.unit_size = 27 if crowd else 6
		sound.volume_db = -12 if crowd else -19
		if crowd:
			sound.position = Vector3(245,4,-205)
		body.add_child(sound)
		sound.play()
