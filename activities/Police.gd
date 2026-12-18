extends Node

const Driver = preload("res://activities/NightDriver.gd")
const LIMIT := 50
const STOP_TIME := 3.0
const ESCAPE_TIME := 8.0
var job
var life
var unit: Driver
var banner := Label.new()
var lamps: Array[OmniLight3D] = []
var blue := false
var speeding := 0.0
var opposing := 0.0
var lost := 0.0
var stopped := 0.0
var elapsed := 0.0
var result_time := 0.0
var reason := ""

func setup(owner_job: Node) -> void:
	job = owner_job
	life = job.district.get_node("StreetLife")
	job.hud._badge(banner,Control.PRESET_BOTTOM_RIGHT,Vector2(-36,-114),17)
	banner.hide()

func _physics_process(dt: float) -> void:
	if not job.initialized:
		return
	result_time = maxf(0,result_time-dt)
	if life.closed:
		_reset()
		banner.hide()
		return
	if unit:
		_chase(dt)
		return
	banner.visible = result_time>0 or job.transfer.seated
	if result_time<=0:
		banner.text = "LIMIT   %d km/h   /   Keep left" % LIMIT
	if not job.transfer.seated:
		speeding = 0
		opposing = 0
		return
	var velocity: Vector3 = job.car.linear_velocity
	var motion := Vector2(velocity.x,-velocity.z)
	var point: Vector2 = life._point(job.car)
	var lane := _nearest_lane(point)
	var at := lane.get_closest_offset(point)
	var tangent := _direction(lane,at)
	var offence := _violation(point,motion,lane.sample_baked(at).distance_to(point),tangent,dt)
	if not offence.is_empty():
		if motion.dot(tangent)<0:
			lane = life.lanes[1] if lane==life.lanes[0] else life.lanes[0]
		_dispatch(offence,lane,point)

func _nearest_lane(point: Vector2) -> Curve2D:
	var a: Curve2D = life.lanes[0]
	var b: Curve2D = life.lanes[1]
	return a if a.get_closest_point(point).distance_to(point)<b.get_closest_point(point).distance_to(point) else b

func _direction(lane: Curve2D, at: float) -> Vector2:
	return lane.sample_baked(at).direction_to(lane.sample_baked(fposmod(at+1,lane.get_baked_length())))

func _violation(point: Vector2, motion: Vector2, distance: float, tangent: Vector2, dt: float) -> String:
	speeding = speeding+dt if motion.length()*3.6>LIMIT else 0.0
	opposing = opposing+dt if distance<2.5 and motion.dot(tangent)<-4 else 0.0
	if speeding>=0.75:
		return "Speeding"
	if opposing>=1.5:
		return "Wrong way"
	for crossing in life.CROSSINGS:
		if absf(point.x-crossing.x)<=6.5 and absf(point.y-crossing.y)<=3 and absf(motion.y)>1:
			for walker in life.walkers:
				if life._point(walker.body).distance_to(crossing)<7.98:
					return "Failed to yield"
	return ""

func _dispatch(offence: String, lane: Curve2D, point: Vector2) -> void:
	var at := lane.get_closest_offset(point)
	var spawn := Vector3.ZERO
	var heading := Vector2.ZERO
	for back in [25,32,39,46,53]:
		var offset := fposmod(at-back,lane.get_baked_length())
		var p := lane.sample_baked(offset)
		spawn = Vector3(p.x,0.64,-p.y)
		heading = _direction(lane,offset)
		var clear := true
		for bus in life.buses:
			if bus.body.position.distance_to(spawn)<7:
				clear = false
		for rival in job.story.drivers:
			if rival.body.position.distance_to(spawn)<7:
				clear = false
		if clear:
			break
		if back==53:
			return
	unit = Driver.new(job.district,lane,0,0,true)
	unit.place(spawn,atan2(-heading.x,heading.y))
	unit.body.spec.speed_limit = 21
	unit.body.linear_velocity = -unit.body.basis.z*8
	unit.seen = job.car.position
	reason = offence
	banner.text = "POLICE   /   "+reason
	banner.show()
	var shell = unit.body.get_node("Bodywork")
	shell.panel(Vector3(0,0.98,0),Vector3(1.25,0.08,0.27),Color("10192c"))
	for side in [-1,1]:
		shell.panel(Vector3(side*0.91,0.15,0),Vector3(0.05,0.21,2.4),Color("12327e"))
		var light := OmniLight3D.new()
		light.light_color = Color("ff1636" if side<0 else "166cff")
		light.omni_range = 9
		light.light_energy = 4
		light.position = Vector3(side*0.33,1.1,0)
		unit.body.add_child(light)
		var lens = shell.panel(light.position,Vector3(0.58,0.16,0.25),light.light_color)
		lens.material_override.emission_enabled = true
		lens.material_override.emission = light.light_color
		lamps.append(light)
	if DisplayServer.get_name()!="headless":
		var siren := AudioStreamPlayer3D.new()
		siren.stream = life._loop(6)
		siren.unit_size = 15
		siren.volume_db = -9
		unit.body.add_child(siren)
		siren.play()

func _chase(dt: float) -> void:
	elapsed += dt
	blue = fmod(elapsed,0.5)<0.25
	lamps[0].visible = not blue
	lamps[1].visible = blue
	var driving: bool = job.transfer.seated
	var host: Node3D = job.car if driving else job.player
	var spotted := unit.look(host.position+Vector3.UP*(0.42 if driving else 1.2),host)
	var gap := unit.body.position.distance_to(host.position)
	var speed: float = job.car.linear_velocity.length() if driving else job.player.velocity.length()
	unit.tick(dt,true,spotted,elapsed)
	lost = 0 if spotted else lost+dt
	stopped = stopped+dt if spotted and gap<10 and speed<0.6 else 0
	var status := "Pull over or evade"
	if stopped>0:
		status = "Stopping   %.1f s" % (STOP_TIME-stopped)
	elif lost>0:
		status = "Out of sight   %.1f s" % (ESCAPE_TIME-lost)
	banner.text = "POLICE   /   %s   /   %d m\n%s" % [reason,roundi(gap),status]
	if stopped>=STOP_TIME:
		var fine := mini(100,job.ksh)
		job.ksh -= fine
		if fine>0 and not job.checkpoint():
			job.ksh += fine
			fine = 0
		banner.text = "Stopped   /   KSh %d fine" % fine if fine else "Stopped   /   Warning issued"
		_reset()
	elif lost>=ESCAPE_TIME:
		banner.text = "Police evaded"
		_reset()

func _reset() -> void:
	if unit:
		unit.body.queue_free()
		unit = null
		lamps.clear()
		result_time = 3
	speeding = 0
	opposing = 0
	stopped = 0
	lost = 0
	elapsed = 0

