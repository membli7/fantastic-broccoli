extends Node3D

const PITCH := Vector3(264,1.2,-205)
const MARKET := Vector3(297,0,-250)
const START_CAR := Vector3(308,0.64,-254)
const ROUTE := [Vector3(297,0,-242),Vector3(303,0,-242),Vector3(308,0,-254),
	Vector3(330,0,-272),Vector3(225,0,-305),Vector3(204,0,-305),Vector3(187,0,-297)]
const STEPS := ["Run through the market", "Run between the bollards", "Enter the Supra",
	"Drive north on the loop", "Cross the railway bridge", "Stop and exit beyond the bridge", "Sprint to the finish"]
const GOLD := Color("ffbf30")
const AQUA := Color("0cd5bd")

var job
var car: RigidBody3D
var player: CharacterBody3D
var rig: Node3D
var controls
var active := ""
var passing_best := 0
var relay_ms := 0
var return_car := []
var return_player := []
var stage := 0
var seconds := 0.0
var result := ""
var attempts := 0
var score := 0
var aim := 0.0
var power := 0.0
var charging := false
var launched := false
var flight := 0.0
var ball: RigidBody3D
var gate: Node3D
var pointer: Node3D
var target: Label3D
var pitch_label: Label3D
var market_label: Label3D
var pending := ""
var _reset_requested := false
var _leave_requested := false


func setup(owner_job: Node) -> void:
	job = owner_job
	car = job.car
	player = job.player
	rig = job.transfer.rig
	controls = job.transfer.controls
	pitch_label = _label(PITCH,"PASSING GATES")
	market_label = _label(MARKET,"SOKO RELAY")
	target = _label(Vector3.ZERO,"")
	gate = Node3D.new()
	add_child(gate)
	pointer = Node3D.new()
	add_child(pointer)
	for side in [-1,1]:
		_box(gate,Vector3(0,0.82,side*1.55),Vector3(0.13,1.64,0.13),GOLD)
	_box(gate,Vector3(0,1.64,0),Vector3(0.14,0.12,3.22),AQUA)
	for i in 5:
		_box(pointer,Vector3(-0.6-i*0.58,0,0),Vector3(0.32,0.035,0.09),GOLD)
	_visibility()


func _label(point: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = point + Vector3.UP*2.5
	label.modulate = GOLD
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 38
	label.pixel_size = 0.012
	label.outline_size = 10
	add_child(label)
	return label


func _box(parent: Node3D, point: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	part.material_override = mat
	parent.add_child(part)
	part.position = point


func _visibility() -> void:
	var available: bool = job.step == 5 and active == "" and not job.store.locked
	pitch_label.visible = available
	market_label.visible = available
	target.visible = active == "relay" and result == ""
	gate.visible = active == "passing" and result == ""
	pointer.visible = gate.visible and not launched


func offer() -> String:
	if active != "":
		return ""
	if player.position.distance_to(PITCH) <= 2:
		return "Play passing gates"
	if player.position.distance_to(MARKET) <= 2:
		return "Start Soko relay"
	return ""


func interact() -> bool:
	if active != "":
		return active == "passing"
	if offer() == "":
		return false
	if car.linear_velocity.length() > 0.5 or car.global_basis.y.y < 0.7:
		job.transfer.notice.emit("Park the Supra first")
		return true
	return_player = job._pose(player,player.get_node("Runner").rotation.y)
	return_car = job._pose(car,car.rotation.y)
	active = "passing" if player.position.distance_to(PITCH) <= 2 else "relay"
	restart()
	return true


func load_scores(record: Dictionary) -> void:
	passing_best = int(record.get("passing_best",0))
	relay_ms = int(record.get("relay_ms",0))
	if job.step != 5 or record.get("event","") == "":
		return
	var foot = record.get("return_player")
	var vehicle = record.get("return_car")
	if job._safe(foot,false) and job._safe(vehicle,true):
		return_player = foot
		return_car = vehicle
		pending = record.event
		record.mode = "foot"
		record.player = foot
		record.car = vehicle


func resume() -> void:
	if pending != "":
		active = pending
		pending = ""
		restart()
	_visibility()


func _input(event: InputEvent) -> void:
	if active == "" or get_tree().paused:
		return
	if event.is_action_pressed("event_retry"):
		_reset_requested = true
	if event.is_action_pressed("event_leave"):
		_leave_requested = true


func _place_car(point: Vector3, yaw: float, frozen: bool) -> void:
	job.transfer.reset_inputs()
	car.steering = 0
	car.call("park")
	car.freeze = frozen
	car.global_transform = Transform3D(Basis(Vector3.UP,yaw),point)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.sleeping = false


func restart() -> void:
	stage = 0
	seconds = 0
	result = ""
	attempts = 0
	score = 0
	controls.challenge = active
	job.transfer.notice.emit("")
	if active == "passing":
		car.call("park")
		car.freeze = true
		player.velocity = Vector3.ZERO
		player.position = PITCH
		player.set_physics_process(false)
		player.get_node("Runner").rotation.y = PI/2
		rig.rotation.y = PI/2
		rig.get_node("SpringArm3D").rotation.x = -0.21
		_serve()
	else:
		_place_car(START_CAR,0,false)
		job.transfer.reset_event_player(MARKET + Vector3.UP*0.04)
		rig.rotation.y = PI
		_relay_target()
	_visibility()
	job.checkpoint()


func leave() -> void:
	if is_instance_valid(ball):
		ball.queue_free()
		ball = null
	var p := return_player
	var c := return_car
	_place_car(Vector3(c[0],c[1],c[2]),c[3],false)
	job.transfer.reset_event_player(Vector3(p[0],p[1],p[2]))
	player.get_node("Runner").rotation.y = p[3]
	active = ""
	controls.challenge = ""
	result = ""
	return_player = []
	return_car = []
	_visibility()
	job.checkpoint()


func tick(delta: float) -> void:
	_visibility()
	if active == "":
		return
	if _leave_requested or _reset_requested:
		if _leave_requested:
			leave()
		else:
			restart()
		_leave_requested = false
		_reset_requested = false
		return
	if result != "":
		return
	seconds += delta
	if active == "passing":
		_passing(delta)
	else:
		_relay()


func _serve() -> void:
	if is_instance_valid(ball):
		ball.queue_free()
	ball = RigidBody3D.new()
	ball.mass = 0.43
	ball.collision_mask = 1
	ball.collision_layer = 0
	ball.continuous_cd = true
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.19
	collider.shape = shape
	ball.add_child(collider)
	var mesh := SphereMesh.new()
	mesh.radius = 0.19
	mesh.height = 0.38
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	ball.add_child(visual)
	add_child(ball)
	ball.position = PITCH + Vector3(-1,0.2,-0.6)
	ball.linear_velocity = Vector3(0,0,0.8)
	gate.position = Vector3(251,1.2,-205 + [0,3,-3,4.5,-4.5][attempts])
	aim = 0
	charging = false
	launched = false
	power = 0
	flight = 0


func _passing(delta: float) -> void:
	if not launched:
		aim = clampf(aim - Input.get_axis("move_left","move_right")*delta*0.68,-0.6,0.6)
		var direction := Vector3.LEFT.rotated(Vector3.UP,aim)
		pointer.position = Vector3(ball.position.x,1.26,ball.position.z)
		pointer.rotation.y = aim
		if absf(ball.position.z+205) > 0.65:
			ball.linear_velocity.z = -signf(ball.position.z+205)*0.8
		if Input.is_action_pressed("jump"):
			charging = true
			power = minf(1,power+delta)
		elif charging:
			launched = true
			pointer.hide()
			ball.apply_central_impulse(ball.mass*(direction*(3+power*12)-ball.linear_velocity*0.8))
		return
	flight += delta
	if ball.position.x <= gate.position.x or flight >= 2.2:
		var hit := ball.position.x <= gate.position.x and absf(ball.position.z-gate.position.z) < 1.32 and ball.position.y < 2.6
		score += int(hit)
		attempts += 1
		if attempts == 5:
			ball.freeze = true
			_finish()
		else:
			_serve()


func _relay_target() -> void:
	var point: Vector3 = ROUTE[stage]
	target.position = point + Vector3.UP*2.7
	target.fixed_size = true
	target.pixel_size = 0.001
	target.no_depth_test = true
	target.text = "%d / 7   %d m\nv" % [stage+1,roundi(player.position.distance_to(point))]


func _relay() -> void:
	_relay_target()
	var driving: bool = job.transfer.seated
	var position_now := car.position if driving else player.position
	var distance := position_now.distance_to(ROUTE[stage])
	var accepted := false
	match stage:
		0,1,6:
			accepted = not driving and distance < 2.2
		2:
			accepted = driving
		3,4:
			accepted = driving and distance < 8
		5:
			accepted = not driving and car.position.distance_to(ROUTE[stage]) < 10 and distance < 12
	if accepted:
		stage += 1
		if stage == ROUTE.size():
			_finish()


func _finish() -> void:
	var old_pass := passing_best
	var old_relay := relay_ms
	if active == "passing":
		passing_best = maxi(passing_best,score)
		result = "%d / 5 passes   |   Best %d / 5" % [score,passing_best]
	else:
		var ms := maxi(1,roundi(seconds*1000))
		relay_ms = ms if relay_ms == 0 else mini(ms,relay_ms)
		result = "%.2f s   |   Best %.2f s" % [seconds,relay_ms/1000.0]
	_visibility()
	if not job.checkpoint():
		passing_best = old_pass
		relay_ms = old_relay
		result = "Result could not be saved"


func status() -> String:
	var header := "PASSING GATES" if active == "passing" else "SOKO RELAY"
	var detail := result
	if detail == "":
		if active == "passing":
			detail = "Ball %d/5   Score %d   |   A/D aim   Hold Space then release   %d%%" % [attempts+1,score,roundi(power*100)]
		else:
			detail = "%.2f s   |   %s" % [seconds,STEPS[stage]]
	return "%s    /    T Retry    Q Leave\n%s" % [header,detail]
