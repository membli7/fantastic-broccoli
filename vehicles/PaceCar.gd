extends MeshInstance3D

# A single unlit surface with a luminous belt, faceted canopy and wheel rings.
# No collision, lights, shadows, transparency or simulation.
const ICE := Color("a8faff")
const BLUE := Color("3989ed")
const DEEP := Color("15376f")
const GLASS := Color("1b548f")
const DARK := Color("081c40")

func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	st.set_color(tint)
	for v in [a,b,c,a,c,d]:
		st.add_vertex(v)

func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Nose to tail. Each station specifies depth, shoulder width and roof height.
	var previous := []
	for spec in [[-2.16,0.82,0.67],[-1.92,0.96,0.79],[-1.01,0.96,0.87],[-0.39,0.92,1.36],[0.54,0.91,1.38],[1.51,0.96,0.89],[2.09,0.91,0.85]]:
		var z: float = spec[0]
		var x: float = spec[1]
		var h: float = spec[2]
		var row := []
		for side in [-1,1]:
			var edge: float = x*side
			row.append([Vector3(edge*0.91,0.19,z),Vector3(edge,0.32,z),
				Vector3(edge,0.55,z),Vector3(edge,0.61,z),
				Vector3(edge*0.91,minf(h,0.81),z),Vector3(edge*0.76,h,z)])
		if previous.is_empty() or z>2:
			for j in 5:
				_quad(st,row[0][j],row[0][j+1],row[1][j+1],row[1][j],[DARK,DEEP,ICE,DARK,BLUE][j])
		if not previous.is_empty():
			for side in 2:
				var a: Array = previous[side]
				var b: Array = row[side]
				for j in 5:
					_quad(st,a[j],b[j],b[j+1],a[j+1],[DARK,DEEP,ICE,BLUE,GLASS][j])
			var windscreen := z== -0.39 or z==1.51
			_quad(st,previous[0][5],previous[1][5],row[1][5],row[0][5],GLASS if windscreen else BLUE)
		previous = row
	for side in [-1,1]:
		# Twin tapered rear markers above the continuous light strip.
		_quad(st,Vector3(side*0.34,0.68,2.10),Vector3(side*0.84,0.68,2.10),
			Vector3(side*0.79,0.77,2.10),Vector3(side*0.47,0.77,2.10),ICE)
		for z in [-1.36,1.36]:
			var hub := Vector3(side*0.98,0.36,z)
			var inner: Vector3 = hub-Vector3.RIGHT*side*0.24
			for i in 16:
				var a := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/16)
				var b := Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/16)
				_quad(st,hub+a*0.35,hub+b*0.35,inner+b*0.35,inner+a*0.35,DARK)
				_quad(st,hub+a*0.35,hub+b*0.35,hub+b*0.25,hub+a*0.25,DARK)
				_quad(st,hub+a*0.25,hub+b*0.25,hub+b*0.21,hub+a*0.21,ICE)
				_quad(st,hub+a*0.21,hub+b*0.21,hub+b*0.04,hub+a*0.04,DEEP)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	st.index()
	mesh = st.commit()
