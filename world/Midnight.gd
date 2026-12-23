extends Node3D

var blackout := false
var grid := Node3D.new()
var lamps: Array[Vector3] = []
var pool: Array[OmniLight3D] = []
var pitch: Array[OmniLight3D] = []
var rain: CPUParticles3D
var hiss: AudioStreamPlayer
var thunder: AudioStreamPlayer
var timer := 0.0
var storm := 32.0
var cells := {}
@onready var sun: DirectionalLight3D = $"../Sun"

func _ready() -> void:
	add_child(grid)
	for child in get_parent().get_children():
		if child is OmniLight3D:
			pitch.append(child)
	if DisplayServer.get_name() == "headless":
		return
	var amber := Color("ffce87")
	var teal := Color("40ffde")
	var rose := Color("ff438a")
	for x in [47,73,317,343]:
		for n in [121,166,211,266]:
			if x == 317 and n == 266:
				continue
			var pos := Vector3(x+2*signf(200-x),6.36,-n)
			_glow(pos,Vector3(0.8,0.11,0.4),amber)
			lamps.append(pos)
	for j in range(60,91,5):
		_glow(Vector3(41.6,5.31,-j),Vector3(0.93,0.036,0.5),Color("dfedff"))
	for n in [65,75,85]:
		_glow(Vector3(42.53,5.8,-n),Vector3(0.1,0.2,9.6),teal)
	for n in [230,236,242]:
		_glow(Vector3(295.45,2.4,-n),Vector3(0.12,0.16,4.9),rose)
	for s in [-1,1]:
		_glow(Vector3(225,6.83,-305+s*9.7),Vector3(42,0.15,0.15),teal)
		for x in range(204,247,7):
			_glow(Vector3(x,7.64,-305+s*10),Vector3(0.34,0.35,0.34),rose,false)
	for n in range(95,286,12):
		for x in [54,66,324,336]:
			_glow(Vector3(x,0.05,-n),Vector3(0.16,0.04,0.4),amber,false)
	for p in [Vector3(45,5,-81),Vector3(46,5,-280),Vector3(298,5,-244),Vector3(225,6,-305)]:
		lamps.append(p)
	for x in [60,330]:
		for n in range(332,4520,25):
			for side in [-1,1]:
				_glow(Vector3(x+side*8.5,8.73,-n),Vector3(1.65,0.14,0.54),amber)
				_glow(Vector3(x+side*11.55,0.96,-n),Vector3(0.14,0.23,1.4),teal,false)
	for powered in cells:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		var cube := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		cube.material = mat
		batch.mesh = cube
		batch.instance_count = cells[powered].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,cells[powered][i][0])
			batch.set_instance_color(i,cells[powered][i][1])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(grid if powered else self).add_child(group)
	cells.clear()
	for i in 3:
		var light := OmniLight3D.new()
		light.omni_range = 19
		light.light_energy = 4
		grid.add_child(light)
		pool.append(light)
	_weather()

func _glow(p: Vector3, size: Vector3, tint: Color, powered := true) -> void:
	if not cells.has(powered):
		cells[powered] = []
	cells[powered].append([Transform3D(Basis.from_scale(size),p),tint])

func _weather() -> void:
	rain = CPUParticles3D.new()
	thunder = AudioStreamPlayer.new()
	rain.amount = 520
	rain.lifetime = 0.85
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(13,1,13)
	rain.gravity = Vector3(1,-34,0)
	rain.direction = Vector3(0.1,-1,0)
	rain.spread = 4
	rain.initial_velocity_min = 9
	rain.initial_velocity_max = 13
	var streak := BoxMesh.new()
	streak.size = Vector3(0.009,0.16,0.009)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("63778b")
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.0
	mat.distance_fade_max_distance = 2.2
	streak.material = mat
	rain.mesh = streak
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	hiss = AudioStreamPlayer.new()
	hiss.bus = &"Weather"
	hiss.stream = $"../StreetLife"._loop(4)
	hiss.volume_db = -25
	add_child(hiss)
	hiss.play()
	thunder.bus = &"Weather"
	thunder.stream = $"../StreetLife"._loop(3)
	thunder.pitch_scale = 0.18
	thunder.volume_db = -8
	add_child(thunder)

func switch_off(value: bool) -> void:
	blackout = value
	get_parent().apartments.set_shader_parameter("powered",not value)
	get_parent().pavement.set_shader_parameter("powered",not value)
	grid.visible = not value
	for light in pitch:
		light.visible = not value
	sun.light_energy = 0.12 if value else 0.28
	if value and thunder:
		thunder.play()

func _process(dt: float) -> void:
	if pool.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	rain.visible = not get_parent().highway.covered(-eye.z)
	rain.position = eye+Vector3.UP*9
	storm -= dt
	if storm<0:
		thunder.play()
		storm = 43
	timer -= dt
	if timer>0 or blackout:
		return
	timer = 0.2
	if -eye.z>=320:
		var x := 60 if eye.x<195 else 330
		var near := roundf((-eye.z-332)/25)*25+332
		for i in pool.size():
			var lamp := pool[i]
			var n := near+(i-1)*25
			lamp.position = Vector3(x+8.5*signf(eye.x-x),8.5,-n)
			lamp.light_color = Color("ffcf97")
			lamp.light_energy = 4 if n>=320 and n<4520 else 0
		return
	lamps.sort_custom(func(a,b): return eye.distance_squared_to(a)<eye.distance_squared_to(b))
	for i in pool.size():
		var light := pool[i]
		var p := lamps[i]
		light.position = p
		light.light_color = Color("45fadb") if p.x<46 else (Color("ff6196") if p.x==298 else Color("ffb965"))
		light.light_energy = 4*clampf((48-eye.distance_to(p))/20,0,1)
