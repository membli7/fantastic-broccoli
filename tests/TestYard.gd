@tool
extends Node3D

# All dimensions in metres. Painted markings have no physics bodies.
const INK := Color("182835")
const ROAD := Color("455361")
const WHITE := Color("f1f0db")
const GOLD := Color("ffb329")
const TEAL := Color("137978")
const CEMENT := Color("7c8c90")
var materials := {}


func box(id: String, pos: Vector3, size: Vector3, tint: Color, solid := false) -> Node3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.92
		materials[tint] = mat
	visual.material_override = materials[tint]
	var item: Node3D = visual
	if solid:
		item = StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		item.add_child(collision)
		item.add_child(visual)
	else:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.name = id
	item.position = pos
	add_child(item, true)
	return item


func paint(x: float, z: float, width: float, depth: float, color := WHITE) -> void:
	box("Paint", Vector3(x, 0.008, z), Vector3(width, 0.012, depth), color)


func stencil(words: String, pos: Vector3, height: float, flat := true) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = height / 72.0
	label.position = pos
	label.modulate = WHITE
	if flat:
		label.rotation_degrees.x = -90
	add_child(label)


func _ready() -> void:
	box("Ground", Vector3(0, -0.3, 0), Vector3(48, 0.6, 32), ROAD, true)
	for side in [-1, 1]:
		var x: float = side * 23.75
		var z: float = side * 15.75
		box("North" if side < 0 else "South", Vector3(0, 0.6, z), Vector3(48, 1.2, 0.5), TEAL, true)
		box("West" if side < 0 else "East", Vector3(x, 0.6, 0), Vector3(0.5, 1.2, 31), TEAL, true)
		for i in range(24):
			box("Cap", Vector3(2*i-23, 1.2, z), Vector3(2, 0.04, 0.5), WHITE if i%2 else INK)
		for i in range(16):
			box("Cap", Vector3(x, 1.2, 2*i-15), Vector3(0.5, 0.04, 2), WHITE if i%2 else INK)
		paint(0, side*14.5, 45, 0.12, GOLD)
		paint(side*22.5, 0, 0.12, 29, GOLD)
	# Two 3 m by 6 m bays. Spawn markers sit on the pavement.
	for x in [-14.5, -11.5, -8.5]:
		paint(x, -10, 0.14, 6)
	paint(-11.5, -13, 6, 0.14)
	for x in [-13, -10]:
		box("Stop", Vector3(x, 0.09, -12.55), Vector3(1.8, 0.18, 0.3), GOLD, true)
		stencil("01" if x == -13 else "02", Vector3(x, 0.03, -10), 1.1)
	box("Sign", Vector3(-11.5, 2.1, -15.75), Vector3(18, 2.5, 0.4), INK, true)
	stencil("JUNCTION   /   ESTATE      01", Vector3(-11.5, 2.1, -15.53), 1.02, false)
	# The top face rises 2 m over 10 m. Offset the centre along its normal
	# so the toe meets the road at z=2 without a vertical lip.
	var angle := atan(0.2)
	var normal := Vector3.UP.rotated(Vector3.RIGHT, angle)
	var ramp := box("Ramp", Vector3(10, 1, -3) - normal, Vector3(6, 2, sqrt(104)), CEMENT, true)
	ramp.rotation.x = angle
	box("Landing", Vector3(10, 1, -10), Vector3(6, 2, 4), CEMENT, true)
	for side in [-1, 1]:
		var stripe := box("Edge", Vector3(10 + side*2.8, 1, -3) + normal*0.015, Vector3(0.18, 0.02, 10.18), GOLD)
		stripe.rotation.x = angle
		for z in [4, 5.4, 6.8]:
			var arrow := box("Chevron", Vector3(10+side*0.82, 0.01, z), Vector3(2, 0.012, 0.32), GOLD)
			arrow.rotation.y = -side*0.55
	# A 3 m passage between the divider and the west wall.
	box("Divider", Vector3(-20.25, 0.6, 4), Vector3(0.5, 1.2, 8), INK, true)
	for i in range(8):
		box("Hazard", Vector3(-20.25, 1.21, 0.5+i), Vector3(0.5, 0.03, 1), GOLD if i%2 else INK)
	for x in range(-18, 20, 3):
		paint(x, 10, 1.5, 0.14)
	for i in range(11):
		paint(-3, -12+i, 1 if i%5 == 0 else 0.5, 0.1, GOLD)
	stencil("10 M", Vector3(-3, 0.03, -0.8), 0.65)
