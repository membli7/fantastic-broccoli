extends Node3D

const Visual = preload("res://core/RigidVisual.gd")

const Coachwork = preload("res://core/Coachwork.gd")
const PAINT := Color("c4381e")
const DARK := Color("161f29")
const GLASS := Color("102638")
const IVORY := Color("ffe8b5")
const ALLOY := Color("abbcc2")
var materials := {}
@onready var brake_lights := Node3D.new()
var beams: Array[SpotLight3D] = []
var enamel := ShaderMaterial.new()
@onready var scars := Node3D.new()
var paint := PAINT
var glass := ShaderMaterial.new()
var kit: Node3D
var paint_trim: Node3D
const Workshop = preload("res://vehicles/Workshop.gd")


func part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.32 if color == GLASS else 0.62
		materials[color] = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = materials[color]
	# Keep painted mirrors and spoilers out of the fixed vertex-colour batch.
	if parent==self and color==paint:
		if not paint_trim:
			paint_trim = Node3D.new()
			add_child(paint_trim)
		paint_trim.add_child(visual)
	else:
		parent.add_child(visual)
	visual.position = at
	return visual


func panel(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(self, mesh, at, color)


# Each station specifies height, half width, nose, tail and corner radius.
# Build the skin in horizontal rings. Shared vertices smooth the shoulders.
func skin(stations: Array, finish: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT := 28
	for i in stations.size():
		var row: Array = stations[i]
		var radius: float = row[4]
		for corner in 4:
			var sx := 1 if corner in [0,3] else -1
			var sz := 1 if corner<2 else -1
			var center := Vector3(sx*(row[1]-radius),row[0],(row[3] if sz>0 else row[2])-sz*radius)
			for j in 7:
				var angle := (corner+j/6.0)*PI/2
				var p := center+radius*Vector3(cos(angle),0,sin(angle))
				surface.add_vertex(p)
		if i>0:
			for j in COUNT:
				var a := (i-1)*COUNT+j
				var b := (i-1)*COUNT+(j+1)%COUNT
				for index in [a,b,a+COUNT,b,b+COUNT,a+COUNT]:
					surface.add_index(index)
	var top := (stations.size()-1)*COUNT
	for j in range(1,COUNT-1):
		for index in [top,top+j,top+j+1,0,j+1,j]:
			surface.add_index(index)
	surface.generate_normals()
	surface.set_material(finish)
	var body := MeshInstance3D.new()
	body.mesh = surface.commit()
	add_child(body)


func _ready() -> void:
	glass.shader = preload("res://vehicles/Glass.gdshader")
	glass.set_shader_parameter("paint",paint)
	enamel.shader = preload("res://vehicles/Enamel.gdshader")
	enamel.set_shader_parameter("paint",paint)
	panel(Vector3(0,-0.13,0),Vector3(1.24,0.3,3.68),DARK)
	panel(Vector3(0,0.82,1.49),Vector3(1.39,0.042,0.23),DARK)
	panel(Vector3(0,0.795,1.61),Vector3(0.48,0.028,0.018),Color("b62924"))
	panel(Vector3(0,0.385,1.765),Vector3(0.56,0.021,0.025),DARK).rotation.z = -0.08
	panel(Vector3(0,0.395,1.763),Vector3(0.22,0.032,0.026),DARK).rotation.z = 0.14
	panel(Vector3(0,-0.119,-1.994),Vector3(0.53,0.132,0.02),Color("e7e8dd"))
	panel(Vector3(0,0.09,-1.951),Vector3(0.89,0.19,0.036),DARK)
	panel(Vector3(0,-0.145,-1.978),Vector3(1.05,0.116,0.025),DARK)
	panel(Vector3(0,0.016,1.953),Vector3(0.61,0.176,0.03),DARK)
	panel(Vector3(0,0.016,1.97),Vector3(0.52,0.125,0.018),Color("ffbd34"))
	panel(Vector3(0,0.17,1.956),Vector3(0.12,0.043,0.026),ALLOY)
	panel(Vector3(0,0.16,1.941),Vector3(1.21,0.019,0.023),ALLOY)
	panel(Vector3(0,-0.205,1.978),Vector3(1.37,0.067,0.025),DARK)
	for i in 6:
		panel(Vector3((i-2.5)*0.12,-0.236,1.948),Vector3(0.02,0.08,0.08),DARK)
	for row in 4:
		panel(Vector3(0,0.019+row*0.043,-1.974),Vector3(0.82,0.008,0.015),ALLOY)
	for s in [-1,1]:
		panel(Vector3(s*0.811,0.41,-0.683),Vector3(0.162,0.052,0.077),DARK)
		part(self,Coachwork.rounded(Vector3(0.203,0.12,0.145),0.05),Vector3(s*0.94,0.436,-0.68),paint)
		panel(Vector3(s*0.94,0.436,-0.611),Vector3(0.15,0.083,0.012),ALLOY)
		panel(Vector3(s*0.633,0.105,-1.918),Vector3(0.376,0.146,0.077),DARK).rotation.y = -s*0.22
		panel(Vector3(s*0.635,0.15,1.923),Vector3(0.39,0.153,0.073),Color("661221")).rotation.y = s*0.2
		panel(Vector3(s*0.64,-0.174,1.963),Vector3(0.17,0.027,0.019),Color("c22920"))
		panel(Vector3(s*0.863,-0.243,0),Vector3(0.042,0.074,1.82),DARK)
		for z in [0.066,0.99]:
			panel(Vector3(s*0.875,0.186,z),Vector3(0.048,0.05,0.19),DARK)
			panel(Vector3(s*0.903,0.196,z),Vector3(0.022,0.022,0.157),ALLOY)
		for z in [-1.25,1.25]:
			for j in 16:
				var a := (j+0.5)*PI/16
				panel(Vector3(s*0.859,-0.302+0.378*sin(a),z+0.378*cos(a)),Vector3(0.10,0.043,0.079),DARK).rotation.x = -a-PI/2
	for radius in [0.061,0.048]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = radius
		pipe.bottom_radius = radius
		pipe.height = 0.12 if radius>0.05 else 0.13
		part(self,pipe,Vector3(-0.54,-0.265,1.935),ALLOY if radius>0.05 else DARK).rotation.x = PI/2
	Visual.combine(self)
	skin([[-0.29,0.79,-1.87,1.88,0.22],[-0.245,0.85,-1.961,1.965,0.21],
		[-0.13,0.877,-1.977,1.97,0.205],[-0.085,0.852,-1.926,1.926,0.178],
		[0.047,0.887,-1.947,1.946,0.218],[0.18,0.883,-1.926,1.927,0.199],
		[0.223,0.864,-1.848,1.914,0.188],[0.276,0.834,-1.42,1.864,0.154],
		[0.312,0.803,-1.025,1.791,0.13]],enamel)
	skin([[0.304,0.808,-1.048,1.79,0.095],[0.362,0.804,-0.982,1.756,0.094],
		[0.747,0.706,-0.558,1.493,0.116],[0.815,0.686,-0.454,1.428,0.125]],glass)
	skin([[0.786,0.701,-0.502,1.461,0.107],[0.821,0.696,-0.461,1.45,0.126],
		[0.863,0.623,-0.35,1.336,0.172],[0.885,0.432,-0.12,1.162,0.18]],enamel)
	_trim(0.016,1.982,-2.008)
	for side in [-1,1]:
		for j in 2:
			var led := BoxMesh.new()
			led.size = Vector3(0.34,0.022,0.018)
			part(self,led,Vector3(side*0.636,0.189-j*0.072,1.969),Color("fe2020")).rotation.y = side*0.2
		for j in 2:
			var bulb := CylinderMesh.new()
			bulb.top_radius = 0.056
			bulb.bottom_radius = 0.056
			bulb.height = 0.015
			bulb.radial_segments = 16
			part(self,bulb,Vector3(side*(0.553+j*0.143),0.097,-1.986+j*0.031),Color("dcf5ff")).rotation.x = PI/2
		var lens := BoxMesh.new()
		lens.size = Vector3(0.327,0.019,0.016)
		part(self,lens,Vector3(side*0.635,0.166,-1.964),Color("dcf5ff")).rotation.y = -side*0.22
	for tint in [Color("fe2020"),Color("dcf5ff")]:
		materials[tint].emission_enabled = true
		materials[tint].emission = tint
		materials[tint].emission_energy_multiplier = 1.25
	add_child(brake_lights)
	var red := Color("ff1908")
	for side in [-1,1]:
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.33,0.044,0.018)
		part(brake_lights,lamp,Vector3(side*0.636,0.153,1.975),red).rotation.y = side*0.2
	materials[red].emission_enabled = true
	materials[red].emission = red
	materials[red].emission_energy_multiplier = 2.0
	brake_lights.hide()
	_lights(-2.0)

func _trim(plate_y: float, rear_z: float, nose_z: float) -> void:
	var shade := MeshInstance3D.new()
	var patch := PlaneMesh.new()
	patch.size = Vector2(2.75,5.85)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://vehicles/GroundShade.gdshader")
	patch.material = shader
	shade.mesh = patch
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position.y = -0.55
	add_child(shade)
	var plate := Label3D.new()
	plate.text = "KJU  417M" if paint==PAINT else ("KXA  %03dR" % (100+paint.to_rgba32()%899))
	plate.font_size = 56
	plate.pixel_size = 0.00165
	plate.outline_size = 0
	plate.modulate = Color("121718")
	plate.position = Vector3(0,plate_y,rear_z)
	plate.visibility_range_end = 16
	add_child(plate)
	var front := plate.duplicate() as Label3D
	front.position = Vector3(0,-0.119,nose_z)
	front.rotation.y = PI
	add_child(front)

func _lights(nose: float) -> void:
	add_child(scars)
	for side in [-1,1]:
		var beam := SpotLight3D.new()
		beam.position = Vector3(side*0.61,0.15,nose)
		beam.rotation_degrees = Vector3(-6,-side*6,0)
		beam.spot_range = 35
		beam.spot_angle = 28
		beam.spot_attenuation = 0.55
		beam.light_energy = 6
		beam.light_color = Color("dbf5ff")
		add_child(beam)
		beams.append(beam)
		for j in 3:
			var scratch := BoxMesh.new()
			scratch.size = Vector3(0.035,0.035,0.75)
			part(scars,scratch,Vector3(side*0.89,0.14-j*0.08,-0.6+j*0.12),ALLOY).rotation.x = -0.24
	var broken := BoxMesh.new()
	broken.size = Vector3(0.39,0.21,0.06)
	part(scars,broken,Vector3(-0.64,0.1,nose+0.009),DARK)
	scars.hide()

func condition(damage: int, striped: bool) -> void:
	enamel.set_shader_parameter("striped",striped)
	scars.visible = damage >= 45
	beams[0].visible = damage < 45
	beams[1].light_energy = 3 if damage>=80 else 6


func _aero(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return part(kit,Coachwork.rounded(size,0.025),at,tint)

func style(build: Array, model: int, livery := 0, remote := false) -> void:
	enamel.set_shader_parameter("livery",livery)
	var shade := paint if build[0]==0 else Color(Workshop.COLORS[build[0]])
	for finish in [enamel,glass]:
		finish.set_shader_parameter("paint",shade)
	if materials.has(paint):
		materials[paint].albedo_color = shade
	if kit:
		kit.free()
	kit = Node3D.new()
	add_child(kit)
	var end := 1.95 if model==1 else 2.12
	var wide: bool = build[2]==2
	if build[2]:
		var lip := 1.99 if wide else 1.83
		_aero(Vector3(0,-0.333,-end),Vector3(lip,0.075,0.39),DARK)
		_aero(Vector3(0,-0.315,end),Vector3(lip,0.105,0.27),DARK)
		for i in range(-3,4):
			_aero(Vector3(i*0.2,-0.34,end+0.06),Vector3(0.032,0.15,0.32),DARK).rotation.x = -0.17
		for s in [-1,1]:
			_aero(Vector3(s*0.91,-0.283,0),Vector3(0.155,0.15,1.83),paint)
			_aero(Vector3(s*0.935,-0.36,0),Vector3(0.19,0.045,1.95),DARK)
			if wide:
				for z in [-1.25,1.25]:
					for j in 24:
						var a := (j+0.5)*PI/24
						var arch := BoxMesh.new()
						arch.size = Vector3(0.16,0.091,0.061)
						part(kit,arch,Vector3(s*0.916,-0.302+0.411*sin(a),z+0.411*cos(a)),paint).rotation.x = -a-PI/2
				_aero(Vector3(s*0.88,-0.168,-end),Vector3(0.22,0.052,0.47),DARK).rotation.x = 0.28
		Visual.combine(kit)
	if build[4]:
		var color := Color(Workshop.LIGHTS[build[4]])
		var pool := MeshInstance3D.new()
		var patch := PlaneMesh.new()
		patch.size = Vector2(3.6,5.8)
		var spill := ShaderMaterial.new()
		spill.shader = preload("res://vehicles/Glow.gdshader")
		spill.set_shader_parameter("tint",color)
		spill.render_priority = 2
		patch.material = spill
		pool.mesh = patch
		pool.position.y = -0.54
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit.add_child(pool)
		for s in [-1,1]:
			var tube := _aero(Vector3(s*0.912,-0.386,0),Vector3(0.055,0.035,1.72),color)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = color
			tube.material_override = mat
			if remote:
				continue
			var glow := OmniLight3D.new()
			glow.position = Vector3(s*0.81,-0.46,0)
			glow.light_color = color
			glow.omni_range = 1.6
			glow.light_energy = 1.8
			kit.add_child(glow)

func make_wheel(ray: RayCast3D, radius: float, rim := 0) -> void:
	var hub := ray.get_node_or_null("Hub")
	if not hub:
		hub = Node3D.new()
		hub.name = "Hub"
		ray.add_child(hub)
	elif hub.get_meta("rim",0)==rim:
		return
	else:
		hub.get_node("Wheel").free()
	hub.set_meta("rim",rim)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	hub.add_child(wheel)
	var metal: Color = [ALLOY,Color("d29649"),Color("384052"),Color("fff5d8")][rim]
	var ring := 0.67 if rim==0 else 0.79
	for data in [[radius,0.26,DARK],[radius*ring,0.27,metal],[radius*(ring-0.074),0.28,DARK],[radius*0.21,0.305,metal]]:
		var disc := CylinderMesh.new()
		disc.top_radius = data[0]
		disc.bottom_radius = data[0]
		disc.height = data[1]
		disc.radial_segments = 32
		part(wheel, disc, Vector3.ZERO, data[2]).rotation.z = PI/2
	var pairs: int = [5,3,10,4][rim]
	for i in pairs:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.294,[0.022,0.052,0.015,0.073][rim],radius*2*(ring-0.045))
		part(wheel, spoke, Vector3.ZERO, metal).rotation.x = i * PI/pairs
	for i in 5:
		var nut := CylinderMesh.new()
		nut.top_radius = 0.011
		nut.bottom_radius = 0.011
		nut.height = 0.31
		nut.radial_segments = 6
		var a := TAU*i/5
		part(wheel,nut,Vector3(0,0.044*cos(a),0.044*sin(a)),DARK).rotation.z = PI/2
	Visual.combine(wheel)
