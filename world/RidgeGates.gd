extends Node3D

const Sprint = preload("res://activities/RidgeSprint.gd")
const MINT := Color("4bf8cb")
const GOLD := Color("ffbd52")
const INK := Color("102032")
var facing := 0
var labels: Array[Label3D] = []

func _ready() -> void:
	hide()
	for i in 3:
		var gate := Node3D.new()
		add_child(gate)
		gate.position = Vector3(Sprint.A1,0,-Sprint.SOUTH-i*200)
		var tint := GOLD if i==1 else MINT
		for side in [-1,1]:
			_bar(gate,Vector3(side*11.5,3.2,0),Vector3(0.16,6.4,0.2),tint)
			for j in 3:
				_bar(gate,Vector3(side*10.7,0.04,3*j),Vector3(0.6,0.015,1.6),tint)
				_bar(gate,Vector3(side*10.7,0.04,-3*(j+1)),Vector3(0.6,0.015,1.6),tint)
		_bar(gate,Vector3(0,6.4,0),Vector3(23,0.11,0.2),tint)
		_bar(gate,Vector3(0,6.4,0),Vector3(8,1.1,0.25),INK)
		for j in 40:
			_bar(gate,Vector3(j*0.5-9.75,0.048,0),Vector3(0.5,0.012,0.5),tint if j%2 else INK)
		# One unlit mesh per gate. No extra light, physics or shadow passes.
		preload("res://core/RigidVisual.gd").combine(gate,230)
		var frame: MeshInstance3D = gate.get_child(0)
		frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.mesh.surface_get_material(0).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var label := Label3D.new()
		gate.add_child(label)
		label.position.y = 6.4
		label.font_size = 52
		label.pixel_size = 0.014
		label.modulate = tint
		label.visibility_range_end = 220
		label.layers = 2
		labels.append(label)

func orient(northbound: bool) -> void:
	var next := 1 if northbound else -1
	if facing==next:
		return
	facing = next
	for i in 3:
		var label := labels[i]
		label.position.z = 0.15 if northbound else -0.15
		label.rotation.y = 0.0 if northbound else PI
		label.text = "SPLIT   /   200" if i==1 else ("RIDGE   /   400" if (i==0)==northbound else "FINISH")

func _bar(parent: Node3D,at: Vector3,dimensions: Vector3,color: Color) -> void:
	var bar := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	bar.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	bar.material_override = material
	bar.position = at
	parent.add_child(bar)
