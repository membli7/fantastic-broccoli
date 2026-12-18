extends RefCounted

# East / north coordinates, metres. Both legs connect to the existing loop.
const START := 320.0
const BEND := 4520.0
const RADIUS := 135.0
const CENTER := 195.0
const LIMIT := 110
const WIDTH := 24.0
const STEPS := 48
const WEST := CENTER-RADIUS
const EAST := CENTER+RADIUS
var lanes: Array[Curve2D] = []
var line := PackedVector2Array()

func _init() -> void:
	line.append(Vector2(WEST,START))
	for i in STEPS+1:
		var angle := PI*i/STEPS
		line.append(Vector2(CENTER-RADIUS*cos(angle),BEND+RADIUS*sin(angle)))
	line.append(Vector2(EAST,START))
	for direction in [1,-1]:
		var lane := Curve2D.new()
		for j in line.size():
			var i: int = j if direction==1 else line.size()-1-j
			var tangent: Vector2 = (line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()*direction
			lane.add_point(line[i]+Vector2(-tangent.y,tangent.x)*4.5)
		lanes.append(lane)

func lane_at(p: Vector2) -> Curve2D:
	var outside := absf(p.x-CENTER)>RADIUS if p.y<BEND else p.distance_to(Vector2(CENTER,BEND))>RADIUS
	return lanes[0] if outside else lanes[1]

func build(d) -> void:
	for x in [WEST,EAST]:
		var name := "A1   RIDGE" if x==WEST else "A2   EASTERN"
		d.block(x,309,0.009,WIDTH,0.014,24,d.ROAD)
		for i in 42:
			var n := START+100*i
			d.block(x,n+50,0.006,WIDTH,0.012,100,d.ROAD)
			for side in [-1,1]:
				d.block(x+side*11.9,n+50,0.63,0.45,1.26,100,d.WALK,true)
				d.block(x+side*10,n+50,0.021,0.2,0.012,100,d.WHITE)
				d.block(x+side*0.19,n+50,0.022,0.13,0.013,100,d.GOLD)
				for j in 10:
					d.block(x+side*5,n+j*10+5,0.023,0.18,0.014,4,d.WHITE)
				for j in 4:
					var z := n+j*25+12
					d.block(x+side*11.63,z,0.95,0.12,0.3,1.35,d.GOLD)
					d.block(x+side*12,z,4.5,0.18,9,0.18,d.DARK)
					d.block(x+side*10,z,9,4.2,0.19,0.3,d.DARK)
					d.block(x+side*8.5,z,8.83,1.6,0.15,0.5,d.WHITE)
				var height: int = 6+(i*7+int(x)+side*3)%23
				d.block(x+side*(42+i%3*11),n+35,height*0.5,31,height,55,Color("456075"))
				d.block(x+side*(42+i%3*11),n+35,height,17,2,29,d.DARK)
			if i%5==0 or i==41 or i==1:
				var north := name+"   /   110"
				var south := "JUNCTION   /   "+str(int(n-START))+" m"
				if i>=40:
					north = "BRAKE   /   BEND   80"
				elif i>0:
					north = name+"   /   "+str(int(BEND-n))+" m"
				if i<=1:
					south = "BRAKE   /   CITY   50"
				_gantry(d,x,n,north,south)
			if i in [2,3,38,39]:
				_gantry(d,x,n,"BEND   /   "+str(int(BEND-n))+" m","CITY   /   "+str(int(n-START))+" m")
		for side in [-1,1]:
			d.block(x+side*11,282,3.2,0.25,6.4,0.25,d.BLUE)
		d.block(x,282,6.35,19,2,0.2,d.TEAL)
		d.signpost(name+"   /   HIGHWAY   ^",x,281.85,6.35,0,0.75)
	for i in STEPS:
		var a := line[i+1]
		var b := line[i+2]
		var mid := (a+b)*0.5
		var tangent: Vector2 = a.direction_to(b)
		var normal := Vector2(-tangent.y,tangent.x)
		var yaw := tangent.angle()
		var length := a.distance_to(b)
		d.block(mid.x,mid.y,0.006,length+1,0.012,WIDTH,d.ROAD,false,yaw)
		for side in [-1,1]:
			var p: Vector2 = mid+normal*side*11.9
			d.block(p.x,p.y,0.67,length+1,1.34,0.45,d.WALK,true,yaw)
			d.block(p.x,p.y,1.42,length,0.18,0.42,d.GOLD if i%2 else d.DARK,false,yaw)
			p = mid+normal*side*10
			d.block(p.x,p.y,0.023,length+0.8,0.016,0.2,d.WHITE,false,yaw)
			p = mid+normal*side*5
			d.block(p.x,p.y,0.023,4,0.016,0.18,d.WHITE,false,yaw)
		d.block(mid.x,mid.y,0.023,length+0.1,0.015,0.33,d.GOLD,false,yaw)

func _gantry(d,x: float,n: float,north: String,south: String) -> void:
	for side in [-1,1]:
		d.block(x+side*12,n,4,0.38,8,0.38,d.BLUE)
	d.block(x,n,8,24,0.48,0.36,d.BLUE)
	d.block(x,n,7.4,20,2.5,0.44,d.TEAL)
	d.signpost(north,x,n-0.25,7.4,0,0.87)
	d.signpost(south,x,n+0.25,7.4,PI,0.87)
