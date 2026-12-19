extends "res://vehicles/Bodywork.gd"

var pickup := false

func _ready() -> void:
	paint = Color("137983" if pickup else "944ce5")
	glass.shader = preload("res://vehicles/Glass.gdshader")
	enamel.shader = preload("res://vehicles/Enamel.gdshader")
	for finish in [glass,enamel]:
		finish.set_shader_parameter("paint",paint)
		finish.set_shader_parameter("coupe",true)
	var roof := 0.97 if pickup else 0.605
	var back := 0.37 if pickup else 1.52
	var rise := 0.40 if pickup else 0.21
	skin([[-0.31,0.81,-2.05,2.06,0.13],[-0.2,0.906,-2.15,2.12,0.17],
		[0.08,0.918,-2.145,2.11,0.18],[rise,0.867,-1.96,2.07,0.16],
		[rise+0.03,0.81,-1.42,1.96,0.14]],enamel)
	skin([[rise,0.819,-1.12,back,0.14],[roof,0.68,-0.53,back-(0.08 if pickup else 0.7),0.15]],glass)
	var end := back-(0.08 if pickup else 0.7)
	skin([[roof-0.02,0.70,-0.56,end+0.04,0.17],[roof+0.055,0.634,-0.48,end,0.16],
		[roof+0.068,0.55,-0.39,end-0.08,0.14]],enamel)
	var red := Color("ff253e")
	add_child(brake_lights)
	for s in [-1,1]:
		panel(Vector3(s*0.92,rise,-0.64),Vector3(0.24,0.095,0.16),DARK)
		panel(Vector3(s*0.883,-0.245,0),Vector3(0.11,0.13,1.74),DARK)
		panel(Vector3(s*0.62,0.052,-2.14),Vector3(0.414,0.083,0.06),Color("d4faff"))
		panel(Vector3(s*0.54,0.059,2.115),Vector3(0.56,0.047,0.049),red)
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.56,0.053,0.049)
		part(brake_lights,lamp,Vector3(s*0.54,0.119,2.104),red)
		if pickup:
			panel(Vector3(s*0.815,0.508,1.18),Vector3(0.105,0.2,1.69),paint)
		else:
			panel(Vector3(s*0.59,0.34,1.83),Vector3(0.07,0.22,0.19),DARK)
			for i in 5:
				panel(Vector3(s*0.902,0.01,0.41+i*0.071),Vector3(0.04,0.18,0.035),DARK).rotation.x = 0.38
	if pickup:
		panel(Vector3(0,0.446,1.19),Vector3(1.52,0.035,1.6),DARK)
		panel(Vector3(0,0.51,2.01),Vector3(1.68,0.195,0.086),paint)
	else:
		panel(Vector3(0,0.45,1.83),Vector3(1.83,0.045,0.24),DARK)
		panel(Vector3(0,0.238,-1.59),Vector3(0.62,0.045,0.38),DARK)
	panel(Vector3(0,-0.16,-2.146),Vector3(1.42,0.24,0.08),DARK)
	panel(Vector3(0,-0.24,2.095),Vector3(1.62,0.15,0.09),DARK)
	panel(Vector3(0,-0.081,2.137),Vector3(0.5,0.127,0.018),Color("ffd663"))
	panel(Vector3(0,-0.119,-2.19),Vector3(0.5,0.127,0.018),IVORY)
	materials[red].emission_enabled = true
	materials[red].emission = red
	_trim(-0.081,2.15,-2.202)
	_lights(-2.2)
	brake_lights.hide()
