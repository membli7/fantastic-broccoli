extends RefCounted

# A flying 400 on the straight between Junction and the first bridge.
const A1 := preload("res://world/Highway.gd").WEST
const SOUTH := 660.0
const NORTH := SOUTH+400.0
const MIN_MS := 3400
const MAX_MS := 60000
var previous := Vector3.INF
var direction := 0
var elapsed := 0.0
var split_ms := 0
var last_ms := 0
var best_ms := 0
var best_split := 0
var result := ""
var linger := 0.0
var session := 0

func load_record(record: Dictionary) -> void:
	# An absent or damaged optional time must not invalidate story progress.
	var time = record.get("ridge_ms",0)
	var half = record.get("ridge_split",0)
	if (time is float or time is int) and (half is float or half is int) \
			and time>=MIN_MS and time<=MAX_MS and half>=MIN_MS/2 and half<=time-MIN_MS/2 \
			and time==floor(time) and half==floor(half):
		best_ms = int(time)
		best_split = int(half)

func reset() -> void:
	direction = 0
	previous = Vector3.INF
	linger = 0.0

func _cancel() -> void:
	direction = 0
	result = "RUN VOID   /   Cross either end going forward"
	linger = 3.0

func _gate_time(before: float,after: float,line: float,dt: float) -> float:
	# Interpolate the exact crossing within the physics step.
	return elapsed+dt*inverse_lerp(before,after,line)

func sample(point: Vector3,heading: float,dt: float,connection: int) -> bool:
	linger = maxf(0,linger-dt)
	var prior := previous
	previous = point
	if not prior.is_finite():
		return false
	var n := -point.z
	var old := -prior.z
	if absf(point.x-A1)>11 or absf(prior.x-A1)>11 or point.y<0 or point.y>2.5 \
			or prior.distance_to(point)>dt*115:
		if direction:
			_cancel()
		return false
	if direction==0:
		if old<SOUTH and n>=SOUTH and heading>0.5:
			direction = 1
		elif old>NORTH and n<=NORTH and heading< -0.5:
			direction = -1
		else:
			return false
		linger = 0.0
		session = connection
		split_ms = 0
		elapsed = -dt*inverse_lerp(old,n,SOUTH if direction==1 else NORTH)
	var start := SOUTH if direction==1 else NORTH
	var before := (old-start)*direction
	var after := (n-start)*direction
	if after<before-0.01 or after<0 or heading*direction<0.2:
		_cancel()
		return false
	if before<200 and after>=200:
		split_ms = roundi(_gate_time(before,after,200,dt)*1000)
	if after<400:
		elapsed += dt
		if elapsed>MAX_MS/1000.0:
			_cancel()
		return false
	var ms := roundi(_gate_time(before,after,400,dt)*1000)
	if split_ms==0 or ms<MIN_MS or ms>MAX_MS:
		_cancel()
		return false
	last_ms = ms
	direction = 0
	linger = 7.0
	var medal := "GOLD" if ms<=6500 else ("SILVER" if ms<=8000 else ("BRONZE" if ms<=10000 else "FINISH"))
	var record := best_ms==0 or ms<best_ms
	if record:
		best_ms = ms
		best_split = split_ms
	result = "%s   %.3f s   /   %d km/h avg\n%s   %.3f s" % [
		medal,ms/1000.0,roundi(1440000.0/ms),"NEW BEST" if record else "BEST",best_ms/1000.0]
	return true

func caption(heading: float) -> String:
	if not previous.is_finite():
		return ""
	var n := -previous.z
	if direction:
		var remaining := NORTH-n if direction==1 else n-SOUTH
		var pace := "Gold 6.50 s   /   Silver 8.00 s"
		if split_ms:
			pace = "200 m   %.3f s" % (split_ms/1000.0)
			if best_split:
				pace += "   /   %+.3f vs best" % ((split_ms-best_split)/1000.0)
		return "RIDGE 400   /   %.2f s   /   %d m left\n%s" % [elapsed,ceili(remaining),pace]
	var gap := SOUTH-n if heading>0 else n-NORTH
	if linger>0 and gap<0:
		return "RIDGE 400   /   "+result
	if absf(previous.x-A1)>11 or absf(heading)<0.5 or gap<0 or gap>300:
		return ""
	var target := "Gold 6.50 s" if best_ms==0 else "Best %.3f s" % (best_ms/1000.0)
	return "RIDGE 400   /   Flying start in %d m\nKeep left   /   %s" % [ceili(gap),target]
