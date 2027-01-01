extends "res://tests/ShiftRun.gd"

const Radar = preload("res://ui/TrafficRadar.gd")

func _initialize() -> void:
	slot = "user://radar-%d.json" % OS.get_process_id()
	path = "user://radar-%d.cfg" % OS.get_process_id()
	var initial := ConfigFile.new()
	initial.set_value("drive","Traffic view",88)
	initial.set_value("drive","Frame limit",1)
	initial.set_value("drive","Master audio",3)
	initial.save(path)
	await _load_drive()
	var ok := await _exercise()
	if ok:
		ok = await _approaches()
	if not ok:
		push_error("Radar failed at %s mode %d fps %d" % [stage,hud.traffic_mode,Engine.max_fps])
	paused = false
	await _cleanup()
	# Fixed-FPS tests can exit before the real-time mixer releases the cue.
	var deadline := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<deadline:
		await process_frame
	DirAccess.remove_absolute(path)
	if ok:
		print("RADAR_OK ", "touch" if touch else "desktop")
	quit(0 if ok else 1)

func _tap(key: int) -> void:
	if touch:
		for down in [true,false]:
			_finger(3,pad.buttons[key][0].get_center(),down)
	else:
		await _key(key)
	for i in 4:
		await process_frame

func _pause_cycle() -> void:
	transfer.controls._pause(true)
	for i in 3:
		await process_frame
	if touch:
		await _tap(-18)
	else:
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = prefs.buttons[8].get_global_rect().get_center()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			root.push_input(event,true)
		await process_frame
	transfer.controls._pause(false)
	for i in 4:
		await process_frame

func _exercise() -> bool:
	stage = "projection horizon and missed crossing"
	var extent := Vector2(2,4.5)
	if Radar.approach(Vector2(0,-60),Vector2(0,20),extent)!=INF:
		return false
	if Radar.approach(Vector2(6,-14),Vector2(-2,20),extent)!=INF:
		return false
	if Radar.approach(Vector2(6,-14),Vector2(-10,20),extent)==INF:
		return false
	stage = "malformed view fallback and frame cap"
	if hud.traffic_mode!=(1 if touch else 0) or Engine.max_fps!=45:
		return false
	if touch and (not hud.radar or hud.radar.visible or hud.mirror):
		return false
	await _enter()
	if touch:
		await _tap(0)
		await _tap(KEY_M)
		if hud.mirror or hud.radar:
			return false
		await _tap(KEY_M)
	for i in 5:
		await process_frame
	stage = "live camera"
	if not hud.mirror or not hud.mirror.visible or not hud.mirror.feed or hud.radar:
		return false
	var old: WeakRef = weakref(hud.mirror.feed)
	if touch and hud.mirror.get_global_rect().intersects(pad.buttons[KEY_ESCAPE][0]):
		return false
	await _tap(KEY_M)
	stage = "driving shortcut frees viewport"
	if old.get_ref() or hud.mirror or not hud.radar or not hud.radar.visible:
		return false
	if touch:
		await _tap(0)
	if not Rect2(0,0,1280,720).encloses(hud.radar.get_global_rect()):
		return false
	if touch:
		for key in pad.buttons:
			if hud.radar.get_global_rect().intersects(pad.buttons[key][0]):
				return false
	stage = "pause menu off"
	await _pause_cycle()
	if hud.mirror or hud.radar or hud.traffic_mode!=2:
		return false
	await _pause_cycle()
	if not hud.mirror or not hud.mirror.feed:
		return false
	await _pause_cycle()
	if not hud.radar or not hud.radar.visible or hud.mirror:
		return false
	await _cleanup()
	await _load_drive()
	stage = "reload"
	if not hud.radar or hud.radar.visible or hud.mirror or prefs.choices[5]!=3 or Engine.max_fps!=45:
		return false
	await _enter()
	var radar = hud.radar
	var life = job.police.life
	stage = "traffic with a moving player"
	job.events._place_car(Vector3(52.5,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*45
	for i in 30:
		await physics_frame
	if life.motorway.fleet.is_empty() or not radar.visible:
		return false
	print("Streamed vehicles ",life.motorway.fleet.size()," tracked ",radar.contacts.size())
	# Reposition real traffic between physics steps to make exact closing speeds reproducible.
	var lead: RigidBody3D = life.motorway.fleet[0].body
	var rear: RigidBody3D = life.motorway.fleet[1].body
	var flank: RigidBody3D = life.motorway.fleet[2].body
	# Park unrelated cars outside the scan instead of letting them drift into it.
	for i in range(1,life.motorway.fleet.size()):
		var other: RigidBody3D = life.motorway.fleet[i].body
		other.freeze = true
		other.position = Vector3(55,0,-2100-i*10)
	life.set_physics_process(false)
	if not await _warnings(radar,lead):
		return false
	stage = "brake to open the gap"
	job.events._place_car(Vector3(55,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*36
	lead.global_transform = Transform3D(Basis.IDENTITY,Vector3(55,0.02,-1740))
	lead.linear_velocity = Vector3.FORWARD*18
	for i in 10:
		await physics_frame
	if radar.warning!="AHEAD" or car._pedal!=0:
		return false
	var eta: float = radar.soonest
	_pedal(KEY_S,true)
	for i in 120:
		await physics_frame
	_pedal(KEY_S,false)
	var separation: float = car.position.z-lead.position.z
	print("Braking from 36 m/s, warning %.2f s, final %.2f m/s, gap %.2f m" % [eta,car.forward_speed(),separation])
	if radar.warning!="" or separation<10 or car.forward_speed()>=18:
		return false
	rear.freeze = false
	flank.freeze = false
	for yaw in [0.0,PI/2,PI]:
		var axes := Basis(Vector3.UP,yaw)
		job.events._place_car(Vector3(60,0.64,-1700),yaw,false)
		car.linear_velocity = axes*Vector3.FORWARD*40
		_place(lead,axes,0,-45,-20)
		_place(rear,axes,-4,5,-42)
		_place(flank,axes,4,0,-40)
		stage = "brake gap and both blind spots"
		radar.scan()
		if not radar.left or not radar.right or radar.warning!="AHEAD" or absf(radar.soonest-2)>0.04:
			return false
		print("Heading ",roundi(rad_to_deg(yaw))," ahead %.2f s, left %s right %s" % [radar.soonest,radar.left,radar.right])
		stage = "two adjacent overtakes with a lead hazard"
		_place(rear,axes,-5,40,-60)
		_place(flank,axes,5,24,-50)
		radar.scan()
		print("Overtakes at 40/24 m ",radar.left," ",radar.right," priority ",radar.warning)
		if not radar.left or not radar.right or radar.warning!="AHEAD":
			return false
		if radar.sides.label(0)!="L 1.5 s" or radar.sides.label(1)!="R 1.4 s":
			return false
		stage = "first arrival wins, occupied takes priority"
		_place(flank,axes,-5,17,-50)
		radar.scan()
		if radar.right or radar.sides.label(0)!="L 0.7 s":
			return false
		_place(rear,axes,-5,6,-40)
		radar.scan()
		if radar.sides.label(0)!="LEFT !":
			return false
		stage = "departing lane and distant approach clear the indicators"
		_place(rear,axes,-5,40,-60)
		rear.linear_velocity += axes*Vector3.LEFT*2
		_place(flank,axes,5,35,-50)
		radar.scan()
		if radar.left or radar.right:
			return false
		stage = "receding traffic and separated elevations"
		_place(rear,axes,-5,25,-30)
		_place(flank,axes,5,6,-40)
		flank.position.y += 5
		radar.scan()
		if radar.left or radar.right:
			return false
		_place(flank,axes,4,0,-40)
		stage = "rear threat outranks lead"
		_place(rear,axes,0,25,-60)
		radar.scan()
		if radar.warning!="REAR" or radar.left or not radar.right or absf(radar.soonest-1)>0.04:
			return false
		stage = "parallel and diverging cars"
		_place(lead,axes,-5,-25,-20)
		_place(rear,axes,0,25,-20)
		radar.scan()
		if radar.soonest!=INF or radar.warning!="" or radar.left:
			return false
		stage = "cut-in"
		lead.linear_velocity += axes*Vector3.RIGHT*4
		radar.scan()
		if radar.warning!="AHEAD" or radar.soonest>1.04:
			return false
		stage = "departing lane and removed contacts"
		lead.linear_velocity -= axes*Vector3.RIGHT*8
		_place(flank,axes,0,70,-50)
		radar.scan()
		if radar.soonest!=INF or radar.right or radar.contacts.size()!=2:
			return false
	stage = "occupied crossing before the police violation zone"
	for bus in life.buses:
		bus.body.position.x = 120
	for walker in life.walkers:
		walker.body.position.x = 120
	var person = life.walkers[0].body
	person.position = Vector3(62,0,-106)
	job.events._place_car(Vector3(57,0.64,-83),0,false)
	car.linear_velocity = Vector3.FORWARD*10
	radar.scan()
	print("Crossing ",radar.warning," ",radar.soonest," s")
	if radar.warning!="YIELD" or radar.soonest!=2.0 or radar.brake_gap!=INF:
		return false
	car.linear_velocity = Vector3.BACK*10
	radar.scan()
	if radar.warning:
		return false
	stage = "intersection clear at curb"
	person.position.x = 68
	car.linear_velocity = Vector3.FORWARD*10
	radar.scan()
	if radar.warning:
		return false
	stage = "rearmed cue and pause"
	person.position.x = 62
	radar.remaining = 0
	radar._physics_process(1.0/60)
	if not radar.chime.playing:
		return false
	stage = "pause hides radar"
	transfer.controls._pause(true)
	if radar.visible or radar.chime.playing:
		return false
	transfer.controls._pause(false)
	return true

func _place(body: RigidBody3D,axes: Basis,x: float,z: float,vz: float) -> void:
	body.global_transform = Transform3D(axes,car.global_position+axes*Vector3(x,0,z))
	body.linear_velocity = axes*Vector3(0,0,vz)

func _warnings(radar,lead: RigidBody3D) -> bool:
	stage = "cross traffic from outside the diagram"
	job.events._place_car(Vector3(55,0.64,-1700),0,false)
	car.linear_velocity = Vector3.FORWARD*20
	for side in [-1,1]:
		_place(lead,Basis.IDENTITY,20*side,-40,0)
		lead.linear_velocity = Vector3.LEFT*10*side
		radar.scan()
		print("Crossing ",radar.warning," ",radar.soonest)
		if radar.warning!=("CROSS R" if side>0 else "CROSS L") or radar.soonest>2.0:
			return false
		# A faster crossing clears our path before we arrive.
		lead.linear_velocity *= 3
		radar.scan()
		if radar.warning or not radar.contacts.is_empty():
			return false
	stage = "brakes, wet tyres and punctures"
	car.linear_velocity = Vector3.FORWARD*60
	_place(lead,Basis.IDENTITY,0,-165,-10)
	radar.scan()
	print("Stock closing 50 m/s, gap ",radar.brake_gap," m ETA ",radar.soonest)
	if radar.warning!="AHEAD" or radar.brake_gap<159 or radar.brake_gap>161 or radar.soonest<=Radar.HORIZON:
		return false
	car.configure(0,6)
	radar.scan()
	if radar.brake_gap!=INF or radar.warning:
		return false
	car.hit_tyres(15)
	radar.scan()
	if radar.brake_gap==INF:
		return false
	car.restore_tyres()
	car.configure(0,0)
	stage = "departing lane, adjacent and oncoming"
	lead.linear_velocity.x = 2
	radar.scan()
	if radar.brake_gap!=INF:
		return false
	_place(lead,Basis.IDENTITY,5,-165,-10)
	radar.scan()
	if radar.brake_gap!=INF:
		return false
	_place(lead,Basis.IDENTITY,0,-125,20)
	radar.scan()
	if radar.brake_gap!=INF or radar.warning!="AHEAD":
		return false
	stage = "audible cue, no pedal override and braking to rest"
	lead.freeze = true
	_place(lead,Basis.IDENTITY,0,-220,0)
	radar.rearm_delay = 0
	radar.remaining = 0
	radar._physics_process(1.0/60)
	if not radar.chime.playing or radar.chime.bus!=&"Traffic" or radar.brake_gap==INF or car._pedal!=0:
		return false
	var pcm: PackedByteArray = radar.chime.stream.data
	if pcm.size()!=4800 or pcm.slice(0,1800)!=pcm.slice(3000) or pcm.decode_s16(300)==0:
		return false
	# A continuing warning should not restart the tone on every scan.
	radar.chime.stop()
	radar._physics_process(0.1)
	if radar.chime.playing:
		return false
	_pedal(KEY_S,true)
	for i in 440:
		await physics_frame
		if car.forward_speed()<0.8:
			break
	_pedal(KEY_S,false)
	var gap: float = car.position.z-lead.position.z
	print("Braked from 60 m/s with ",gap," m centre separation, speed ",car.forward_speed())
	lead.freeze = false
	return gap>5 and gap<100 and car.forward_speed()<0.8 and radar.brake_gap==INF and radar.rearm_delay==0

func _approaches() -> bool:
	job.police.set_physics_process(false)
	var guide = job.story.map
	var audio = job.drive_audio
	audio.setup()
	var cues := []
	audio.sounded.connect(func(kind): cues.append(kind))
	stage = "approach at low speed and reversing"
	job.events._place_car(Vector3(55,0.64,-4410),0,false)
	for speed in [0,-3,12]:
		car.linear_velocity = Vector3.FORWARD*speed
		guide._guide(job)
		if guide.braking or not cues.is_empty():
			return false
	stage = "braking point depends on setup"
	car.linear_velocity = Vector3.FORWARD*60
	car.position.z = -4310
	guide._guide(job)
	if not guide.route.begins_with("RIGHT") or not guide.advice.begins_with("BRAKE IN"):
		return false
	var stock: float = car.braking_capacity()
	car.configure(0,6)
	var improved: float = car.braking_capacity()
	guide._guide(job)
	if improved<=stock or guide.braking:
		return false
	car.hit_tyres(15)
	guide._guide(job)
	if not guide.braking or car.braking_capacity()>=stock or cues!=[audio.Cue.BRAKE]:
		return false
	car.restore_tyres()
	car.position.x = 325
	guide._guide(job)
	if not guide.route.begins_with("LEFT") or guide.braking:
		return false
	car.workshop.builds[3] = [0,0,0,3,0,3]
	car.select_model(3)
	car.configure(0,1)
	for outbound in [true,false]:
		stage = "north bend" if outbound else "city entry"
		var sign_z := 1 if outbound else -1
		var target := 80 if outbound else 50
		var line: float = job.district.highway.BEND if outbound else job.district.highway.START
		var start := line-sign_z*600.0
		job.events._place_car(Vector3(55 if outbound else 335,0.64,-start),0 if outbound else PI,false)
		car.linear_velocity = Vector3.FORWARD*sign_z*(car.spec.speed_limit+5)
		cues.clear()
		guide._guide(job)
		if not guide.advice.begins_with("BRAKE IN"):
			return false
		_pedal(KEY_W,true)
		Input.action_press("sprint")
		for tick in 200:
			await physics_frame
			if guide.braking:
				break
		var warned_at: float = sign_z*(line+car.position.z)
		var arrival: float = car.forward_speed()
		_pedal(KEY_W,false)
		Input.action_release("sprint")
		if warned_at<=420 or not guide.braking or not str(target) in guide.route or car._pedal!=1 or arrival<95:
			return false
		if cues!=[audio.Cue.BRAKE] or audio.chime.bus!=&"Race cues":
			return false
		for tick in 42:
			await physics_frame
		_pedal(KEY_S,true)
		for tick in 630:
			await physics_frame
			if car.forward_speed()*3.6<=target or sign_z*(line+car.position.z)<=0:
				break
		_pedal(KEY_S,false)
		var left: float = sign_z*(line+car.position.z)
		print(stage," cue at %.1f m/s, %.1f m out, %.1f km/h with %.1f m left" % [arrival,warned_at,car.forward_speed()*3.6,left])
		if left<=0 or car.forward_speed()*3.6>target or cues.size()!=1:
			return false
		guide._guide(job)
		if guide.braking:
			return false
	return true
