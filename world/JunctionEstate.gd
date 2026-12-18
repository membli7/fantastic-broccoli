extends Node3D

# Plan coordinates use east and north in metres. Godot north is -Z.
const ROAD := Color("38414a")
const SAND := Color("625849")
const WALK := Color("cfbfa3")
const WHITE := Color("fff1ce")
const GOLD := Color("ffb424")
const BLUE := Color("246187")
const TEAL := Color("10736e")
const RED := Color("c34e32")
const GREEN := Color("61864a")
const DARK := Color("20303a")
var route := PackedVector2Array()
var highway := preload("res://world/Highway.gd").new()
var sky: MeshInstance3D
var batches := {}
var apartments := ShaderMaterial.new()
var pavement := ShaderMaterial.new()
@onready var solids := StaticBody3D.new()


func _ready() -> void:
	add_child(solids)
	block(200,200,-0.5,400,1,400,SAND,true)
	block(200,2550,-0.5,400,1,4300,SAND,true)
	for side in [0,400]:
		block(side,2350,1,1,2,4700,RED,true)
	for n in [0,4700]:
		block(200,n,1,400,2,1,RED,true)
	for section in [[24,48],[195,246],[371,58]]:
		block(section[0],400,1,section[1],2,1,RED,true)
	_roads()
	highway.build(self)
	_landmarks()
	_directions()
	_market()
	_pitch()
	_blocks()
	_details()
	var life := preload("res://world/StreetLife.gd").new()
	life.name = "StreetLife"
	add_child(life)
	_batch()
	var night := preload("res://world/Midnight.gd").new()
	night.name = "Midnight"
	add_child(night)


func _process(_dt: float) -> void:
	if sky:
		var camera := get_viewport().get_camera_3d()
		if camera:
			sky.global_position = camera.global_position

func _details() -> void:
	# Distant ridge of towers and stepped rooflines beyond the playable bounds.
	for i in 23:
		var h := 18 + (i*37)%49
		for side in [-1,1]:
			var edge: int = 200+side*(265+i%3*13)
			for p in [Vector2(edge,i*24-60),Vector2(i*24-60,edge)]:
				if p.y>400 and (absf(p.x-60)<24 or absf(p.x-330)<24):
					continue
				block(p.x,p.y,h/2.0,18,h,18,Color("596f84"))
				block(p.x,p.y,h+2,11,4,12,Color("475e73"))
	for n in [271,282,293]:
		for j in 6:
			block(41.8,n-3.75+j*1.5,3.4,0.3,0.42,1.5,TEAL if j%2 else WHITE)
	for index in 3:
		var n := 230+index*6
		block(294.54,n,1.53,0.12,1.16,4.1,DARK)
		block(294.72,n,0.96,0.54,0.12,4.3,WHITE)
		for j in 8:
			block(294.76,n-1.75+j*0.5,1.15,0.36,0.27,0.42,[GOLD,GREEN,RED][j%3])
		signpost(["CHAI","MATUNDA","VITABU"][index],294.68,n,2.08,PI/2,0.35)
	for x in [47,73,317,343]:
		for n in [121,166,211,266]:
			if x == 317 and n == 266:
				continue # Leave the market merge clear for the relay.
			var s := signf(200-x)
			block(x,n,3.3,0.14,6.6,0.14,DARK,true)
			block(x+s,n,6.6,2.2,0.14,0.14,DARK)
			block(x+2*s,n,6.48,0.74,0.16,0.38,WHITE)
	# Offset footpath seams and low planting strips outside driving lanes.
	for n in range(115,267,3):
		for x in [51.9,68.1,321.9,338.1]:
			if x==321.9 and n>235:
				continue
			block(x,n,0.054,3.14,0.003,0.021,Color("71685e"))
	for x in [46,75,315,345]:
		for n in range(130,262,22):
			if x==315 and n>225:
				continue
			block(x,n,0.014,4.3,0.025,13,Color("354630"))
			for side in [-1,1]:
				block(x+side*2.12,n,0.064,0.12,0.12,13,WALK)
				block(x,n+side*6.5,0.064,4.3,0.12,0.12,WALK)
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 3
	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.roughness = 0.92
	crown.material = leaves
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	for x in [46,75,315,345]:
		var group := MultiMeshInstance3D.new()
		var trees := MultiMesh.new()
		trees.transform_format = MultiMesh.TRANSFORM_3D
		trees.use_colors = true
		trees.mesh = crown
		trees.instance_count = (5 if x==315 else 6)*29
		var idx := 0
		for n in range(130,262,22):
			if x==315 and n>225:
				continue
			for j in 12:
				var bush := Vector3(x+rng.randf_range(-0.7,0.7),0.29,-n+j-5.5)
				var scale_factor := rng.randf_range(0.65,1.2)
				trees.set_instance_transform(idx,Transform3D(Basis.from_scale(Vector3(2.2,1.0,1.9)*scale_factor),bush))
				trees.set_instance_color(idx,Color("38542a").lerp(Color("648742"),rng.randf()))
				idx += 1
			var height := rng.randf_range(5.1,6.1)
			for j in 17:
				var a := j*2.4
				var d := 2.6*sqrt(j/17.0)
				var center := Vector3(x+cos(a)*d,height+1.7-d*0.71+rng.randf_range(-0.48,0.48),-n+sin(a)*d)
				var size := Vector3(3.4-d*0.46,2.6-d*0.31,3.2-d*0.45)
				trees.set_instance_transform(idx,Transform3D(Basis(Vector3.UP,a).scaled_local(size),center))
				var tint := Color("29483f").lerp(Color("638051"),rng.randf())
				if j%5==0:
					tint = Color("866799")
				trees.set_instance_color(idx,tint)
				idx += 1
		group.multimesh = trees
		group.visibility_range_end = 150
		add_child(group)


func block(e: float, n: float, y: float, w: float, h: float, d: float, color: Color, solid := false, yaw := 0.0, slope := 0.0) -> void:
	var pose := Transform3D(Basis(Vector3.UP,yaw) * Basis(Vector3.BACK,slope),Vector3(e,y,-n))
	var size := Vector3(w,h,d)
	if color.a > 0:
		# A world-wide bounding box forced every window and roof into every
		# camera and shadow pass. Cull local groups as a unit instead.
		var cell := Vector3i(floori(e/100),floori(n/100),2 if solid and w==26 and d==20 else int(color==ROAD))
		if not batches.has(cell):
			batches[cell] = []
		batches[cell].append([pose.scaled_local(size),color])
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = pose
		solids.add_child(collider)


func _batch() -> void:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/Masonry.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.063
	noise.fractal_octaves = 5
	var tile := noise.get_seamless_image(256,256)
	tile.generate_mipmaps()
	var texture := ImageTexture.create_from_image(tile)
	surface.set_shader_parameter("grain",texture)
	if DisplayServer.get_name()!="headless":
		sky = MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 900
		dome.height = 1800
		var clouds := ShaderMaterial.new()
		clouds.shader = preload("res://world/Clouds.gdshader")
		clouds.set_shader_parameter("grain",texture)
		dome.material = clouds
		sky.mesh = dome
		sky.position = Vector3(200,0,-200)
		sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sky)
	pavement.shader = preload("res://world/RainSurface.gdshader")
	pavement.set_shader_parameter("grain",texture)
	apartments.shader = preload("res://world/Flats.gdshader")
	apartments.set_shader_parameter("grain",texture)
	var flat := BoxMesh.new()
	flat.material = apartments
	var mesh := BoxMesh.new()
	mesh.material = surface
	var road := BoxMesh.new()
	road.material = pavement
	for cell in batches:
		var group := MultiMeshInstance3D.new()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = [mesh,road,flat][cell.z]
		var parts: Array = batches[cell]
		multi.instance_count = parts.size()
		for i in parts.size():
			multi.set_instance_transform(i,parts[i][0])
			multi.set_instance_color(i,parts[i][1])
		group.multimesh = multi
		if cell.y>=4:
			group.visibility_range_end = 540
		if cell.z==1 or cell.x<0 or cell.x>3 or cell.y<0 or cell.y>3:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	batches.clear()


func signpost(words: String, e: float, n: float, y: float, yaw: float, height: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.pixel_size = height / 72.0
	label.outline_size = 9
	label.shaded = false
	label.visibility_range_end = 320 if n>=319 else 110
	label.modulate = WHITE
	label.position = Vector3(e,y,-n)
	label.rotation.y = yaw
	add_child(label)


func _roads() -> void:
	# Clockwise centreline. Round each corner with a 24 m tangent setback.
	var corners := [Vector2(60,70),Vector2(60,305),Vector2(330,305),Vector2(330,70)]
	for i in 4:
		var c: Vector2 = corners[i]
		var a := c.move_toward(corners[(i+3)%4],24)
		var b := c.move_toward(corners[(i+1)%4],24)
		for j in 13:
			route.append(a.bezier_interpolate(a.lerp(c,2.0/3),b.lerp(c,2.0/3),b,j/12.0))
	for i in route.size():
		var a := route[i]
		var b := route[(i+1)%route.size()]
		var mid := (a+b)*0.5
		var length := a.distance_to(b)
		var angle := (b-a).angle()
		var left := (b-a).normalized().orthogonal()
		block(mid.x,mid.y,0.006,length+1.9,0.012,13,ROAD,false,angle)
		for s in [-1,1]:
			var p: Vector2 = mid + left * (8.1*s)
			block(p.x,p.y,0.026,length+2.1,0.052,3.2,WALK,false,angle)
			p = mid + left * (6.55*s)
			block(p.x,p.y,0.046,length+1.4,0.025,0.22,DARK,false,angle)
			p = mid + left * (6.05*s)
			block(p.x,p.y,0.022,length+1.1,0.012,0.13,GOLD,false,angle)
		for j in maxi(1,roundi(length/7)):
			var p := a.lerp(b,(j+0.5)/maxi(1,roundi(length/7)))
			block(p.x,p.y,0.023,minf(3,length*0.52),0.013,0.15,WHITE,false,angle)
	for n in [106,249,275]:
		for j in 11:
			block(330 if n == 249 else 60,n-3+j*0.6,0.032,11,0.012,0.3,WHITE)


func _landmarks() -> void:
	block(40,78,0.01,24,0.02,43,ROAD)
	for x in [43.5,46.5,49.5]:
		block(x,85,0.035,0.13,0.02,6,WHITE)
	block(46.5,82,0.035,6,0.02,0.13,WHITE)
	block(33,75,3,14,6,31,TEAL,true)
	for n in [65,75,85]:
		block(40.1,n,2,0.18,4,8,DARK)
		for j in 9:
			block(40.22,n,0.25+j*0.42,0.1,0.08,8,BLUE)
		for side in [-1,1]:
			block(40.24,n+side*4.15,2.08,0.43,4.16,0.27,Color("687276"))
			block(40.38,n+side*4.15,0.52,0.21,1.04,0.33,GOLD)
			for k in 3:
				block(40.51,n+side*4.15,0.2+k*0.33,0.03,0.132,0.334,DARK)
		block(40.25,n,4.08,0.46,0.23,8.65,Color("979898"))
		block(40.37,n,0.45,0.12,0.068,0.7,Color("929999"))
	block(40,75,5.9,5,0.38,32,GOLD)
	for j in range(60,91,5):
		block(41.1,j,5.59,2.19,0.21,0.14,DARK)
		block(41.6,j,5.39,0.98,0.14,0.55,DARK)
	for j in 3:
		block(34+2.1*j,70,6.61,1.68,1.22,1.91,Color("868d8d"))
		for k in 5:
			block(34.86+2.1*j,70,6.23+k*0.15,0.04,0.064,1.47,DARK)
	signpost("JUNCTION   /   GARAGE",40.2,75,4.95,PI/2,1.15)
	signpost("KARIBU",40.3,85,2,PI/2,0.85)
	# Matatu stage and striped shelters alongside the northern approach.
	block(43,281,0.012,15,0.02,36,ROAD)
	for n in [271,282,293]:
		for z in [-4,4]:
			block(39,n+z,1.8,0.22,3.6,0.22,DARK,true)
		block(39,n,3.65,6,0.25,10,GOLD)
		block(39,n,0.46,1,0.45,7,TEAL,true)
	signpost("MATATU   /   STAGE",42.1,282,3.5,PI/2,0.84)
	for s in [-1,1]:
		var n: int = 305+s*10
		for j in 7:
			block(204+j*7,n,3.6,0.6,7.2,0.6,BLUE,true)
			if j < 6:
				block(207.5+j*7,n,3.8,9,0.45,0.45,BLUE,false,0,0.71 if j%2 else -0.71)
		block(225,n,7.2,43,0.65,0.65,BLUE)
	for x in [204,218,232,246]:
		block(x,305,7.2,0.65,0.7,21,BLUE)
	signpost("RAILWAY   BRIDGE",203.6,305,7.2,-PI/2,0.8)
	signpost("RAILWAY   BRIDGE",246.4,305,7.2,PI/2,0.8)
	block(307,57,2.8,32,5.6,9,RED,true)
	signpost("SERVICE ROAD   /   GARAGE  >>",307,61.6,3.4,PI,1.05)


func _directions() -> void:
	for data in [[44,108,0,"STAGE   /   BRIDGE   ^"],[73,275,PI,"GARAGE   ^"],[185,317,-PI/2,"MARKET   /   PITCH   ^"],[342,269,PI,"MARKET   >>"],[318,230,0,"<<   MARKET"],[342,110,PI,"SERVICE ROAD   >>"]]:
		var x: float = data[0]
		var n: float = data[1]
		var yaw: float = data[2]
		block(x,n,1.6,0.18,3.2,0.18,DARK,true)
		block(x,n,3.4,7.5,1.4,0.16,TEAL,false,yaw)
		signpost(data[3],x+0.1*sin(yaw),n-0.1*cos(yaw),3.4,yaw,0.53)
	for n in [224,205]:
		block(288,n+3,1.9,0.25,1.5,4,BLUE,true)
		block(288,n+3,0.6,0.15,1.2,0.15,DARK,true)
		signpost("STAIRS" if n == 224 else "RAMP",288.15,n+3,1.9,PI/2,0.58)


func _market() -> void:
	block(311,250,0.012,21,0.024,23,ROAD)
	for n in [242,246,250,254,258]:
		block(305,n,0.034,7,0.02,0.16,WHITE)
	# Bollards close the market to cars, leaving 1.32 m pedestrian gaps.
	for i in 16:
		# Keep the centres of both marked crossings in gaps between posts.
		block(300,238+1.6*i,0.54,0.28,1.08,0.28,GOLD,true)
	block(296,250,0.018,10,0.036,6,WALK)
	block(297,236,0.018,5,0.036,26,WALK)
	block(293.5,224,0.018,8,0.036,4,WALK)
	block(302,242,0.018,12,0.036,3,WALK)
	block(306,223.5,0.018,4,0.036,40,WALK)
	block(303,205,0.018,5,0.036,4,WALK)
	for x in [284,293,302]:
		for i in 6:
			var n := 230+i*6
			if n in [248,254] or (x == 302 and n > 236):
				continue
			block(x,n,1.15,3,2.3,4.8,TEAL if i%2 else RED,true)
			for k in 5:
				block(x,n-2+k,2.48,4.8,0.22,1,WHITE if k%2 else GOLD)
	for n in [246,254]:
		block(300,n,2.1,0.26,4.2,0.26,DARK,true)
	block(300,250,4.25,0.5,1.5,10,TEAL)
	signpost("SOKO   /   MARKET",300.28,250,4.25,PI/2,0.73)


func _pitch() -> void:
	block(245,205,0.6,80,1.2,60,GREEN,true)
	for s in [-1,1]:
		block(245,205+s*21,1.217,66,0.03,0.17,WHITE)
		block(245+s*33,205,1.217,0.17,0.03,42,WHITE)
		for n in [201,209]:
			block(245+s*33,n,2.5,0.16,2.6,0.16,WHITE,true)
		block(245+s*33,205,3.8,0.17,0.17,8.2,WHITE)
		for n in [179,231]:
			var x: int = 245+s*37
			block(x,n,8,0.35,14,0.35,DARK,true)
			block(x,n,15,4,1.7,0.6,DARK)
			for i in 4:
				block(x-1.5+i,n,15,0.79,1.25,0.7,WHITE)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x,14,-n)
			lamp.omni_range = 27
			lamp.light_energy = 1.3
			lamp.light_color = Color("ffedc7")
			add_child(lamp)
	block(245,205,1.217,0.15,0.03,42,WHITE)
	for i in 36:
		var a := i*TAU/36
		block(245+7*cos(a),205+7*sin(a),1.22,1.29,0.03,0.15,WHITE,false,a+PI/2)
	_access(285,205,16,1,false)
	_access(285,224,5,1,true)
	_access(205,192,16,-1,false)
	block(132,192,0.016,114,0.032,5,WALK)
	signpost("JUNCTION   FC",284,214,3.4,PI/2,1.25)
	block(283.6,214,2.6,0.6,3,15,TEAL,true)


func _access(edge: float, n: float, run: float, side: int, stairs: bool) -> void:
	var angle := -side * atan(1.2/run)
	# Continuous collision surface under the treads prevents capsule snagging.
	block(edge+side*run/2+sin(angle)*0.12,n,0.6-cos(angle)*0.12,
		sqrt(run*run+1.44),0.24,4,Color.TRANSPARENT if stairs else WALK,true,0,angle)
	if stairs:
		for i in 10:
			var h := (10-i)*0.12
			block(edge+(i+0.5)*0.5,n,h/2,0.5,h,4,WALK if i%2 else WHITE)
	for s in [-1,1]:
		block(edge+side*run/2,n+s*2.1,1.5,sqrt(run*run+1.44),0.11,0.11,GOLD,false,0,angle)
		for j in 5:
			block(edge+side*run*j/4,n+s*2.1,1.65-0.3*j,0.1,0.9,0.1,DARK,true)


func _blocks() -> void:
	var vessel := CylinderMesh.new()
	vessel.height = 2.42
	vessel.top_radius = 1.14
	vessel.bottom_radius = 1.25
	vessel.radial_segments = 12
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color("253539")
	vessel.material = plastic
	var palette := [Color("a87963"),Color("72918c"),Color("c7986e"),Color("d1c7ac"),Color("8092a0")]
	for x in [18,98,145,192,239,286,367]:
		for n in [24,119,158,269,355]:
			if x == 286 and n == 269:
				continue
			var floors: int = 2 + (x+n)%5
			var height := floors*3.2
			var style: int = (3*x+n*7)%5
			var wall: Color = palette[style]
			block(x,n,height/2,26,height,20,wall,true)
			block(x,n,0.045,29,0.09,24.2,Color("908d83"))
			for end in [-1,1]:
				block(x+end*14.42,n,0.087,0.16,0.07,24.2,Color("c2beb4"))
				block(x,n+end*12.01,0.087,28.94,0.07,0.18,Color("c2beb4"))
			if n in [119,158,269] and x in [18,98,286,367]:
				var shops := ["KIBANDA","MAMA NIA","KINYOZI","DUKA","CHAPATI","DAWA"]
				var shop: String = shops[(x*7+n)%shops.size()]
				block(x-6.45,n-11.54,2.787,7.84,0.68,0.17,DARK)
				signpost(shop,x-6.45,n-11.64,2.775,0,0.4)
			block(x,n,height,26.7,0.36,20.7,WALK)
			block(x+6,n,height+1.4,5,2.8,5,DARK)
			block(x+6,n,height+2.83,5.4,0.15,5.4,WALK)
			# Rooftop tank, parapet and radio aerial.
			var tank := MeshInstance3D.new()
			tank.mesh = vessel
			tank.position = Vector3(x-5,height+1.45,-n+3)
			tank.visibility_range_end = 104
			add_child(tank)
			block(x+5,n,height+4.1,0.076,3.7,0.076,DARK)
			for s in [-1,1]:
				block(x,n+9.85*s,height+0.42,26,0.62,0.26,wall)
				block(x+12.87*s,n,height+0.42,0.26,0.62,20,wall)
				block(x,n+10.14*s,1.28,2.94,2.56,0.28,DARK)
				block(x,n+10.31*s,1.21,2.48,2.42,0.08,Color("345057"))
				block(x,n+10.39*s,1.21,0.064,2.42,0.09,Color("919ba1"))
				block(x,n+10.76*s,2.7,25.8,0.14,1.54,TEAL if style%2 else RED)
				block(x,n+11.51*s,2.61,25.8,0.23,0.09,WHITE)
				for f in range(1,floors):
					var y := f*3.2
					block(x,n+10.1*s,y,26.2,0.16,0.25,WALK)
					block(x+13.1*s,n,y,0.25,0.16,20,WALK)
					if style==3:
						continue
					var bx: float = x+(-6.5 if (s==1)!=(style==2) else 6.5)
					block(bx,n+10.72*s,y,6.9,0.2,1.6,WALK)
					block(bx,n+11.46*s,y+0.4,6.9,0.7,0.12,wall)
					block(bx,n+11.46*s,y+1.06,6.92,0.066,0.07,DARK)
					for t in [-1,1]:
						block(bx+t*3.4,n+10.72*s,y+0.55,0.1,1.04,1.53,wall)
						block(bx+t*1.2,n+11.46*s,y+0.88,0.052,0.38,0.05,DARK)
	for x in [46,75,315,345]:
		for n in range(130,262,22):
			if x == 315 and n > 225:
				continue
			block(x,n,2.3,0.55,4.6,0.55,Color("493937"),true)
			for s in [-1,1]:
				block(x+s*0.73,n,4.18,0.22,2.65,0.24,Color("493937"),false,0,-s*0.65)
