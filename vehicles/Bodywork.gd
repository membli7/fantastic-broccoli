extends Node3D

const Visual = preload("res://core/RigidVisual.gd")

const Coachwork = preload("res://core/Coachwork.gd")
const PAINT := Color("c4381e")
const DARK := Color("161f29")
const GLASS := Color("102638")
const IVORY := Color("ffe8b5")
const ALLOY := Color("abbcc2")
var materials := {}
var brake_lights := Node3D.new()
var beams: Array[SpotLight3D] = []
var trim := Node3D.new()
var scars := Node3D.new()
var paint := PAINT
var glass := ShaderMaterial.new()


func part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.32 if color == GLASS else 0.62
		materials[color] = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = materials[color]
	parent.add_child(visual)
	visual.position = at
	return visual


func panel(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(self, mesh, at, color)


func shell(at: Vector3, size: Vector3, tint: Color, radius: float, tilt := 0.0) -> void:
	var piece := part(self,Coachwork.rounded(size,radius),at,tint)
	piece.rotation.x = tilt
	if tint == GLASS:
		piece.material_override = glass
		return
	var finish: StandardMaterial3D = materials[tint]
	finish.roughness = 0.24
	finish.metallic = 0.32
	finish.clearcoat_enabled = true
	finish.clearcoat = 0.85

func _ready() -> void:
	glass.shader = preload("res://vehicles/Glass.gdshader")
	panel(Vector3(0,-0.09,0), Vector3(1.69,0.26,3.82), DARK)
	panel(Vector3(0,-0.22,0), Vector3(1.71,0.13,3.86), DARK)
	panel(Vector3(0,0.53,0.4), Vector3(1.41,0.48,2.13), DARK)
	panel(Vector3(0,0.805,1.69),Vector3(0.54,0.026,0.022),Color("bc2330"))
	panel(Vector3(0,0.37,1.737),Vector3(0.54,0.021,0.025),DARK).rotation.z = -0.08
	panel(Vector3(0,0.81,1.53),Vector3(1.5,0.06,0.25),DARK)
	panel(Vector3(0,0.84,1.54), Vector3(1.65,0.07,0.25), DARK)
	panel(Vector3(0,0.08,-1.94), Vector3(0.87,0.22,0.05), DARK)
	panel(Vector3(0,0.03,1.94),Vector3(0.59,0.19,0.045),DARK)
	panel(Vector3(0,0.03,1.97),Vector3(0.52,0.125,0.018),Color("ffbd34"))
	panel(Vector3(0,0.19,1.94),Vector3(0.105,0.065,0.026),ALLOY)
	for row in 4:
		panel(Vector3(0,0.01+row*0.047,-1.974),Vector3(0.8,0.01,0.015),ALLOY)
	for s in [-1,1]:
		panel(Vector3(s*0.77,0.56,-0.8), Vector3(0.085,0.68,0.1), paint).rotation.x = 0.53
		panel(Vector3(s*0.77,0.56,1.58), Vector3(0.09,0.66,0.16), paint).rotation.x = -0.42
		panel(Vector3(s*0.77,0.56,0.31), Vector3(0.055,0.55,0.1), DARK)
		panel(Vector3(s*0.9,0.34,-0.72), Vector3(0.21,0.12,0.16), DARK)
		panel(Vector3(s*0.64,0.1,-1.94), Vector3(0.37,0.19,0.05), IVORY)
		panel(Vector3(s*0.68,0.12,1.94), Vector3(0.3,0.21,0.06), Color("a20d22"))
		panel(Vector3(s*0.87,0.04,0), Vector3(0.02,0.032,3.45), DARK)
		for z in [0.12,1.2]:
			panel(Vector3(s*0.888,0.19,z), Vector3(0.04,0.05,0.21), DARK)
		panel(Vector3(s*0.881,0.05,0.25),Vector3(0.01,0.48,0.012),DARK)
		for z in [-1.25,1.25]:
			for j in 10:
				var a := (j+0.5)*PI/10
				panel(Vector3(s*0.884,-0.29+0.385*sin(a),z+0.385*cos(a)),Vector3(0.04,0.059,0.135),DARK).rotation.x = -a-PI/2
	Visual.combine(self)
	shell(Vector3(0,0.025,0),Vector3(1.758,0.57,3.87),paint,0.136)
	shell(Vector3(0,-0.19,0),Vector3(1.762,0.19,3.975),DARK,0.08)
	shell(Vector3(0,0.54,0.39),Vector3(1.55,0.575,2.2),GLASS,0.1)
	shell(Vector3(0,0.55,-0.8),Vector3(1.53,0.69,0.075),GLASS,0.035,0.53)
	shell(Vector3(0,0.55,1.59),Vector3(1.54,0.68,0.07),GLASS,0.034,-0.42)
	shell(Vector3(0,0.855,0.39),Vector3(1.58,0.095,2.21),paint,0.045)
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
	plate.text = "KJU  417M"
	plate.font_size = 56
	plate.pixel_size = 0.00165
	plate.outline_size = 0
	plate.modulate = Color("121718")
	plate.position = Vector3(0,0.03,1.982)
	plate.visibility_range_end = 16
	add_child(plate)
	for side in [-1,1]:
		for j in 2:
			var led := BoxMesh.new()
			led.size = Vector3(0.266,0.029,0.014)
			part(self,led,Vector3(side*0.68,0.16-j*0.074,1.974),Color("fe2020"))
		var lens := BoxMesh.new()
		lens.size = Vector3(0.31,0.105,0.014)
		part(self,lens,Vector3(side*0.64,0.1,-1.972),Color("dcf5ff"))
	for tint in [Color("fe2020"),Color("dcf5ff")]:
		materials[tint].emission_enabled = true
		materials[tint].emission = tint
		materials[tint].emission_energy_multiplier = 1.25
	add_child(brake_lights)
	var red := Color("ff1908")
	for side in [-1,1]:
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.3,0.22,0.02)
		part(brake_lights,lamp,Vector3(side*0.68,0.12,1.98),red)
	materials[red].emission_enabled = true
	materials[red].emission = red
	materials[red].emission_energy_multiplier = 2.0
	brake_lights.hide()
	add_child(trim)
	add_child(scars)
	for side in [-1,1]:
		var beam := SpotLight3D.new()
		beam.position = Vector3(side*0.61,0.15,-2)
		beam.rotation_degrees = Vector3(-6,-side*6,0)
		beam.spot_range = 35
		beam.spot_angle = 28
		beam.spot_attenuation = 0.55
		beam.light_energy = 6
		beam.light_color = Color("dbf5ff")
		add_child(beam)
		beams.append(beam)
		var stripe := BoxMesh.new()
		stripe.size = Vector3(0.16,0.02,1.94)
		part(trim,stripe,Vector3(side*0.16,0.91,0.4),Color("22e8d0"))
		for j in 3:
			var scratch := BoxMesh.new()
			scratch.size = Vector3(0.035,0.035,0.75)
			part(scars,scratch,Vector3(side*0.89,0.14-j*0.08,-0.6+j*0.12),ALLOY).rotation.x = -0.24
	var broken := BoxMesh.new()
	broken.size = Vector3(0.39,0.21,0.06)
	part(scars,broken,Vector3(-0.64,0.1,-1.98),DARK)
	trim.hide()
	scars.hide()

func condition(damage: int, striped: bool) -> void:
	trim.visible = striped
	scars.visible = damage >= 45
	beams[0].visible = damage < 45
	beams[1].light_energy = 3 if damage>=80 else 6


func make_wheel(ray: RayCast3D, radius: float) -> void:
	var hub := Node3D.new()
	hub.name = "Hub"
	ray.add_child(hub)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	hub.add_child(wheel)
	for data in [[radius,0.26,DARK],[radius*0.67,0.27,ALLOY],[radius*0.4,0.28,DARK]]:
		var disc := CylinderMesh.new()
		disc.top_radius = data[0]
		disc.bottom_radius = data[0]
		disc.height = data[1]
		disc.radial_segments = 20
		part(wheel, disc, Vector3.ZERO, data[2]).rotation.z = PI/2
	for i in 5:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.292,0.028,0.37)
		part(wheel, spoke, Vector3.ZERO, ALLOY).rotation.x = i * PI/5
	Visual.combine(wheel)
