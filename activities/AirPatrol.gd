extends Node3D

const Road = preload("res://world/Highway.gd")
const RANGE := 148.0
const BREAK_TIME := 0.32
const SEARCH_TIME := 3.6
var course := Vector3.ZERO
var last_fix := Vector3.ZERO
var under_cover := false
var highway: Road
var tracking := false
var lost := 0.0
var age := 0.0
var velocity := Vector3.ZERO
var aim := Vector3.ZERO
var heading := 1.0
var center := 0.0
var rotor: Node3D
var tail: Node3D
var lamp: SpotLight3D
var mist: Control
var beacon: OmniLight3D
var sound: AudioStreamPlayer3D

func launch(police) -> void:
	var car: RigidBody3D = police.job.car
	highway = police.highway
	police.job.district.add_child(self)
	center = Road.WEST if car.position.x<Road.CENTER else Road.EAST
	heading = signf(car.basis.z.z)
	position = Vector3(center+heading*19,18,car.position.z-heading*90)
	velocity.z = -heading*car.forward_speed()*0.72
	aim = car.position
	last_fix = aim
	if DisplayServer.get_name()!="headless":
		_build(police)

func tick(dt: float, car: RigidBody3D, driving: bool) -> void:
	age += dt
	var target := car.global_position+Vector3.UP*0.65
	var eye := global_position-Vector3.UP*1.25
	var sweeping := lost>=BREAK_TIME
	var clear := driving and not under_cover and target.distance_squared_to(eye)<RANGE*RANGE
	if sweeping:
		clear = clear and aim.distance_to(target)<6.0
	# Deck edges can admit a diagonal ray through a portal even under a roof.
	if absf(target.x-center)<Road.WIDTH*0.5 and highway.covered(-target.z):
		under_cover = true
		clear = false
	if clear:
		var ray := PhysicsRayQueryParameters3D.create(eye,target,1)
		clear = get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	# Once the crew loses the car, fly the last course instead of following
	# the hidden driver. Even a short bridge lets a fast car slip away.
	if clear:
		lost = 0
		last_fix = target
		course = car.linear_velocity.slide(Vector3.UP).limit_length(78)
		var desired := target+car.linear_velocity*0.045
		aim = aim.lerp(desired,1-exp(-dt*19))
		var station := Vector3(center+heading*(19+2*sin(age*0.67)),15+sin(age*1.25),target.z-55*heading)
		var requested := Vector3(0,0,car.linear_velocity.z)+(station-position)*0.82
		velocity = velocity.move_toward(requested.limit_length(75),dt*9)
	else:
		lost += dt
		# Coast during brief occlusions, then climb away without reading the hidden car.
		if lost>=BREAK_TIME:
			velocity = velocity.move_toward(Vector3(0,7,0),dt*13)
		# A moving search cone follows the last observation. A deck breaks lock for good.
		aim = last_fix+course*lost+Vector3.RIGHT*12*sin(maxf(0,lost-BREAK_TIME)*3.6)
	position += velocity*dt
	rotation = Vector3(-0.12,atan2(-velocity.x,heading*maxf(5,absf(velocity.z))),-velocity.x*0.025)
	tracking = clear and lost==0 and aim.distance_to(target)<5.5
	if not lamp:
		return
	rotor.rotate_y(35*dt)
	tail.rotate_x(51*dt)
	beacon.visible = car.get("reduced_effects")!=true and fmod(age,1.0)<0.12
	sound.volume_db = -4-14*minf(1,lost)
	lamp.visible = tracking or (lost>0 and not under_cover and eye.distance_to(aim)<RANGE)
	mist.visible = tracking
	if lamp.visible:
		lamp.global_position = eye+velocity*dt
		lamp.look_at(aim,Vector3.UP)
		mist.queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(mist):
		mist.queue_free()

func _draw_beam() -> void:
	# Project the mist between the two ends of the live searchlight.
	var camera := get_viewport().get_camera_3d()
	if not camera or not tracking or not camera.is_position_in_frustum(lamp.global_position) or camera.is_position_behind(aim):
		return
	var start := camera.unproject_position(lamp.global_position)
	var end := camera.unproject_position(aim)
	if start.distance_squared_to(end)<1.0:
		return
	var across := start.direction_to(end).orthogonal()
	var width := clampf(start.distance_to(end)*0.14,8,44)
	for i in range(10,0,-1):
		var edge := across*i*0.1
		var bright := Color(0.79,0.94,1,0.13)
		var dim := Color(0.75,0.92,1,0.006)
		mist.draw_polygon(PackedVector2Array([start-edge*3,start+edge*3,end+edge*width,end-edge*width]),PackedColorArray([bright,bright,dim,dim]))
	mist.draw_circle(start,7,Color(0.7,0.9,1,0.24))
	mist.draw_circle(start,3,Color.WHITE)

func _piece(parent: Node3D, at: Vector3, size: Vector3, color: Color, round_body := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if round_body:
		var hull := SphereMesh.new()
		hull.height = 1
		hull.radial_segments = 16
		hull.rings = 8
		part.mesh = hull
	else:
		part.mesh = BoxMesh.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at
	part.scale = size
	return part

func _build(police) -> void:
	beacon = OmniLight3D.new()
	lamp = SpotLight3D.new()
	tail = Node3D.new()
	rotor = Node3D.new()
	var navy := Color("183459")
	var white := Color("ebf4ff")
	var dark := Color("121b2a")
	_piece(self,Vector3.ZERO,Vector3(2.7,2.65,5.6),white,true)
	_piece(self,Vector3(0,0.12,-1.3),Vector3(2.6,2,3.5),Color("244d68"),true)
	_piece(self,Vector3(0,0.02,0.75),Vector3(2.82,1.74,3.8),navy,true)
	_piece(self,Vector3(0,0.4,4.4),Vector3(0.48,0.55,6),white).rotation.x = -0.09
	_piece(self,Vector3(0,1.36,7),Vector3(0.21,2.25,1),navy).rotation.x = 0.28
	_piece(self,Vector3(0,0.55,5.9),Vector3(3.4,0.15,0.64),navy)
	_piece(self,Vector3(0,1.46,0),Vector3(0.26,0.8,0.26),dark)
	for side in [-1,1]:
		_piece(self,Vector3(side*1.2,-1.64,0),Vector3(0.14,0.14,4.6),dark)
		for z in [-1,1]:
			_piece(self,Vector3(side*1.02,-1.19,z),Vector3(0.12,1.1,0.13),dark).rotation.z = side*0.4
		_piece(self,Vector3(side*0.57,1.04,0.95),Vector3(0.78,0.8,2.8),navy,true)
	add_child(rotor)
	rotor.position.y = 1.9
	add_child(tail)
	tail.position = Vector3(0.28,1.28,7.15)
	for i in 2:
		_piece(rotor,Vector3.ZERO,Vector3(13.6,0.08,0.36),dark).rotation.y = i*PI/2
		_piece(tail,Vector3.ZERO,Vector3(0.1,2.3,0.18),white).rotation.x = i*PI/2
	add_child(beacon)
	beacon.position = Vector3(0,2.55,7.25)
	beacon.light_color = Color("ff261b")
	beacon.light_energy = 5
	add_child(lamp)
	lamp.spot_range = 155
	lamp.spot_angle = 5.0
	lamp.spot_attenuation = 0.65
	lamp.light_energy = 6
	lamp.light_color = Color("e4f6ff")
	var bulb := _piece(lamp,Vector3.ZERO,Vector3.ONE*0.75,white,true)
	bulb.material_override.emission_enabled = true
	bulb.material_override.emission = Color("c7f7ff")
	bulb.material_override.emission_energy_multiplier = 4
	mist = Control.new()
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	police.job.hud.add_child(mist)
	police.job.hud.move_child(mist,0)
	mist.draw.connect(_draw_beam)
	sound = AudioStreamPlayer3D.new()
	sound.bus = &"Action"
	sound.stream = police.life._loop(8)
	sound.unit_size = 48
	add_child(sound)
	sound.play()
