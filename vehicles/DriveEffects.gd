extends Node3D

const CAPACITY := 1536
@onready var car = get_parent()
@onready var tires := [car.get_node("RearLeft"),car.get_node("RearRight")]
var smoke: Array[CPUParticles3D] = []
var previous := [Vector3.INF,Vector3.INF]
var rubber := MultiMesh.new()
var rubber_material := ShaderMaterial.new()
var tracks := MultiMeshInstance3D.new()
var flame := Node3D.new()
var fire := ShaderMaterial.new()
var glow := OmniLight3D.new()
var now := 0.0
var last_mark := -12.0
var written := 0

func _ready() -> void:
	var quad := QuadMesh.new()
	rubber_material.shader = preload("res://vehicles/Rubber.gdshader")
	quad.material = rubber_material
	rubber.transform_format = MultiMesh.TRANSFORM_3D
	rubber.use_custom_data = true
	rubber.mesh = quad
	rubber.instance_count = CAPACITY
	rubber.visible_instance_count = 0
	tracks.multimesh = rubber
	tracks.top_level = true
	tracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracks)
	var puff := _puff()
	for i in 2:
		var emitter := CPUParticles3D.new()
		emitter.emitting = false
		emitter.local_coords = false
		emitter.amount = 80
		emitter.lifetime = 1.15
		emitter.direction = Vector3.UP
		emitter.spread = 72
		emitter.initial_velocity_min = 0.35
		emitter.initial_velocity_max = 1.25
		emitter.gravity = Vector3(0.25,0.85,0)
		emitter.scale_amount_min = 0.8
		emitter.scale_amount_max = 1.35
		emitter.scale_amount_curve = Curve.new()
		emitter.scale_amount_curve.add_point(Vector2(0,0.35))
		emitter.scale_amount_curve.add_point(Vector2(0.6,0.85))
		emitter.scale_amount_curve.add_point(Vector2(1,1))
		emitter.color_ramp = Gradient.new()
		emitter.color_ramp.colors = PackedColorArray([Color(0.86,0.88,0.94,0.72),Color(0.58,0.65,0.78,0)])
		emitter.mesh = puff
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(emitter)
		smoke.append(emitter)
	add_child(flame)
	flame.position = Vector3(-0.566,-0.29,2.205)
	fire.shader = preload("res://vehicles/NitroFlame.gdshader")
	var jet := QuadMesh.new()
	jet.size = Vector2(1,0.44)
	jet.material = fire
	for i in 3:
		var plane := MeshInstance3D.new()
		plane.mesh = jet
		plane.position.z = 0.5
		plane.basis = Basis(Vector3.BACK,i*PI/3)*Basis(Vector3.UP,-PI/2)
		plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.add_child(plane)
	glow.light_color = Color("569bff")
	glow.omni_range = 2.6
	glow.position.z = 0.26
	flame.add_child(glow)
	flame.hide()

func _puff() -> QuadMesh:
	var img := Image.create(64,64,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.095
	for y in 64:
		for x in 64:
			var r := Vector2(x-31.5,y-31.5).length()/32
			var alpha := (1.0-smoothstep(0.12,1.0,r))*(0.75+0.45*noise.get_noise_2d(x,y))
			img.set_pixel(x,y,Color(1,1,1,alpha))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = ImageTexture.create_from_image(img)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*1.9
	quad.material = mat
	return quad

func _physics_process(dt: float) -> void:
	now += dt
	flame.visible = car.boosting and not car.freeze and not car.reduced_effects
	if flame.visible:
		var flicker := 0.8+0.15*sin(now*43)+0.12*sin(now*69)
		flame.scale.z = flicker*1.35
		glow.light_energy = flicker*2.5
		fire.set_shader_parameter("phase",now)
	for i in 2:
		var ray: RayCast3D = tires[i]
		var active: bool = car.drifting and not car.freeze and ray.is_colliding() and ray.get_collision_normal().dot(car.global_basis.y)>0.55
		smoke[i].emitting = active
		if not active:
			previous[i] = Vector3.INF
			continue
		var up := ray.get_collision_normal()
		var point := ray.get_collision_point()+up*0.045
		smoke[i].global_position = point+up*0.11
		var start: Vector3 = previous[i]
		if not start.is_finite():
			previous[i] = point
			continue
		var length := start.distance_to(point)
		if length<0.12:
			continue
		previous[i] = point
		if length>1.5:
			continue
		var along := start.direction_to(point)
		var across := along.cross(up).normalized()
		var basis := Basis(across*0.255,along*(length+0.025),up)
		var index := written%CAPACITY
		rubber.set_instance_transform(index,Transform3D(basis,(point+start)*0.5))
		rubber.set_instance_custom_data(index,Color(now,0,0,1))
		written += 1
		last_mark = now
		rubber.visible_instance_count = mini(written,CAPACITY)
	if now-last_mark>=12:
		written = 0
		rubber.visible_instance_count = 0
	else:
		rubber_material.set_shader_parameter("clock_seconds",now)
