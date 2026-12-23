extends RefCounted

# A streaming window follows the driver along the two straights and North Turn.
# Distances along a lane increase in that lane's direction of travel.
const RANGE := 390.0
const MAX_ACTIVE := 36
const COLORS := ["c5d4dd","984032","33627e","e2b04e","e9e6dd","505a69","297769"]
var course_closed := false
var life
var road
var lanes: Array[Curve2D] = []
var fleet: Array[Dictionary] = []
var pool: Array[Dictionary] = []
var models := {}
var rng := RandomNumberGenerator.new()
var refresh := 0.0
var last_focus := Vector2.INF
var hazards: Array[Node3D] = []
const SIGNAL := 0.65
const CROSS_TIME := 2.15

func setup(street: Node, highway: RefCounted) -> void:
	life = street
	road = highway
	rng.seed = 837
	for direction in [1,-1]:
		for offset in [7.5,2.5]:
			var lane := Curve2D.new()
			lane.bake_interval = 6.0
			var line: PackedVector2Array = road.line
			for j in line.size():
				var i: int = j if direction==1 else line.size()-1-j
				var tangent: Vector2 = (line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()*direction
				lane.add_point(line[i]+Vector2(-tangent.y,tangent.x)*offset)
			lanes.append(lane)

func clear_at(point: Vector3, gap: float) -> bool:
	for vehicle in fleet:
		if vehicle.body.position.distance_squared_to(point)<gap*gap:
			return false
	return true

func open_passage(point: Vector3, seconds: float) -> bool:
	# Don't set a barricade alongside another vehicle as the chase arrives.
	for v in fleet:
		var body: RigidBody3D = v.body
		if absf(body.position.x-point.x)>11:
			continue
		var projected := body.position+body.linear_velocity*seconds
		if absf(projected.z-point.z)<55:
			return false
	return true

func _model(style: int, paint: int) -> Mesh:
	var key := style*10+paint
	if models.has(key):
		return models[key]
	var shell := Node3D.new()
	var tint: String = COLORS[paint]
	var suv := style==1
	var roof := 1.72 if suv else 1.43
	var tall := roof-0.92
	life._part(shell,Vector3(0,0.53,0),Vector3(1.88,0.57,4.45),tint)
	life._part(shell,Vector3(0,0.84,0),Vector3(1.89,0.31,4.38),tint)
	life._part(shell,Vector3(0,0.93+tall/2,0.35),Vector3(1.71,tall,3.37 if suv else 2.63),"15273a")
	life._part(shell,Vector3(0,roof,0.42),Vector3(1.64,0.12,3.08 if suv else 2.18),tint)
	life._part(shell,Vector3(0,0.34,0),Vector3(1.82,0.26,4.51),"18212c")
	life._part(shell,Vector3(0,0.63,-2.22),Vector3(0.9,0.3,0.06),"15202a")
	for side in [-1,1]:
		life._part(shell,Vector3(side*0.855,0.92+tall/2,0.24),Vector3(0.045,tall,0.12),"222630")
		life._part(shell,Vector3(side*0.845,0.92+tall/2,1.85 if suv else 1.46),Vector3(0.09,tall,0.22),tint).rotation.x = 0.25
		life._part(shell,Vector3(side*0.83,0.92+tall/2,-1.14 if suv else -0.83),Vector3(0.09,tall,0.12),tint).rotation.x = 0.36
		life._part(shell,Vector3(side,1.02,-0.79),Vector3(0.23,0.13,0.18),tint)
		life._part(shell,Vector3(0,0.54,side*2.24),Vector3(0.51,0.14,0.04),"edbf4d" if side>0 else "e0dddd")
		for axle in [-1.43,1.43]:
			for rim in [false,true]:
				var wheel = life._part(shell,Vector3(side*0.86,0.35,axle),Vector3.ONE,"a5abb6" if rim else "111822")
				var disc := CylinderMesh.new()
				disc.radial_segments = 16
				disc.height = 0.29 if rim else 0.27
				disc.top_radius = 0.215 if rim else 0.35
				disc.bottom_radius = disc.top_radius
				wheel.mesh = disc
				wheel.rotation.z = PI/2
	preload("res://core/RigidVisual.gd").combine(shell)
	models[key] = shell.get_child(0).mesh
	shell.free()
	return models[key]

func _make(style: int) -> Dictionary:
	var van := style==2
	var body: RigidBody3D = life._traffic_vehicle(rng.randi_range(0,3),van)
	var brake := body.get_node("BrakeLights") as Node3D
	var indicators := []
	if not van:
		body.mass = 1730 if style==1 else 1380
		var box := body.get_child(0) as CollisionShape3D
		box.shape.size = Vector3(1.88,1.49 if style==1 else 1.21,4.46)
		box.position.y = box.shape.size.y/2+0.23
		var shell := MeshInstance3D.new()
		shell.mesh = _model(style,rng.randi_range(0,COLORS.size()-1))
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(shell)
		brake.position = Vector3(0,-0.06,-0.42)
		brake.scale.y = 0.94
	for side in [-1,1]:
		var indicator := Node3D.new()
		indicator.hide()
		body.add_child(indicator)
		indicators.append(indicator)
		for rear in [false,true]:
			var tint := "ce1d14" if rear else "dbf5ff"
			var z := 2.73 if van else 2.255
			var amber := "ff930a"
			life._part(indicator,Vector3(side*0.86,0.86,z*1.025 if rear else -z*1.025),Vector3(0.16,0.105,0.08),amber)
			life.materials[amber].emission_enabled = true
			life.materials[amber].emission = Color(amber)
			life.materials[amber].emission_energy_multiplier = 3
			life._part(body,Vector3(side*0.72,0.82 if van else 0.76,z if rear else -z),Vector3(0.38,0.145,0.05),tint)
			life.materials[tint].emission_enabled = true
			life.materials[tint].emission = Color(tint)
			life.materials[tint].emission_energy_multiplier = 0.7 if rear else 2.0
	var lights := ShaderMaterial.new()
	lights.shader = preload("res://vehicles/TrafficLights.gdshader")
	lights.set_shader_parameter("half_length",2.7 if van else 2.23)
	var patch := PlaneMesh.new()
	patch.size = Vector2(7,24)
	patch.material = lights
	var reflection := MeshInstance3D.new()
	reflection.mesh = patch
	reflection.position.y = 0.042
	reflection.visibility_range_end = 105
	reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(reflection)
	var audio := AudioStreamPlayer3D.new()
	if DisplayServer.get_name()!="headless":
		audio.stream = life._loop(7)
		audio.unit_size = 6
		audio.max_distance = 42
		audio.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	audio.bus = &"Traffic"
	body.add_child(audio)
	return {"body":body,"brake":brake,"style":style,"lights":lights,"audio":audio,"indicators":indicators}

func _spawn(index: int, at: float, focus: Vector2, marked_van := false) -> void:
	if fleet.size()>=MAX_ACTIVE:
		return
	var lane := lanes[index]
	if at<45 or at>lane.get_baked_length()-55:
		return
	var p := lane.sample_baked(at)
	if p.distance_to(focus)<85:
		return
	var position := Vector3(p.x,0.02,-p.y)
	if not clear_at(position,18):
		return
	for other in hazards:
		if position.distance_to(other.position)<55:
			return
	var fast := index%2==1
	var style := 2 if not fast and rng.randf()<0.42 else rng.randi_range(0,1)
	if marked_van:
		style = 2
	var vehicle := {}
	for i in pool.size():
		var candidate := pool[i]
		if candidate.style==style:
			vehicle = pool.pop_at(i)
			break
	if vehicle.is_empty():
		vehicle = _make(style)
	var body: RigidBody3D = vehicle.body
	var dir := p.direction_to(lane.sample_baked(at+2))
	var cruise := rng.randf_range(26,30.5) if fast else rng.randf_range(19,24)
	if style==2:
		cruise -= 1.5
	vehicle.merge({"lane":lane,"at":at,"cruise":cruise,"index":index},true)
	vehicle.merge({"dest":-1,"timer":0.0,"cool":1.0,"passing":false,"offset":0.0,"yielding":false},true)
	for lamp in vehicle.indicators:
		lamp.hide()
	body.freeze = false
	body.collision_layer = 4
	body.collision_mask = 7
	body.position = position
	body.rotation.y = atan2(-dir.x,dir.y)
	body.linear_velocity = -body.basis.z*minf(cruise,_road_speed(p.y,dir.y))
	body.angular_velocity = Vector3.ZERO
	body.show()
	fleet.append(vehicle)

func _road_speed(n: float, north: float) -> float:
	if n>road.BEND-120:
		return 19.0
	if north<0 and n<480:
		return 13.0
	return 31.0

func _stream(focus: Vector2) -> void:
	var fresh := focus.distance_to(last_focus)>300
	last_focus = focus
	for i in range(fleet.size()-1,-1,-1):
		var v := fleet[i]
		var body: RigidBody3D = v.body
		if life._point(body).distance_to(focus)>RANGE+60 or v.at>v.lane.get_baked_length()-4:
			body.hide()
			v.audio.stop()
			body.collision_layer = 0
			body.collision_mask = 0
			body.freeze = true
			pool.append(v)
			fleet.remove_at(i)
	if focus.y<road.START-35:
		last_focus = Vector2.INF
		return
	for index in lanes.size():
		var lane := lanes[index]
		var at := lane.get_closest_offset(focus)
		var space := 185 if index%2 else 135
		if fresh:
			for direction in [-1,1]:
				var distance := rng.randf_range(95,space+30)
				while distance<RANGE:
					_spawn(index,at+direction*distance,focus)
					distance += rng.randf_range(space*0.75,space*1.35)
		for direction in [-1,1]:
			var edge: float = at+direction*RANGE
			var gap := INF
			for v in fleet:
				if v.index==index:
					gap = minf(gap,absf(v.at-edge))
			if gap>space:
				_spawn(index,edge,focus)

func tick(dt: float) -> void:
	if course_closed:
		return
	var focus: Vector2 = life._point(life.player)
	if focus.y<road.START-35 and fleet.is_empty():
		return
	hazards.assign([life.car,life.player])
	for node in life.get_parent().get_children():
		if node is RigidBody3D:
			hazards.append(node)
	refresh -= dt
	if refresh<=0 or focus.distance_to(last_focus)>300:
		refresh = 0.25
		_stream(focus)
	for v in fleet:
		_drive(v,dt)

func _gap_clear(v: Dictionary, dest: int, forward: Vector3) -> bool:
	var body: RigidBody3D = v.body
	var speed := body.linear_velocity.dot(forward)
	var right := forward.cross(Vector3.UP)
	var side := 5.0 if dest%2==1 else -5.0
	for other in fleet:
		if other.body==body or (other.index!=dest and other.dest!=dest):
			continue
		var gap := forward.dot(other.body.position-body.position)
		var projected := gap+(forward.dot(other.body.linear_velocity)-speed)*3.5
		if minf(gap,projected)<25 and maxf(gap,projected)>-20:
			return false
	for actor in hazards:
		var delta := actor.position-body.position
		var lateral := right.dot(delta)-side
		var drift := right.dot(actor.linear_velocity) if actor is RigidBody3D else 0.0
		if minf(lateral,lateral+drift)>3.1 or maxf(lateral,lateral+drift)<-3.1:
			continue
		var gap := forward.dot(delta)
		var pace := forward.dot(actor.linear_velocity) if actor is RigidBody3D else 0.0
		var projected := gap+(pace-speed)*3.5
		if minf(gap,projected)<24 and maxf(gap,projected)>-18:
			return false
	return true

func _maneuver(v: Dictionary, dt: float, p: Vector2, tangent: Vector2, speed: float) -> void:
	var body: RigidBody3D = v.body
	var forward := Vector3(tangent.x,0,-tangent.y)
	var right := forward.cross(Vector3.UP)
	var outside: bool = v.index%2==0
	var dest: int = v.index^1
	var straight: bool = p.y>525 and p.y<road.BEND-150 and speed>10
	v.cool = maxf(0,v.cool-dt)
	var urgent := false
	var nearby := false
	var time_to_pass := INF
	v.oncoming = false
	for actor in hazards:
		if not actor is RigidBody3D:
			continue
		var delta := actor.position-body.position
		var behind := -delta.dot(forward)
		var closing: float = forward.dot(actor.linear_velocity)-speed
		if behind<0 and behind> -205 and closing< -speed-10 and absf(delta.dot(right))<2.8:
			v.oncoming = true
			urgent = true
			time_to_pass = 0.0
			continue
		if absf(delta.dot(right))>8 or behind< -12 or behind>225 or closing<8:
			continue
		nearby = true
		if absf(delta.dot(right))<2.9 and behind/closing<4.4:
			urgent = true
			time_to_pass = minf(time_to_pass,behind/closing)
	v.yielding = urgent and straight
	if v.dest<0 and straight and (v.cool<=0 or urgent):
		var request := false
		if urgent:
			# Move only when there is time to finish before the faster car arrives.
			request = time_to_pass>3.2
		elif not nearby and outside:
			for other in fleet:
				if other.index!=v.index or other.dest>=0:
					continue
				var gap: float = other.at-v.at
				if gap>26 and gap<90 and other.cruise<v.cruise-1.6:
					request = true
					break
		elif not nearby and v.passing:
			request = true
			for other in fleet:
				var gap := forward.dot(other.body.position-body.position)
				if other.index==dest and gap> -28 and gap<95:
					request = false
		if request and _gap_clear(v,dest,forward):
			v.dest = dest
			v.timer = 0.0
	if v.dest>=0:
		v.timer += dt
		if v.timer<=SIGNAL+dt and not _gap_clear(v,dest,forward):
			v.dest = -1
			v.cool = 1.5
		elif v.timer>=SIGNAL+CROSS_TIME:
			v.index = dest
			v.lane = lanes[dest]
			v.at = v.lane.get_closest_offset(p)
			v.passing = outside
			v.dest = -1
			v.cool = 3.0
			v.offset = 0.0
	var blink: bool = v.dest>=0 and fmod(v.timer,0.64)<0.34
	v.indicators[0].visible = blink and not outside
	v.indicators[1].visible = blink and outside
	var bias := 0.0
	if v.dest>=0:
		bias = (5.0 if outside else -5.0)*smoothstep(SIGNAL,SIGNAL+CROSS_TIME,v.timer)
	elif v.yielding:
		bias = -1.15 if outside else 0.8
	v.offset = move_toward(v.offset,bias,dt*4.0)

func _drive(v: Dictionary,dt: float) -> void:
	var body: RigidBody3D = v.body
	var lane: Curve2D = v.lane
	var p: Vector2 = life._point(body)
	# Reproject locally after impacts, avoiding a full route scan every tick.
	var at: float = v.at
	var here := lane.sample_baked(at)
	var tangent := lane.sample_baked(maxf(0,at-1)).direction_to(lane.sample_baked(minf(lane.get_baked_length(),at+1)))
	at = clampf(at+(p-here).dot(tangent),0,lane.get_baked_length())
	v.at = at
	var forward := -body.basis.z
	var speed := body.linear_velocity.dot(forward)
	_maneuver(v,dt,p,tangent,speed)
	lane = v.lane
	at = v.at
	var target := minf(v.cruise,_road_speed(p.y,tangent.y))
	if v.passing:
		target = minf(v.cruise+4.5,_road_speed(p.y,tangent.y))
	if v.oncoming:
		target = minf(target,8.0)
	for other in fleet:
		if other.body==body:
			continue
		if other.index!=v.index and other.dest!=v.index and other.index!=v.dest:
			continue
		var gap: float = tangent.dot(life._point(other.body)-p)
		if gap>0 and gap<135:
			var lead: float = maxf(0,other.body.linear_velocity.dot(forward))
			target = minf(target,life._safe_speed(gap-7-1.1*lead,lead))
	for actor in hazards:
		var difference: Vector2 = life._point(actor)-p
		var ahead := tangent.dot(difference)
		if ahead<=0 or ahead>135:
			continue
		var center := lane.sample_baked(minf(at+ahead,lane.get_baked_length()))
		var radius := 3.5 if actor is RigidBody3D and absf(actor.basis.z.dot(forward))<0.55 else 2.18
		if center.distance_to(life._point(actor))<radius:
			var lead: float = maxf(0,actor.linear_velocity.dot(forward)) if actor is RigidBody3D else 0
			target = minf(target,life._safe_speed(ahead-8-lead,lead))
	var aim := lane.sample_baked(minf(at+maxf(6,speed*0.65),lane.get_baked_length()))
	aim += Vector2(tangent.y,-tangent.x)*v.offset
	var heading := Vector3(aim.x-body.position.x,0,-aim.y-body.position.z)
	var error := forward.signed_angle_to(heading,Vector3.UP)
	body.angular_velocity.y = clampf(error*3.4,-0.8,0.8)
	var drive := clampf((target-speed)*2.4,-8,2.6)
	var braking := drive< -0.65 or target<0.3
	if v.brake.visible!=braking:
		v.brake.visible = braking
		v.lights.set_shader_parameter("braking",braking)
	var audio: AudioStreamPlayer3D = v.audio
	if audio.stream and body.position.distance_squared_to(life.player.position)<1764:
		audio.pitch_scale = clampf(0.65+speed*0.024,0.6,1.55)
		audio.volume_db = clampf(-25+speed*0.45,-25,-10)
		if not audio.playing:
			audio.play()
	elif audio.playing:
		audio.stop()
	var grip := clampf(-body.linear_velocity.dot(body.basis.x)*9,-7,7)
	body.apply_central_force((forward*drive+body.basis.x*grip).limit_length(9)*body.mass)
