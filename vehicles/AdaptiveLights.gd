extends RefCounted

enum Mode { AUTO, LOW, HIGH }

var mode := Mode.AUTO
var extended := false
var clear_time := 0.0
var rescan := 0.0
var reach := 0.0
var aim := 0.0
var last_shell

func _ahead(body, local: Transform3D) -> bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return false
	var p: Vector3 = local * body.global_position
	return p.z < 0 and p.z >= -95 and absf(p.x) <= 6 and absf(p.y) <= 3

func _traffic(job) -> bool:
	# Ignore suspension pitch and roll when checking the next stretch of road.
	var local := Transform3D(Basis(Vector3.UP,job.car.global_rotation.y),job.car.global_position).inverse()
	var life = job.police.life
	for group in [life.motorway.fleet,life.buses,job.police.patrols,job.story.drivers]:
		for vehicle in group:
			if _ahead(vehicle.body,local):
				return true
	var race = job.jobs.race
	for racer in [race.rival,race.chase,race.league.wing,race.league.mate]:
		if racer and _ahead(racer.body,local):
			return true
	return false

func tick(job, dt: float) -> void:
	var car = job.car
	var speed: float = car.forward_speed() if job.transfer.seated else 0.0
	if mode != Mode.AUTO or speed < 16:
		extended = false
		clear_time = 0
		rescan = 0
	else:
		if speed >= 22:
			extended = true
		if extended:
			rescan -= dt
			if rescan <= 0.00001:
				rescan += 0.1
				# Hold low across short gaps in a queue.
				if _traffic(job):
					clear_time = 0.8
			clear_time = maxf(0,clear_time-dt)
	var high := speed > 0 and (mode == Mode.HIGH or (extended and clear_time == 0))
	var target := 0.0
	if mode != Mode.LOW and speed > 2:
		target = clampf(car.angular_velocity.y*18.0,-9.0,9.0)
	var new_aim := move_toward(aim,target,50*dt)
	var new_reach := move_toward(reach,1.0 if high else 0.0,(2.5 if high else 6.0)*dt)
	var shell = car.get_node("Bodywork")
	if shell == last_shell and new_aim == aim and new_reach == reach:
		return
	last_shell = shell
	aim = new_aim
	reach = new_reach
	# Bodywork.condition owns visibility and energy, including broken lamps.
	for i in shell.beams.size():
		var lamp: SpotLight3D = shell.beams[i]
		lamp.spot_range = lerpf(35,85,reach)
		lamp.spot_angle = lerpf(28,18,reach)
		var spread := lerpf(6,3,reach)
		lamp.rotation_degrees = Vector3(-spread,aim+(spread if i==0 else -spread),0)
