extends Node3D

const Visual = preload("res://core/RigidVisual.gd")

const PAINT := Color("e54626")
const DARK := Color("161f29")
const GLASS := Color("26475c")
const IVORY := Color("ffe8b5")
const ALLOY := Color("abbcc2")
var materials := {}
var brake_lights := Node3D.new()
var beams: Array[SpotLight3D] = []
var trim := Node3D.new()
var scars := Node3D.new()
var paint := PAINT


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


func _ready() -> void:
	panel(Vector3.ZERO, Vector3(1.73,0.58,3.86), paint)
	panel(Vector3(0,-0.22,0), Vector3(1.76,0.15,3.96), DARK)
	panel(Vector3(0,0.56,0.4), Vector3(1.53,0.56,2.13), GLASS)
	panel(Vector3(0,0.55,-0.8), Vector3(1.52,0.69,0.07), GLASS).rotation.x = 0.53
	panel(Vector3(0,0.55,1.59), Vector3(1.54,0.68,0.07), GLASS).rotation.x = -0.42
	panel(Vector3(0,0.86,0.39), Vector3(1.59,0.09,2.21), IVORY)
	panel(Vector3(0,0.84,1.54), Vector3(1.65,0.07,0.25), DARK)
	panel(Vector3(0,0.08,-1.94), Vector3(0.87,0.22,0.05), DARK)
	panel(Vector3(0,0.02,1.94), Vector3(0.53,0.14,0.04), Color("ffb520"))
	for s in [-1,1]:
		panel(Vector3(s*0.77,0.56,-0.8), Vector3(0.085,0.68,0.1), paint).rotation.x = 0.53
		panel(Vector3(s*0.77,0.56,1.58), Vector3(0.09,0.66,0.16), paint).rotation.x = -0.42
		panel(Vector3(s*0.77,0.56,0.31), Vector3(0.055,0.55,0.1), DARK)
		panel(Vector3(s*0.9,0.34,-0.72), Vector3(0.21,0.12,0.16), DARK)
		panel(Vector3(s*0.64,0.1,-1.94), Vector3(0.37,0.19,0.05), IVORY)
		panel(Vector3(s*0.68,0.12,1.94), Vector3(0.3,0.21,0.06), Color("a20d22"))
		panel(Vector3(s*0.87,0.04,0), Vector3(0.02,0.07,3.83), IVORY)
		for z in [0.12,1.2]:
			panel(Vector3(s*0.875,0.19,z), Vector3(0.04,0.05,0.21), DARK)
	Visual.combine(self)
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
	for i in 3:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.29,0.04,0.35)
		part(wheel, spoke, Vector3.ZERO, ALLOY).rotation.x = i * PI/3
	Visual.combine(wheel)
