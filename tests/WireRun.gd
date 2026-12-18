extends "res://tests/DistrictRun.gd"

func _initialize() -> void:
	slot = "res://build/wire-%d.json" % OS.get_process_id()
	await _scene()
	var passed := await _run_jobs()
	await _cleanup()
	if passed:
		print("WIRE_OK")
	else:
		push_error("Night Wire failed at "+stage)
	quit(0 if passed else 1)

func _run_jobs() -> bool:
	var job = main.get_node("BeforeKickoff")
	var wire = job.jobs
	stage = "open board"
	await _key(KEY_B)
	if not wire.menu:
		return false
	stage = "station audio"
	var tracks = wire.radio.compose()
	if tracks.size()!=4:
		return false
	for track in tracks:
		var bytes: PackedByteArray = track.data
		var peak := 0
		for i in range(0,track.loop_end,17):
			peak = maxi(peak,absi(bytes.decode_s16(i*2)))
		print("Station peak ",peak)
		if peak<1000 or bytes.size()!=track.loop_end*2:
			return false
	await _key(KEY_J)
	if wire.radio.enabled:
		return false
	await _key(KEY_J)
	var cash := 0
	var order := [2,1,0,3]
	if "--air" in OS.get_cmdline_user_args():
		order = [3]
	for i in order:
		stage = wire.TITLES[i]
		await _key(KEY_1+i)
		if wire.index!=i or not transfer.seated:
			return false
		for tick in 3900:
			await physics_frame
			if wire.result!="":
				break
			if not wire.running():
				continue
			match i:
				0:
					var x := 54.45 if wire.HOT_LEFT[wire.phase] else 55.55
					car.drive((x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19,1,false)
				1:
					var van: RigidBody3D = wire.van.body
					var gap := car.position.z-van.position.z
					var speed := -van.linear_velocity.z+clampf((gap-32)*0.35,-8,12)
					var steer := (van.position.x-car.position.x)*0.045-car.linear_velocity.x*0.045+car.angular_velocity.y*0.19
					car.drive(steer,clampf((speed-car.forward_speed())*0.4,-1,1),false)
				2:
					if car.rotation.y> -0.03 and -car.position.z<285:
						car.drive(0,clampf((15-car.forward_speed())*0.5,-1,1),false)
					elif car.rotation.y> -1.24:
						car.drive(1,1,true)
					else:
						var steer := (-305-car.position.z)*0.045-car.linear_velocity.z*0.05+car.angular_velocity.y*0.15
						car.drive(steer,0.65,false)
				3:
					var x := 55.0
					if job.police.roadblock:
						var distance: float = car.position.z-job.police.roadblock.body.position.z
						if distance>0 and distance<120:
							x = 53.8
					var steer := (x-car.position.x)*0.036-car.linear_velocity.x*0.027+car.angular_velocity.y*0.19
					car.drive(steer,0 if wire.phase==2 else 1,false,wire.phase==3)
			if tick%360==0:
				print(car.position," ",wire.status())
		print(stage," ",wire.result," ",wire.summary," at ",car.position," wear ",car.damage)
		cash += wire.PAY[i]
		if wire.result!="TRANSMISSION COMPLETE" or job.ksh!=cash:
			return false
		await _key(KEY_B)
		if not wire.menu:
			return false
	await _key(KEY_Q)
	if transfer.seated or wire.busy():
		return false
	stage = "records after reload"
	var saved: Array = wire.best.duplicate()
	await _reload()
	job = main.get_node("BeforeKickoff")
	wire = job.jobs
	if job.ksh!=cash or wire.best!=saved or job.reputation!=order.size()*10:
		return false
	if order.has(2):
		stage = "replay pays once"
		await _key(KEY_B)
		await _key(KEY_3)
		for i in 190:
			await physics_frame
		wire._finish(true,"Replay")
		if job.ksh!=cash or job.reputation!=40 or wire.best!=saved:
			return false
		await _key(KEY_Q)
	stage = "retry and return"
	await _enter()
	await _key(KEY_B)
	await _key(KEY_1)
	await _key(KEY_T)
	if wire.countdown<=2:
		return false
	if not job.checkpoint():
		return false
	await _key(KEY_Q)
	if not transfer.seated or wire.busy() or not job.story.at_garage() or car.freeze:
		return false
	stage = "interrupted mission restores garage"
	await _key(KEY_B)
	await _key(KEY_2)
	if not job.checkpoint():
		return false
	await _reload()
	job = main.get_node("BeforeKickoff")
	return transfer.seated and job.story.at_garage() and not job.jobs.busy() and job.jobs.best==saved
