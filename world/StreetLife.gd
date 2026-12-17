extends Node3D

# Coordinates use the district's east / north convention.
const CROSSINGS := [Vector2(60,106), Vector2(60,275), Vector2(330,249)]
const PAINT := ["167d80","db5037","e6a827","504b88"]
var buses: Array[Dictionary] = []
var walkers: Array[Dictionary] = []
var materials := {}
var cube := BoxMesh.new()
var van_meshes := {}
var crowd_mesh := MultiMesh.new()
var engine: AudioStreamPlayer3D
var car: RigidBody3D
var player: CharacterBody3D
var crossing_count := 0
var yields := 0

func _ready() -> void:
	car = get_node("../../Hatchback")
	player = get_node("../../Player")
	var route: PackedVector2Array = get_parent().route
	for direction in [1,-1]:
		var lane := Curve2D.new()
		for i in route.size()+1:
			var j: int = i*direction
			var a := route[posmod(j-direction,route.size())]
			var b := route[posmod(j+direction,route.size())]
			var tangent := (b-a).normalized()
			lane.add_point(route[posmod(j,route.size())]+Vector2(-tangent.y,tangent.x)*3)
		for i in 4:
			var offset := lane.get_baked_length()*i/4.0 + (42 if direction == 1 else 71)
			var bus := {"body":_van(i),"lane":lane,"at":offset,"speed":0.0,"limit":6.0+i*0.7}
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
	mesh.mesh = cube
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
	_part(van,Vector3(0,2.37,0),Vector3(2.12,0.16,5.31),"fff3d0")
	_part(van,Vector3(0,1.31,0),Vector3(2.13,0.18,5.33),"ffc326")
	for s in [-1,1]:
		for j in 5:
			_part(van,Vector3(s*1.03,1.88,j-2),Vector3(0.05,0.91,0.08),"fff3d0")
		for z in [-1,1]:
			_part(van,Vector3(0.96*s,0.38,z*1.75),Vector3(0.27,0.75,0.76),"152431")
			_part(van,Vector3(0.74*s,0.82,z*2.66),Vector3(0.39,0.24,0.08),"ff5233" if z>0 else "fff4bd")
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	var boxes := BoxMesh.new()
	boxes.material = paint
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
	var board := Label3D.new()
	board.text = ["11  SOKO","24  DARAJA","08  JUA","37  UWANJA"][i]
	board.font_size = 48
	board.pixel_size = 0.004
	board.position = Vector3(0,2.13,-2.58)
	board.rotation.y = PI
	board.visibility_range_end = 60
	van.add_child(board)
	return van

func _walker(points: Array) -> void:
	var body := Node3D.new()
	add_child(body)
	var i := walkers.size()
	_part(body,Vector3(0,1.13,0),Vector3(0.49,0.67,0.32),PAINT[i%4])
	_part(body,Vector3(0,1.64,0),Vector3.ONE*0.34,"884933" if i%2 else "573022")
	_part(body,Vector3(0,1.82,0),Vector3(0.36,0.12,0.37),"261827")
	var limbs := []
	for s in [-1,1]:
		limbs.append(_part(body,Vector3(0.13*s,0.43,0),Vector3(0.19,0.86,0.25),"193149"))
		limbs.append(_part(body,Vector3(0.31*s,1.1,0),Vector3(0.13,0.63,0.17),PAINT[i%4]))
	var start: Vector2 = points[0].lerp(points[1],0.08*i)
	body.position = Vector3(start.x,0.055,-start.y)
	walkers.append({"body":body,"path":points,"next":1,"limbs":limbs,"stride":0.0,"pace":1.22+i*0.033})

func _batch_walkers() -> void:
	# Keep the animated joint transforms, but submit all ten walkers together.
	var batch := MultiMeshInstance3D.new()
	var boxes := BoxMesh.new()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	boxes.material = paint
	crowd_mesh.mesh = boxes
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

func _pose(bus: Dictionary) -> void:
	var lane: Curve2D = bus.lane
	var p := lane.sample_baked(bus.at)
	var ahead := lane.sample_baked(fposmod(bus.at+0.5,lane.get_baked_length()))-p
	bus.body.position = Vector3(p.x,0.02,-p.y)
	bus.body.rotation.y = atan2(-ahead.x,ahead.y)

func _physics_process(dt: float) -> void:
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
		var lane: Curve2D = bus.lane
		var target: float = bus.limit
		var p := _point(bus.body)
		var dir := p.direction_to(lane.sample_baked(fposmod(bus.at+1,lane.get_baked_length())))
		for other in buses:
			if other.lane == lane and other.body != bus.body:
				var gap := fposmod(other.at-bus.at,lane.get_baked_length())
				target = minf(target,maxf(0,gap-8)*0.7)
		for obstacle in [auto,foot]:
			var delta: Vector2 = obstacle-p
			if absf(dir.cross(delta)) < 2.7 and dir.dot(delta)>0:
				target = minf(target,maxf(0,dir.dot(delta)-6))
		for c in CROSSINGS:
			var distance := dir.dot(c-p)
			if distance > 0 and distance < 22 and absf(dir.cross(c-p)) < 5:
				for w in walkers:
					if _point(w.body).distance_to(c)<7.98:
						target = minf(target,maxf(0,distance-5))
						yields += 1
		bus.speed = move_toward(bus.speed,target,dt*(6 if target<bus.speed else 2))
		bus.at = fposmod(bus.at+bus.speed*dt,lane.get_baked_length())
		_pose(bus)
	if engine:
		engine.position = car.position
		engine.pitch_scale = 0.85+minf(1.6,car.linear_velocity.length()*0.11)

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
	data.resize(44100*2)
	var low := 0.0
	var slow := 0.0
	for i in 44100:
		var t := TAU*i/11025.0
		low = lerpf(low,rng.randf_range(-1,1),0.24)
		slow = lerpf(slow,low,0.045)
		var sample := slow*2.2+low*0.18+0.08*sin(64*t)
		if kind == 1:
			sample = (low-slow+0.08*sin(375*t+5*sin(3*t)))*(0.95+0.45*sin(t*0.5))
		elif kind == 2:
			sample = 0.33*sin(55*t)+0.19*sin(110*t)+0.13*sin(165*t)+0.26*slow
		data.encode_s16(i*2,int(clampf(sample,-1,1)*30000*minf(1,minf(i,44099-i)/90.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 11025
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 44100
	loops[kind] = stream
	return stream

func _soundscape() -> void:
	var bed := AudioStreamPlayer.new()
	bed.stream = _loop(0)
	bed.volume_db = -21
	add_child(bed)
	bed.play()
	for body in [self,car]+buses.map(func(b): return b.body):
		var sound := AudioStreamPlayer3D.new()
		var crowd: bool = body == self
		sound.stream = _loop(1 if crowd else 2)
		sound.max_distance = 105 if crowd else 48
		sound.unit_size = 27 if crowd else 6
		sound.volume_db = -12 if crowd else -19
		if crowd:
			sound.position = Vector3(245,4,-205)
		if body == car:
			engine = sound
			add_child(sound)
		else:
			body.add_child(sound)
		sound.play()
