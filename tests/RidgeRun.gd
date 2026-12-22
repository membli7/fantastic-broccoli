extends "res://tests/DistrictRun.gd"

const Sprint = preload("res://activities/RidgeSprint.gd")

func _initialize() -> void:
	slot = "user://ridge-%d.json" % OS.get_process_id()
	await _scene()
	var ok := _timing()
	if ok:
		ok = await _play()
	await _cleanup()
	if ok:
		print("RIDGE_OK")
	else:
		push_error("Ridge test failed at "+stage)
	quit(0 if ok else 1)

func _timing() -> bool:
	var s := Sprint.new()
	stage = "defaults and damaged optional scores"
	for record in [{},{"ridge_ms":"invalid"},{"ridge_ms":5000,"ridge_split":-1}]:
		s.load_record(record)
	if s.best_ms!=0:
		return false
	stage = "interpolated crossings both ways"
	for dir in [1,-1]:
		var start := Sprint.SOUTH if dir==1 else Sprint.NORTH
		var finishes := 0
		s.reset()
		for frame in 540:
			var n: float = start+dir*(frame*47.0/60.0-0.11)
			if s.sample(Vector3(55,0.62,-n),dir,1.0/60,0):
				finishes += 1
		if finishes!=1 or s.last_ms!=8511 or s.split_ms!=4255:
			return false
	stage = "no reverse, sideways, off-road or teleport results"
	for point in [Vector3(55,0.62,-659.9),Vector3(55,0.62,-1061),Vector3(55,0.62,-661)]:
		s.reset()
		s.sample(Vector3(55,0.62,-659.4),1,1.0/60,0)
		s.sample(Vector3(55,0.62,-660.4),1,1.0/60,0)
		s.sample(point,0.0 if point.z==-661 else 1.0,1.0/60,0)
		if s.direction or not s.result.begins_with("RUN VOID"):
			return false
	for x in [55,330]:
		s.reset()
		for frame in 440:
			s.sample(Vector3(x,0.62,-659.5-frame),-1 if x==55 else 1,1.0/60,0)
		if s.best_ms!=8511:
			return false
	return true

func _play() -> bool:
	var job = main.get_node("BeforeKickoff")
	await _enter()
	var traffic := "--traffic" in OS.get_cmdline_user_args()
	job.police.life.set_physics_process(traffic)
	var cash: int = job.ksh
	var rep: int = job.reputation
	for dir in [1,-1]:
		var north: bool = dir==1
		stage = "physical pass "+str(dir)
		job.events._place_car(Vector3(55 if north else 65,0.64,-630 if north else -1090),0 if north else PI,false)
		car.linear_velocity = Vector3.FORWARD*dir*(64 if north else 42)
		car.drive(0,1,false)
		var split := false
		var finish := false
		for tick in 850:
			await physics_frame
			if tick==6 and (not job.gates.visible or not "Flying start" in job.objective.text):
				return false
			if tick==100:
				if traffic and job.police.life.motorway.fleet.is_empty():
					return false
				var before: float = job.sprint.elapsed
				paused = true
				for frame in 10:
					await process_frame
				paused = false
				if before<=0 or job.sprint.elapsed!=before:
					return false
			if job.sprint.direction and job.sprint.split_ms:
				split = "200 m" in job.objective.text and (north or "vs best" in job.objective.text)
			if split and not job.sprint.direction:
				finish = "km/h avg" in job.objective.text
				break
		print("Ridge ",dir," ",job.objective.text," split ",job.sprint.split_ms)
		if not split or not finish or job.objective.size.x>580:
			return false
	stage = "slower retry and personal best reload"
	var time: int = job.sprint.best_ms
	if time>=job.sprint.last_ms or cash!=job.ksh or rep!=job.reputation or main.get_node("Convoy").peer:
		return false
	if not job.checkpoint():
		return false
	main.queue_free()
	await process_frame
	await process_frame
	await _scene()
	job = main.get_node("BeforeKickoff")
	if job.sprint.best_ms!=time or job.sprint.direction!=0 or job.sprint.best_split==0:
		return false
	stage = "campaign suppression"
	job.step = 2
	job.events._place_car(Vector3(55,0.64,-659),0,false)
	car.linear_velocity = Vector3.FORWARD*40
	for frame in 15:
		await physics_frame
	return not job.gates.visible and not job.sprint.direction and job.sprint.best_ms==time
