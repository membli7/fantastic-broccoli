extends Node3D

const Visual = preload("res://core/RigidVisual.gd")

const PAINT := Color("e54626")
const DARK := Color("161f29")
const GLASS := Color("26475c")
const IVORY := Color("ffe8b5")
const ALLOY := Color("abbcc2")
var materials := {}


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
	panel(Vector3.ZERO, Vector3(1.73,0.58,3.86), PAINT)
	panel(Vector3(0,-0.22,0), Vector3(1.76,0.15,3.96), DARK)
	panel(Vector3(0,0.56,0.4), Vector3(1.53,0.56,2.13), GLASS)
	panel(Vector3(0,0.55,-0.8), Vector3(1.52,0.69,0.07), GLASS).rotation.x = 0.53
	panel(Vector3(0,0.55,1.59), Vector3(1.54,0.68,0.07), GLASS).rotation.x = -0.42
	panel(Vector3(0,0.86,0.39), Vector3(1.59,0.09,2.21), IVORY)
	panel(Vector3(0,0.84,1.54), Vector3(1.65,0.07,0.25), DARK)
	panel(Vector3(0,0.08,-1.94), Vector3(0.87,0.22,0.05), DARK)
	panel(Vector3(0,0.02,1.94), Vector3(0.53,0.14,0.04), Color("ffb520"))
	for s in [-1,1]:
		panel(Vector3(s*0.77,0.56,-0.8), Vector3(0.085,0.68,0.1), PAINT).rotation.x = 0.53
		panel(Vector3(s*0.77,0.56,1.58), Vector3(0.09,0.66,0.16), PAINT).rotation.x = -0.42
		panel(Vector3(s*0.77,0.56,0.31), Vector3(0.055,0.55,0.1), DARK)
		panel(Vector3(s*0.9,0.34,-0.72), Vector3(0.21,0.12,0.16), DARK)
		panel(Vector3(s*0.64,0.1,-1.94), Vector3(0.37,0.19,0.05), IVORY)
		panel(Vector3(s*0.68,0.12,1.94), Vector3(0.3,0.21,0.06), Color("a20d22"))
		panel(Vector3(s*0.87,0.04,0), Vector3(0.02,0.07,3.83), IVORY)
		for z in [0.12,1.2]:
			panel(Vector3(s*0.875,0.19,z), Vector3(0.04,0.05,0.21), DARK)
	Visual.combine(self)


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
