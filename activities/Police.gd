extends Node

const Driver = preload("res://activities/NightDriver.gd")
const LIMIT := 50
const STOP_TIME := 3.0
const FINE := 100
const ESCAPE_TIME := 8.0
var job
var life
var highway
var patrols: Array[Driver] = []
var roadblock: Driver
var tactics := preload("res://activities/PursuitTactics.gd").new()
const AirPatrol = preload("res://activities/AirPatrol.gd")
var air: AirPatrol
var air_delay := 0.0
var block_time := 0.0
var block_heading := Vector2.ZERO
var pressure := 0.0
var last_seen := Vector3.ZERO
var radio := ""
var radio_time := 0.0
const BACKUP_AT := 10.0
const BLOCK_AT := 22.0
var banner := Label.new()
var lamps: Array[OmniLight3D] = []
var blue := false
var speeding := 0.0
var challenge := false
const OPEN := "Open challenge"
var block_side := 1.0

var opposing := 0.0
var escape_progress := 0.0
var stopped := 0.0
var elapsed := 0.0
var result_time := 0.0
var reason := ""
var passes := 0
var chain_time := 0.0
var reward_time := 0.0
var approaching := {}
const PASS_WINDOW := 8.0
var convoy := 0.0
var extended := false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_P:
		if job.transfer.seated and job.story.available() and not job.story.stage \
				and not job.story.menu and not job.story.mobile and patrols.is_empty():
			challenge = true
			get_viewport().set_input_as_handled()

func crew_ready() -> bool:
	return job.jobs.trust==2 and job.transfer.seated and patrols.size()>=2 and job.jobs.index!=3

func call_crew() -> bool:
	if not crew_ready():
		return false
	job.jobs.trust = 0
	if not job.checkpoint():
		job.jobs.trust = 2
		return false
	convoy = 12
	extended = false
	_clear_chain()
	job.car.nitro = 1
	job.car.nitro_depleted = false
	if air:
		air.queue_free()
		air = null
	job.transfer.rig.air_view = false
	air_delay = 0
	# Existing road hazards remain live. Only new coordinated attacks are delayed.
	return true

func setup(owner_job: Node) -> void:
	job = owner_job
	life = job.district.get_node("StreetLife")
	highway = job.district.highway
	job.hud._badge(banner,Control.PRESET_BOTTOM_RIGHT,Vector2(-36,-114),17)
	banner.hide()

func _physics_process(dt: float) -> void:
	if not job.initialized:
		return
	result_time = maxf(0,result_time-dt)
	if life.closed or job.jobs.suppress_patrols():
		_reset()
		banner.hide()
		return
	if not patrols.is_empty():
		_chase(dt)
		return
	banner.visible = result_time>0 or job.transfer.seated
	if result_time<=0:
		banner.text = "OPEN ROAD   /   P   Call pursuit" if job.jobs.index<0 and not job.story.stage and job.step in [0,5] else "Keep left   /   Yield at crossings"
		if job.jobs.index in [4,5,7]:
			banner.text = "CONTRACT   /   %d km/h" % _limit(-job.car.position.z)
	if not job.transfer.seated:
		challenge = false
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
	if challenge:
		challenge = false
		if not job.jobs.busy() and job.story.available() and not job.story.stage:
			offence = OPEN
	if not offence.is_empty():
		if motion.dot(tangent)<0:
			lane = _opposite(lane)
		_dispatch(offence,lane,point)
		if offence==OPEN and patrols.is_empty():
			banner.text = "No clear approach   /   Try P again on open road"
			result_time = 2

func _limit(north: float) -> int:
	return highway.LIMIT if north>=highway.START else LIMIT

func _opposite(lane: Curve2D) -> Curve2D:
	var pair: Array = highway.lanes if lane in highway.lanes else life.lanes
	return pair[1] if lane==pair[0] else pair[0]

func _nearest_lane(point: Vector2) -> Curve2D:
	if point.y>=highway.START:
		return highway.lane_at(point)
	var a: Curve2D = life.lanes[0]
	var b: Curve2D = life.lanes[1]
	return a if a.get_closest_point(point).distance_to(point)<b.get_closest_point(point).distance_to(point) else b

func _direction(lane: Curve2D, at: float) -> Vector2:
	if lane in highway.lanes:
		return lane.sample_baked(maxf(0,at-1)).direction_to(lane.sample_baked(minf(at+1,lane.get_baked_length())))
	return lane.sample_baked(at).direction_to(lane.sample_baked(fposmod(at+1,lane.get_baked_length())))

func _violation(point: Vector2, motion: Vector2, distance: float, tangent: Vector2, dt: float) -> String:
	speeding = speeding+dt if job.jobs.index in [3,4,5,6,7,8,9] and motion.length()*3.6>_limit(point.y) else 0.0
	var width := 4.3 if point.y>=highway.START else 2.5
	opposing = opposing+dt if distance<width and motion.dot(tangent)<-4 else 0.0
	if speeding>=0.75:
		return "Speeding"
	if opposing>=1.5:
		return "Wrong way"
	for crossing in life.CROSSINGS:
		if absf(point.x-crossing.x)<=6.5 and absf(point.y-crossing.y)<=3 and absf(motion.y)>1:
			if life.crossing_occupied(crossing):
				return "Failed to yield"
	return ""

func _dispatch(offence: String, lane: Curve2D, point: Vector2) -> void:
	if not _spawn(lane,point,25,false):
		return
	reason = offence
	banner.text = "POLICE   /   "+reason
	banner.show()
	last_seen = job.car.position

func _spawn(lane: Curve2D, point: Vector2, distance: float, block: bool, screen := false) -> bool:
	var fast: bool = lane in highway.lanes
	var at := lane.get_closest_offset(point)
	var spawn := Vector3.ZERO
	var heading := Vector2.ZERO
	for attempt in 6:
		var back := (distance+7*attempt)*(-1 if block or screen else 1)
		if fast and (at-back<0 or at-back>lane.get_baked_length()):
			return false
		var offset := fposmod(at-back,lane.get_baked_length())
		var p := lane.sample_baked(offset)
		heading = _direction(lane,offset)
		if fast and block:
			# Commit to a lane at deployment. Never slide the barricade after warning.
			var lateral := Vector2(heading.y,-heading.x)
			var approach := (point-lane.sample_baked(at)).dot(_direction(lane,at).orthogonal())
			block_side = -1.0 if approach< -1.4 else 1.0
			p += lateral*(2.0 if block_side>0 else -3.0)
		elif screen:
			var middle := p.x-0.5*heading.y
			p.x = middle+(2.5 if point.x>=middle else -2.5)
		spawn = Vector3(p.x,0.64,-p.y)
		var clear := spawn.distance_to(job.car.position)>18
		var race = job.jobs.race
		for racer in [race.rival,race.league.mate,race.league.wing]:
			if racer and spawn.distance_to(racer.body.position)<10:
				clear = false
		if fast and not life.motorway.clear_at(spawn,14):
			clear = false
		if screen and not tactics.clear_approach(life.motorway,spawn,heading.y,job.car.forward_speed()-9):
			clear = false
		if fast and block and not life.motorway.open_passage(spawn,absf(back)/maxf(1,job.car.linear_velocity.length())):
			clear = false
		for patrol in patrols:
			if patrol.body.position.distance_to(spawn)<10:
				clear = false
		for crossing in life.CROSSINGS:
			if p.distance_to(crossing)<9:
				clear = false
		for bus in life.buses:
			if bus.body.position.distance_to(spawn)<7:
				clear = false
		for rival in job.story.drivers:
			if rival.body.position.distance_to(spawn)<7:
				clear = false
		if clear:
			break
		if attempt==5:
			return false
	var unit := Driver.new(job.district,lane,0,0,true)
	unit.search_role = patrols.size()
	unit.body.contact_monitor = true
	patrols.append(unit)
	unit.place(spawn,atan2(-heading.x,heading.y)+(1.85 if block else 0.0))
	unit.body.spec.speed_limit = 49
	unit.pursuit_speed = 34
	unit.seen = job.car.position
	if block:
		roadblock = unit
		block_heading = heading
		block_time = 9
		unit.tag.text = "ROADBLOCK"
	else:
		var initial := clampf(job.car.linear_velocity.length()-(9 if screen else 3),8,68) if fast else 8.0
		unit.body.linear_velocity = -unit.body.basis.z*initial
	if patrols.size()==2:
		unit.tag.text = "INTERCEPTOR"
		unit.body.spec.acceleration = 7.5
		unit.body.spec.speed_limit = 60
		unit.pursuit_speed = 42
	equip_unit(unit,lamps)
	return true

func equip_unit(unit: Driver, lights: Array[OmniLight3D]) -> void:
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
		unit.lenses.append(lens.material_override)
		lights.append(light)
	if DisplayServer.get_name()!="headless":
		var siren := AudioStreamPlayer3D.new()
		siren.bus = &"Action"
		siren.stream = life._loop(6)
		siren.unit_size = 15
		siren.volume_db = -9 if patrols.size()==1 else -15
		unit.siren = siren
		unit.body.add_child(siren)
		siren.play()

func _callout(message: String) -> void:
	radio = message
	radio_time = 3

func _escalate(dt: float) -> void:
	pressure += dt
	var block := patrols.size()==2
	if patrols.size()>=3 or pressure<(BLOCK_AT if block else BACKUP_AT):
		return
	var point: Vector2 = life._point(job.car)
	var lane := _nearest_lane(point)
	if lane.get_closest_point(point).distance_to(point)>5:
		return
	var heading := _direction(lane,lane.get_closest_offset(point))
	var velocity: Vector3 = job.car.linear_velocity
	if Vector2(velocity.x,-velocity.z).dot(heading)<0:
		lane = _opposite(lane)
	var distance := 72.0 if block else 32.0
	if lane in highway.lanes:
		distance = maxf(150,velocity.length()*5.5) if block else 60.0
		if not block and tactics.straight(job.car) and _spawn(lane,point,85,false,true):
			_callout("Interceptor ahead   /   Change lanes")
			return
	if _spawn(lane,point,distance,block):
		_callout("Roadblock ahead! Change lanes" if block else "Interceptor joining pursuit")

func _clear_chain() -> void:
	passes = 0
	chain_time = 0
	reward_time = 0
	approaching.clear()

func _clean_passes(dt: float) -> void:
	var car = job.car
	if not job.transfer.seated or car.get_contact_count()>0 or car.forward_speed()<25:
		_clear_chain()
		return
	chain_time = maxf(0,chain_time-dt)
	reward_time = maxf(0,reward_time-dt)
	if chain_time==0:
		passes = 0
	# A pass must progress from ahead to clear of our rear bumper.
	# Rebuild the shortlist so despawned and recycled vehicles drop out.
	var next := {}
	var forward: Vector3 = -car.global_basis.z
	for vehicle in life.motorway.fleet:
		var body: RigidBody3D = vehicle.body
		var gap: Vector3 = car.to_local(body.global_position)
		if absf(gap.x)>6 or gap.z< -14 or gap.z>7 or absf(gap.y)>2:
			continue
		var pace := forward.dot(body.linear_velocity)
		if pace<2 or car.forward_speed()-pace<4:
			continue
		if gap.z<= -6 or approaching.has(body):
			if gap.z<5:
				next[body] = true
			else:
				passes += 1
				chain_time = PASS_WINDOW
				if passes==3:
					if convoy>0 and not extended:
						convoy += 5
						extended = true
					passes = 0
					reward_time = 1.6
					car.nitro = minf(1,car.nitro+0.3)
					car.nitro_depleted = false
	approaching = next

func _air_support(dt: float, driving: bool, reported: bool) -> bool:
	air_delay = maxf(0,air_delay-dt)
	if not air and air_delay==0 and driving and reported and patrols.size()>=2 and job.car.forward_speed()>39 and tactics.straight(job.car):
		var north: float = -job.car.position.z
		var runway := true
		for i in 9:
			if highway.covered(north+signf(job.car.basis.z.z)*i*20):
				runway = false
		if runway:
			air = AirPatrol.new()
			air.launch(self)
	if not air:
		return false
	air.tick(dt,job.car,driving)
	if air.lost>air.SEARCH_TIME:
		air.queue_free()
		air = null
		air_delay = 10
		return false
	return air.tracking

func _block_warning(host: Node3D) -> String:
	var offset := roadblock.body.position-host.position
	var distance := roundi(offset.length())
	var action := "Change lanes"
	# On a straight, compare lateral clearance in the direction of travel.
	if -host.position.z>=highway.START and absf(block_heading.y)>0.98:
		var right := offset.x*block_heading.y
		action = "Hold lane" if absf(right)>3.5 else ("Move LEFT" if block_side>0 else "Move RIGHT")
	return "Roadblock   %d m   /   %s" % [distance,action]

func _chase(dt: float) -> void:
	convoy = maxf(0,convoy-dt)
	_clean_passes(dt)
	elapsed += dt
	radio_time -= dt
	blue = not job.car.reduced_effects and fmod(elapsed,0.5)<0.25
	var driving: bool = job.transfer.seated
	var host: Node3D = job.car if driving else job.player
	var aim := host.position+Vector3.UP*(0.42 if driving else 1.2)
	var speed: float = job.car.linear_velocity.length() if driving else job.player.velocity.length()
	var gap := INF
	var close := false
	var observers: Array[Driver] = []
	for i in patrols.size():
		var patrol := patrols[i]
		patrol.highway_mode(-patrol.body.position.z>=highway.START)
		var distance := patrol.body.position.distance_to(host.position)
		gap = minf(gap,distance)
		patrol.direct_sight = patrol.look(aim,host)
		patrol.signals(dt,elapsed,i,host,job.car.reduced_effects)
		lamps[i*2].visible = patrol.flash_side==-1
		lamps[i*2+1].visible = patrol.flash_side==1
		if patrol.direct_sight:
			observers.append(patrol)
			close = close or distance<10
	var spotted := not observers.is_empty()
	var aerial := convoy<=0 and _air_support(dt,driving,spotted)
	job.transfer.rig.air_view = aerial
	spotted = spotted or aerial
	if spotted:
		last_seen = aim
		if escape_progress>0.2:
			_callout("Spotted again! Break sight")
	if roadblock:
		block_time -= dt
		if block_time<=0 or roadblock.body.position.distance_to(host.position)<10:
			roadblock.tag.text = "POLICE"
			roadblock = null
			_callout("Block released   /   Third car in pursuit")
	tactics.update(self,dt,driving and spotted and convoy<=0)
	for patrol in patrols:
		if patrol==roadblock:
			patrol.body.park()
			continue
		if spotted:
			patrol.seen = last_seen
			patrol.sight_velocity = job.car.linear_velocity if driving else Vector3.ZERO
			patrol.unseen = 0
		patrol.tick(dt,true,observers.has(patrol),elapsed)
	if driving and spotted and speed>4 and convoy<=0:
		_escalate(dt)
	stopped = stopped+dt if close and speed<0.6 else 0
	var escape_time := ESCAPE_TIME if driving else 5.0
	escape_progress = 0 if spotted else escape_progress+dt/escape_time
	var status := "Pull over or break sight"
	var tint := Color("ffce82")
	if stopped>0:
		status = "Stopping   %.1f s" % maxf(0,STOP_TIME-stopped)
		tint = Color("ff7884")
	elif tactics.warning!="":
		status = tactics.warning
		tint = Color("ff9664")
	elif escape_progress>0:
		status = "Searching   /   Escape in %.1f s" % maxf(0,escape_time*(1-escape_progress))
		tint = Color("62f5dd")
	elif roadblock and driving:
		status = _block_warning(host)
		tint = Color("ff7884")
	elif radio_time>0:
		status = radio
	elif convoy<=0 and patrols.size()<3 and driving and speed>4:
		var next := BACKUP_AT if patrols.size()==1 else BLOCK_AT
		if pressure<next:
			status = "%s in %d s   /   Break sight" % ["Backup" if patrols.size()==1 else "Roadblock",ceili(next-pressure)]
	banner.add_theme_color_override("font_color",tint)
	var bounty: int = [0,0,300,650][patrols.size()] if reason==OPEN else 0
	var title := "KSh %d escape" % bounty if bounty else reason
	banner.text = "HEAT %d/3   /   %s   /   %d m\n%s" % [patrols.size(),title,roundi(gap),status]
	if roadblock and driving and escape_progress>0:
		banner.text += "\n"+_block_warning(host)
	if aerial:
		var cover: String = highway.next_cover(-host.position.z,signf(host.basis.z.z))
		banner.text += "\nAIR TRACKING   /   "+(cover if cover!="" else "Break sight")
	elif air and not air.under_cover and air.lost<AirPatrol.SEARCH_TIME:
		banner.text += "\nAir searching"
	elif air or air_delay>8:
		banner.text += "\nAir contact lost"
	if convoy>0:
		banner.text += "\nGHOST CONVOY   %.1f s   /   " % convoy + ("+5 s secured" if extended else "%d/3 passes for +5 s" % passes)
	elif crew_ready():
		banner.text += "\nH   Ghost Convoy   /   Air diversion + nitro"
	banner.reset_size()
	if stopped>=STOP_TIME:
		banner.text = _issue_fine()
		banner.reset_size()
		_reset()
		job.jobs.caught()
	elif escape_progress>=1:
		banner.text = "Evaded   /   Heat %d   /   %.1f s" % [patrols.size(),elapsed]
		if bounty:
			var receipt: String = job.save_reward(bounty,0)
			banner.text += "\n"+(receipt if receipt!="" else "Save failed. No payment.")
			banner.reset_size()
		_reset()

func _issue_fine() -> String:
	var paid := mini(FINE,job.ksh)
	job.ksh -= paid
	job.fines_due += FINE-paid
	if not job.checkpoint():
		job.ksh += paid
		job.fines_due -= FINE-paid
		return "Stopped   /   Save failed. Fine cancelled."
	if paid==FINE:
		return "Stopped   /   KSh %d fine paid" % paid
	return "Stopped   /   KSh %d paid\nKSh %d due from future payouts" % [paid,job.fines_due]

func _reset() -> void:
	challenge = false
	convoy = 0
	extended = false
	job.transfer.rig.air_view = false
	if air:
		air.queue_free()
		air = null
	air_delay = 0
	tactics.reset()
	_clear_chain()
	if not patrols.is_empty():
		for patrol in patrols:
			patrol.body.queue_free()
		patrols.clear()
		roadblock = null
		lamps.clear()
		banner.add_theme_color_override("font_color",Color("fff6df"))
		result_time = 3
	pressure = 0
	radio_time = 0
	speeding = 0
	opposing = 0
	stopped = 0
	escape_progress = 0
	elapsed = 0
