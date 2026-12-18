extends "res://vehicles/Bodywork.gd"

# A80 coupe on the shared suspension and chassis.
const TAIL := Color("ee2132")
const BEAM := Color("cceeff")
const STOP := Color("ff3626")

func _round(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return part(self,Coachwork.rounded(size,0.11),at,tint)

func _disc(parent: Node3D, at: Vector3, radius: float, tint: Color, depth := 0.016) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = depth
	disc.radial_segments = 32
	part(parent,disc,at,tint).rotation.x = PI/2

func _ready() -> void:
	paint = Color("ff681c")
	glass.shader = preload("res://vehicles/Glass.gdshader")
	enamel.shader = preload("res://vehicles/Enamel.gdshader")
	for finish in [glass,enamel]:
		finish.set_shader_parameter("paint",paint)
		finish.set_shader_parameter("coupe",true)
	# Front lip, intercooler, plate recess and rear diffuser.
	panel(Vector3(0,-0.16,0),Vector3(1.25,0.24,3.9),DARK)
	_round(Vector3(0,-0.35,-2.04),Vector3(1.68,0.055,0.32),DARK)
	_round(Vector3(0,-0.18,-2.17),Vector3(1.04,0.30,0.08),DARK)
	for j in 6:
		panel(Vector3(0,-0.282+j*0.033,-2.213),Vector3(0.85,0.011,0.01),Color("526270"))
	panel(Vector3(0,-0.119,-2.22),Vector3(0.48,0.116,0.025),IVORY)
	_round(Vector3(0,-0.10,2.114),Vector3(0.68,0.22,0.07),DARK)
	panel(Vector3(0,-0.10,2.154),Vector3(0.5,0.124,0.018),Color("ffc635"))
	_round(Vector3(0,-0.297,2.046),Vector3(1.47,0.12,0.172),DARK)
	_disc(self,Vector3(-0.566,-0.29,2.127),0.093,ALLOY,0.14)
	_disc(self,Vector3(-0.566,-0.29,2.199),0.077,Color("090e16"))
	# High rear wing, flared sills and single doors.
	_round(Vector3(0,0.70,1.91),Vector3(1.65,0.079,0.29),paint).rotation.x = 0.09
	for side in [-1,1]:
		_round(Vector3(side*0.747,0.50,1.82),Vector3(0.109,0.45,0.27),paint).rotation.x = 0.32
		_round(Vector3(side*0.87,-0.287,0),Vector3(0.102,0.122,1.84),paint)
		_round(Vector3(side*0.891,0.14,0.44),Vector3(0.032,0.035,0.17),DARK)
		_round(Vector3(side*0.891,-0.14,0.74),Vector3(0.032,0.175,0.20),DARK).rotation.x = 0.32
		panel(Vector3(side*0.84,0.34,-0.49),Vector3(0.19,0.055,0.085),DARK)
		_round(Vector3(side*0.96,0.375,-0.49),Vector3(0.224,0.133,0.166),paint)
		_round(Vector3(side*0.96,0.375,-0.412),Vector3(0.16,0.078,0.018),ALLOY)
		_round(Vector3(side*0.666,-0.159,-2.104),Vector3(0.223,0.163,0.082),DARK).rotation.y = -side*0.35
		_round(Vector3(side*0.588,0.067,-2.057),Vector3(0.505,0.178,0.17),GLASS).rotation.y = -side*0.29
		_round(Vector3(side*0.55,0.145,2.044),Vector3(0.562,0.235,0.12),DARK).rotation.y = side*0.14
		for z in [-1.25,1.25]:
			for j in 18:
				var a := (j+0.5)*PI/18
				panel(Vector3(side*0.856,-0.302+0.377*sin(a),z+0.377*cos(a)),Vector3(0.12,0.038,0.072),DARK).rotation.x = -a-PI/2
	Visual.combine(self)
	skin([[-0.33,0.79,-2.12,2.05,0.32],[-0.26,0.865,-2.163,2.11,0.33],
		[-0.07,0.902,-2.17,2.119,0.32],[0.008,0.909,-2.15,2.087,0.30],
		[0.13,0.914,-2.041,2.078,0.31],[0.216,0.898,-1.67,2.074,0.3],
		[0.26,0.859,-1.24,2.058,0.27],[0.293,0.803,-0.808,1.964,0.22],
		[0.315,0.761,-0.706,1.68,0.21]],enamel)
	skin([[0.28,0.826,-0.82,1.72,0.18],[0.352,0.795,-0.70,1.59,0.186],
		[0.61,0.69,-0.281,1.02,0.221],[0.687,0.652,-0.127,0.825,0.227]],glass)
	skin([[0.648,0.685,-0.203,0.931,0.23],[0.703,0.645,-0.12,0.838,0.254],
		[0.744,0.548,0.006,0.725,0.24],[0.752,0.39,0.123,0.597,0.19]],enamel)
	_trim(-0.10,2.17,-2.237)
	add_child(brake_lights)
	for side in [-1,1]:
		for i in 3:
			_disc(self,Vector3(side*(0.442+i*0.146),0.069,-2.198+i*0.040),0.065-i*0.009,BEAM)
		for i in 2:
			var center := Vector3(side*(0.438+i*0.222),0.146,2.116-i*0.031)
			_disc(self,center,0.099,Color("521020"))
			_disc(self,center+Vector3.BACK*0.01,0.085,TAIL)
			_disc(self,center+Vector3.BACK*0.021,0.053,Color("661120"))
			_disc(brake_lights,center+Vector3.BACK*0.032,0.064,STOP)
	_disc(self,Vector3(0,0.154,2.093),0.046,ALLOY)
	var badge := Label3D.new()
	badge.text = "Supra"
	badge.font_size = 48
	badge.pixel_size = 0.0014
	badge.position = Vector3(0.51,-0.073,2.133)
	badge.outline_size = 4
	add_child(badge)
	for tint in [TAIL,STOP,BEAM]:
		materials[tint].emission_enabled = true
		materials[tint].emission = tint
		materials[tint].emission_energy_multiplier = 3.0 if tint==STOP else 1.4
	brake_lights.hide()
	_lights(-2.21)
