extends Node3D

# One rig for gameplay, the wardrobe preview and remote runners. Each moving
# limb is batched once, leaving five meshes regardless of the outfit.
const Visual = preload("res://core/RigidVisual.gd")
const Coachwork = preload("res://core/Coachwork.gd")
const PATH := "user://driver-look.cfg"
const FIELDS := ["Cut","Jacket colour","Headwear","Bottoms","Trainers","Skin tone"]
const OPTIONS := [
	["Relay tee","Track jacket","Pit vest","Racing suit"],
	["Mango","Jade","Cobalt","Cherry","Orchid","Ice","Onyx","Lime"],
	["Cap","Curls","Beanie","Race helmet"],
	["Navy shorts","Charcoal","Sand","Indigo"],
	["Pearl","Charcoal","Jacket colour","Coral"],
	["Umber","Ebony","Chestnut","Copper","Honey","Sand"]
]
const COUNT := 4*8*4*4*4*6
const INK := Color("152338")
const WHITE := Color("f4f6ed")
const DARK := Color("141821")
const COLOURS := ["ff9222","11c19f","3074ff","e6234b","ae54ea","bedfe8","242c3c","bbe932"]
const SKIN := ["784129","482820","60352a","aa6243","cd895f","eeb990"]
var code := -1
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var swing := 0.0

static func read_style(path := PATH) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK:
		return 0
	var value = cfg.get_value("driver","style_v1",0)
	return value if value is int and value>=0 and value<COUNT else 0

static func save_style(value: int,path := PATH) -> Error:
	if value<0 or value>=COUNT:
		return ERR_INVALID_PARAMETER
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path) and cfg.load(path)!=OK:
		return ERR_FILE_CORRUPT
	cfg.set_value("driver","style_v1",value)
	return cfg.save(path)

# Mixed radix keeps the same numeric style across network and config.
static func unpack(value: int) -> Array[int]:
	var indices: Array[int] = []
	for choices in OPTIONS:
		indices.append(value%choices.size())
		value = value/choices.size()
	return indices

static func pack(indices: Array[int]) -> int:
	var value := 0
	for i in range(OPTIONS.size()-1,-1,-1):
		value = value*OPTIONS[i].size()+indices[i]
	return value

func pose(angle: float) -> void:
	swing = angle
	for i in 2:
		legs[i].rotation.x = swing if i==0 else -swing
		arms[i].rotation.x = -legs[i].rotation.x*0.85

func dress(value: int) -> void:
	if value==code or value<0 or value>=COUNT:
		return
	code = value
	for part in get_children():
		part.free()
	legs.clear()
	arms.clear()
	var look := unpack(code)
	var top := Color(COLOURS[look[1]])
	var trim := DARK if look[1] in [0,5,7] else WHITE
	var pants: Color = [INK,Color("363840"),Color("bd9b68"),Color("314d82")][look[3]]
	var shoes: Color = [WHITE,DARK,top,Color("ff5153")][look[4]]
	var skin := Color(SKIN[look[5]])
	var cut := look[0]
	_part(self,Vector3(0,1.15,0),Vector3(0.45,0.53,0.29),top)
	_part(self,Vector3(0,0.9,0),Vector3(0.44,0.17,0.29),pants)
	_part(self,Vector3(0,1.42,0),Vector3(0.17,0.14,0.18),skin)
	_part(self,Vector3(0,1.395,0),Vector3(0.24,0.06,0.23),trim)
	if cut==0:
		_part(self,Vector3(0,1.31,0),Vector3(0.46,0.075,0.30),WHITE)
	elif cut==2:
		for y in [1.06,1.26]:
			_part(self,Vector3(0,y,0),Vector3(0.465,0.042,0.305),WHITE)
	else:
		_part(self,Vector3(0,1.17,-0.146),Vector3(0.021,0.43,0.014),trim)
		_part(self,Vector3(0,0.97,0),Vector3(0.46,0.075,0.30),DARK)
		for side in [-1,1]:
			_part(self,Vector3(side*0.155,1.2,0),Vector3(0.042,0.37,0.30),trim).rotation.z = -side*0.23
	if cut==3:
		_part(self,Vector3(0,1.20,0.141),Vector3(0.24,0.215,0.027),WHITE)
		for x in [-0.05,0.05]:
			_part(self,Vector3(x,1.2,0.158),Vector3(0.037,0.155,0.014),DARK).rotation.z = -0.15
	_head(look[2],skin,top,trim)
	for side in [-1,1]:
		var leg := Node3D.new()
		add_child(leg)
		legs.append(leg)
		leg.position = Vector3(side*0.113,0.84,0)
		_part(leg,Vector3(0,-0.2,0),Vector3(0.2,0.42,0.26),pants)
		_part(leg,Vector3(0,-0.55,0),Vector3(0.16,0.36,0.18),skin if look[3]==0 else pants)
		if cut==3:
			_part(leg,Vector3(side*0.095,-0.21,0),Vector3(0.02,0.31,0.055),top)
		_part(leg,Vector3(0,-0.757,-0.05),Vector3(0.19,0.125,0.32),shoes)
		_part(leg,Vector3(0,-0.815,-0.05),Vector3(0.195,0.045,0.325),WHITE)
		var arm := Node3D.new()
		add_child(arm)
		arms.append(arm)
		arm.position = Vector3(side*0.282,1.35,0)
		_part(arm,Vector3(0,-0.09,0),Vector3(0.17,0.32,0.215),DARK if cut==2 else top)
		_part(arm,Vector3(0,-0.36,0),Vector3(0.14,0.30,0.16),skin if cut==0 else (DARK if cut==2 else top))
		_part(arm,Vector3(0,-0.52,-0.01),Vector3(0.134,0.15,0.145),DARK if cut==3 else skin)
		_part(arm,Vector3(0,-0.18,0),Vector3(0.176,0.045,0.22),trim)
		Visual.combine(leg)
		Visual.combine(arm)
	Visual.combine(self)
	pose(swing)

func _head(hat: int,skin: Color,top: Color,trim: Color) -> void:
	if hat==3:
		_part(self,Vector3(0,1.60,0),Vector3(0.36,0.38,0.39),top)
		_part(self,Vector3(0,1.61,-0.105),Vector3(0.368,0.147,0.23),Color("0a1f36"))
		_part(self,Vector3(0,1.65,-0.218),Vector3(0.235,0.015,0.012),Color("61cadd"))
		_part(self,Vector3(0,1.49,-0.117),Vector3(0.31,0.084,0.18),trim)
		_part(self,Vector3(0,1.61,0.01),Vector3(0.085,0.385,0.39),trim)
		return
	_part(self,Vector3(0,1.56,0),Vector3(0.286,0.305,0.277),skin)
	_part(self,Vector3(0,1.545,-0.139),Vector3(0.048,0.049,0.035),skin.lightened(0.06))
	_part(self,Vector3(0,1.487,-0.139),Vector3(0.071,0.012,0.01),skin.darkened(0.4))
	for side in [-1,1]:
		_part(self,Vector3(side*0.142,1.55,0),Vector3(0.044,0.078,0.048),skin)
		_part(self,Vector3(side*0.059,1.58,-0.138),Vector3(0.023,0.026,0.016),DARK)
		_part(self,Vector3(side*0.06,1.614,-0.137),Vector3(0.059,0.012,0.017),DARK)
	_part(self,Vector3(0,1.64,0.068),Vector3(0.294,0.219,0.175),DARK)
	match hat:
		0:
			_part(self,Vector3(0,1.71,0),Vector3(0.318,0.143,0.306),INK)
			_part(self,Vector3(0,1.66,-0.174),Vector3(0.309,0.03,0.15),top)
		1:
			for x in [-1,0,1]:
				for z in [-1,0,1]:
					_part(self,Vector3(x*0.093,1.728-absf(x)*0.025,z*0.087),Vector3(0.141,0.139,0.143),DARK)
		2:
			_part(self,Vector3(0,1.71,0),Vector3(0.305,0.175,0.299),top)
			_part(self,Vector3(0,1.666,0),Vector3(0.331,0.074,0.316),trim)

func _part(parent: Node3D,at: Vector3,dimensions: Vector3,tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = Coachwork.rounded(dimensions,0.085)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.material_override = material
	parent.add_child(part)
	part.position = at
	return part
