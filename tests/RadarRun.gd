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
	if not ok:
		push_error("Radar failed at %s mode %d fps %d" % [stage,hud.traffic_mode,Engine.max_fps])
	paused = false
	await _cleanup()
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
		other.position = Vector3(55,0,-2000-i*10)
	stage = "brake to open the gap"
	life.set_physics_process(false)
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
	if radar.warning!="YIELD" or radar.soonest!=2.0:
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
	stage = "pause hides radar"
	transfer.controls._pause(true)
	if radar.visible:
		return false
	transfer.controls._pause(false)
	return true

func _place(body: RigidBody3D,axes: Basis,x: float,z: float,vz: float) -> void:
	body.global_transform = Transform3D(axes,car.global_position+axes*Vector3(x,0,z))
	body.linear_velocity = axes*Vector3(0,0,vz)
